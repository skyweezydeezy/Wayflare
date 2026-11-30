local _, atlas = ...
local header = "WAYFLARE-1"
local maxBytes = 600000
local maxEntries = 5000
local kinds = {npc = true, quest = true, service = true, saved = true}

local function cleanName(name)
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
    name = name:gsub("[%c|]", ""):match("^%s*(.-)%s*$")
    if #name > 0 and #name <= 120 then return name end
end

local function key(entry)
    return entry[1] .. "\t" .. entry[4]:lower()
end

function atlas.GetLocation()
    local id = C_Map.GetBestMapForUnit("player")
    if (issecretvalue and issecretvalue(id)) or not id then return end
    local position = C_Map.GetPlayerMapPosition(id, "player")
    if (issecretvalue and issecretvalue(position)) or not position then return end
    local x, y = position:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
    if not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return end
    return id, x * 100, y * 100
end

function atlas.LearnNPC(kind, library)
    local exists = UnitExists("npc")
    local isPlayer = UnitIsPlayer("npc")
    if issecretvalue and (issecretvalue(exists) or issecretvalue(isPlayer)) then return end
    if not exists or isPlayer then return end
    local name = cleanName(UnitName("npc"))
    if not name then return end
    local id, x, y = atlas.GetLocation()
    if not id then return end

    local entry = {id, x, y, name, kind, nil, "Learned when you spoke to this NPC."}
    local entryKey = key(entry)
    for _, old in ipairs(library) do
        if key(old) == entryKey then
            old[2], old[3], old[4] = x, y, name
            if old[9] or old[5] == "npc" or kind == "quest" then old[5] = kind end
            old[7], old[9] = entry[7], nil
            return old
        end
    end
    library[#library + 1] = entry
    return entry, true
end

function atlas.ExportLibrary(learned, saved)
    local lines = {header}
    for _, entries in ipairs({learned, saved}) do
        for _, entry in ipairs(entries) do
            local name = cleanName(entry[4])
            if name then
                lines[#lines + 1] = table.concat({
                    entry[5], entry[1],
                    math.floor(entry[2] * 100 + 0.5), math.floor(entry[3] * 100 + 0.5), name,
                }, "\t")
            end
        end
    end
    if #lines == 1 then return nil, "Your library is empty. Speak to an NPC first." end
    local code = table.concat(lines, "\n")
    if #lines > maxEntries + 1 or #code > maxBytes then
        return nil, "This library exceeds the sharing limit of 5,000 locations or 600 KB."
    end
    return code
end

function atlas.ImportLibrary(code, learned, saved)
    if #code > maxBytes then return nil, "This library code is too large." end
    code = code:gsub("\r\n", "\n"):gsub("\n+$", "")
    local first, body = code:match("^([^\n]+)\n(.+)$")
    if first ~= header then return nil, "Paste a Wayflare library code." end

    local pending = {}
    for line in (body .. "\n"):gmatch("([^\n]*)\n") do
        local kind, id, x, y, name = line:match("^(%a+)\t(%d+)\t(%d+)\t(%d+)\t(.+)$")
        id, x, y = tonumber(id), tonumber(x), tonumber(y)
        if not (kind and kinds[kind] and id and id > 0 and id <= 2147483647
                and x and y and x <= 10000 and y <= 10000 and cleanName(name) == name) then
            return nil, "Invalid location on line " .. (#pending + 2) .. ". Nothing imported."
        end
        if #pending >= maxEntries then return nil, "This code has too many locations." end
        pending[#pending + 1] = {id, x / 100, y / 100, name, kind, nil, "Imported from a shared library.", nil, true}
    end

    local seen = {{}, {}}
    for index, entries in ipairs({learned, saved}) do
        for _, entry in ipairs(entries) do seen[index][key(entry)] = true end
    end
    local added = 0
    for _, entry in ipairs(pending) do
        local isSaved = entry[5] == "saved"
        local entries = isSaved and saved or learned
        local keys = seen[isSaved and 2 or 1]
        local entryKey = key(entry)
        if not keys[entryKey] then
            entries[#entries + 1] = entry
            keys[entryKey] = true
            added = added + 1
        end
    end
    return added, #pending - added
end
