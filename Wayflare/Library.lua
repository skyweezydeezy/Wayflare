local _, atlas = ...
local header = "WAYFLARE-2"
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

local function npcTitle(name)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return end
    local ok, tooltip = pcall(C_TooltipInfo.GetUnit, "npc", true)
    if not ok or not tooltip then return end
    local line = tooltip.lines and tooltip.lines[2]
    if not line or (issecretvalue and issecretvalue(line.type)) or line.type ~= 0 then return end
    local text = line.leftText
    if (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return end
    local title = cleanName(text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    if not title or title == name or title:find("%d") then return end
    for _, getter in ipairs({UnitCreatureType or false, UnitCreatureFamily or false, UnitFactionGroup or false}) do
        if getter then
            local value, localized = getter("npc")
            if title == cleanName(value) or title == cleanName(localized) then return end
        end
    end
    return title:match("^<(.+)>$") or title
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
    entry[10] = npcTitle(name)
    local entryKey = key(entry)
    for _, old in ipairs(library) do
        if key(old) == entryKey then
            old[2], old[3], old[4] = x, y, name
            if old[9] or old[5] == "npc" or kind == "quest" then old[5] = kind end
            old[7], old[9] = entry[7], nil
            old[10] = entry[10] or old[10]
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
                    math.floor(entry[2] * 100 + 0.5), math.floor(entry[3] * 100 + 0.5), name, cleanName(entry[10]) or "",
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
    if first ~= header and first ~= "WAYFLARE-1" then return nil, "Paste a Wayflare library code." end

    local pending = {}
    for line in (body .. "\n"):gmatch("([^\n]*)\n") do
        local kind, id, x, y, name, title
        if first == header then
            kind, id, x, y, name, title = line:match("^(%a+)\t(%d+)\t(%d+)\t(%d+)\t([^\t]+)\t([^\t]*)$")
        else
            kind, id, x, y, name = line:match("^(%a+)\t(%d+)\t(%d+)\t(%d+)\t(.+)$")
        end
        if title == "" then title = nil end
        id, x, y = tonumber(id), tonumber(x), tonumber(y)
        if not (kind and kinds[kind] and id and id > 0 and id <= 2147483647
                and x and y and x <= 10000 and y <= 10000 and cleanName(name) == name and (not title or cleanName(title) == title)) then
            return nil, "Invalid location on line " .. (#pending + 2) .. ". Nothing imported."
        end
        if #pending >= maxEntries then return nil, "This code has too many locations." end
        pending[#pending + 1] = {id, x / 100, y / 100, name, kind, nil, "Imported from a shared library.", nil, true, title}
    end

    local seen = {{}, {}}
    for index, entries in ipairs({learned, saved}) do
        for _, entry in ipairs(entries) do seen[index][key(entry)] = entry end
    end
    local added, enriched = 0, 0
    for _, entry in ipairs(pending) do
        local isSaved = entry[5] == "saved"
        local entries = isSaved and saved or learned
        local keys = seen[isSaved and 2 or 1]
        local entryKey = key(entry)
        local existing = keys[entryKey]
        if not existing then
            entries[#entries + 1] = entry
            keys[entryKey] = entry
            added = added + 1
        elseif not existing[10] and entry[10] then
            existing[10] = entry[10]
            enriched = enriched + 1
        end
    end
    return added, #pending - added - enriched, enriched
end
