local _, atlas = ...
local areaMaps
local request = 0

local function getProvider()
    local db = LibQuestieDB
    if not (db and db.RequireContract and db.RequireContract(1) and db.Npc and db.Support) then return end
    if not areaMaps then
        local zones = db.Support.Get("ZoneDB")
        local source = zones and zones.private and zones.private.areaIdToUiMapId
        local decode = type(source) == "string" and loadstring(source)
        if not decode then return end
        local ok, map = pcall(decode)
        if not ok or type(map) ~= "table" then return end
        areaMaps = map
    end
    return db.Npc
end

function atlas.SearchQuestie(query, done)
    request = request + 1
    local current = request
    if query == "" then return end
    local npc = getProvider()
    if not npc then
        done({}, "Wayflare needs QuestieDB for WoW Forever. Install and enable it, then reload.")
        return
    end
    local ids = npc.GetAllIds()
    local results, seen, validMaps = {}, {}, {}
    local index = 1
    local function batch()
        if current ~= request then return end
        local last = math.min(index + 399, #ids)
        for i = index, last do
            local id = ids[i]
            local name = npc.Get(id, "name")
            local title = npc.Get(id, "subName")
            if type(name) == "string" and (name:lower():find(query, 1, true)
                or (type(title) == "string" and title:lower():find(query, 1, true))) then
                for areaID, points in pairs(npc.Get(id, "spawns") or {}) do
                    local mapID = areaMaps[areaID]
                    if mapID and mapID > 0 then
                        if validMaps[mapID] == nil then validMaps[mapID] = C_Map.GetMapInfo(mapID) ~= nil end
                        if validMaps[mapID] then
                            for _, point in ipairs(points) do
                                local x, y = point[1], point[2]
                                if type(x) == "number" and x >= 0 and x <= 100
                                    and type(y) == "number" and y >= 0 and y <= 100
                                    and (x ~= 0 or y ~= 0) then
                                    local key = string.format("%d:%d:%.4f:%.4f", id, mapID, x, y)
                                    if not seen[key] then
                                        seen[key] = true
                                        results[#results + 1] = {mapID, x, y, name, title}
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        index = last + 1
        if index <= #ids then
            C_Timer.After(0, batch)
            return
        end
        table.sort(results, function(a, b)
            if a[4] ~= b[4] then return a[4] < b[4] end
            if a[1] ~= b[1] then return a[1] < b[1] end
            if a[2] ~= b[2] then return a[2] < b[2] end
            return a[3] < b[3]
        end)
        done(results)
    end
    C_Timer.After(0.15, batch)
end
