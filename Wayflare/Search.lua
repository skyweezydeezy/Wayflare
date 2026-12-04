local _, atlas = ...
local areaMaps
local request = 0

-- QuestieDB, when it is installed, is used live so its own updates show up in search.
local function liveQuestie()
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
    local npc = db.Npc
    local ids = npc.GetAllIds()
    return {
        label = "QuestieDB",
        count = #ids,
        get = function(i)
            local id = ids[i]
            return id, npc.Get(id, "name"), npc.Get(id, "subName")
        end,
        spawns = function(i, add)
            for areaID, points in pairs(npc.Get(ids[i], "spawns") or {}) do
                local mapID = areaMaps[areaID]
                if mapID and mapID > 0 then
                    for _, point in ipairs(points) do add(mapID, point[1], point[2]) end
                end
            end
        end,
    }
end

-- Otherwise Wayflare searches the copy of QuestieDB's Forever NPC data it ships in NpcData.lua.
local bundled
local function bundledData()
    local data = atlas.npcData
    if not data then return end
    if not bundled then
        bundled = {
            label = "Wayflare data",
            count = #data,
            get = function(i)
                local entry = data[i]
                return entry[1], entry[2], entry[3]
            end,
            spawns = function(i, add)
                for mapID, x, y in data[i][4]:gmatch("(%d+) (%S+) (%S+)") do
                    add(tonumber(mapID), tonumber(x), tonumber(y))
                end
            end,
        }
    end
    return bundled
end

function atlas.NpcSourceLabel()
    local source = liveQuestie() or bundledData()
    return source and source.label
end

function atlas.SearchNpcs(query, done)
    request = request + 1
    local current = request
    if query == "" then return end
    local source = liveQuestie() or bundledData()
    if not source then
        done({}, "Wayflare's NPC data is missing. Reinstall Wayflare.")
        return
    end
    local results, seen, validMaps = {}, {}, {}
    local index = 1
    local function batch()
        if current ~= request then return end
        local last = math.min(index + 399, source.count)
        for i = index, last do
            local id, name, title = source.get(i)
            if type(name) == "string" and (name:lower():find(query, 1, true)
                or (type(title) == "string" and title:lower():find(query, 1, true))) then
                source.spawns(i, function(mapID, x, y)
                    if validMaps[mapID] == nil then validMaps[mapID] = C_Map.GetMapInfo(mapID) ~= nil end
                    if validMaps[mapID]
                        and type(x) == "number" and x >= 0 and x <= 100
                        and type(y) == "number" and y >= 0 and y <= 100
                        and (x ~= 0 or y ~= 0) then
                        local key = string.format("%d:%d:%.4f:%.4f", id, mapID, x, y)
                        if not seen[key] then
                            seen[key] = true
                            results[#results + 1] = {mapID, x, y, name, title, source.label}
                        end
                    end
                end)
            end
        end
        index = last + 1
        if index <= source.count then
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
