local addonName, atlas = ...
local map, pane, provider
local selected, results
local query, category, offset = "", "all", 0
local rows, filters = {}, {}
local pageSize = 6
local accents = {
    all = {0.38, 0.94, 0.84},
    quest = {1, 0.76, 0.36},
    service = {0.38, 0.94, 0.84},
    saved = {0.81, 0.66, 1},
}
local symbols = {quest = "!", service = "+", saved = "*"}
local categoryNames = {quest = "Quest giver", service = "Service NPC", saved = "Saved location"}
local pinTemplate = "WayflareLocationPinTemplate"
local refresh, choose, openAtlas, saveLocation

local function say(message)
    print("|cff62efd5Wayflare|r  " .. message)
end

local function zoneName(id)
    local info = C_Map.GetMapInfo(id)
    return info and info.name or atlas.zones[id] or ("Map " .. id)
end

local function location(entry)
    return string.format("%.1f, %.1f", entry[2], entry[3])
end

local function label(parent, font, x, y, value)
    local output = parent:CreateFontString(nil, "OVERLAY", font)
    output:SetPoint("TOPLEFT", x, y)
    output:SetJustifyH("LEFT")
    output:SetText(value or "")
    return output
end

local function fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function button(parent, x, y, width, height, title, action)
    local control = CreateFrame("Button", nil, parent)
    control:SetPoint("TOPLEFT", x, y)
    control:SetSize(width, height)
    control.background = fill(control, "BACKGROUND", 0.09, 0.14, 0.18, 1)
    control:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    control:SetNormalFontObject(GameFontHighlightSmall)
    control:SetDisabledFontObject(GameFontDisableSmall)
    control:SetText(title)
    control:SetScript("OnClick", action)
    return control
end

local function visible(entry, mapID)
    if mapID and entry[1] ~= mapID then return false end
    if category ~= "all" and entry[5] ~= category then return false end
    if not WayflareDB.allFactions and entry[6] and entry[6] ~= UnitFactionGroup("player") then
        return false
    end
    if query == "" then return true end
    local searchable = entry[4] .. " " .. zoneName(entry[1]) .. " " .. (entry[7] or "")
    return searchable:lower():find(query, 1, true) ~= nil
end

local function collect(mapID)
    local matches = {}
    for _, entries in ipairs({atlas.entries, WayflareDB.saved}) do
        for _, entry in ipairs(entries) do
            if visible(entry, mapID) then matches[#matches + 1] = entry end
        end
    end
    table.sort(matches, function(a, b)
        if a[4] == b[4] then return a[1] < b[1] end
        return a[4] < b[4]
    end)
    return matches
end

local function waypoint(entry)
    if not (C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(entry[1])
            and UiMapPoint and C_Map.SetUserWaypoint) then
        pane.status:SetText("Waypoints unavailable on this map.")
        return
    end
    local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(entry[1], entry[2] / 100, entry[3] / 100))
    if not ok then
        pane.status:SetText("Waypoint unavailable right now.")
        return
    end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    pane.status:SetText("Waypoint requested at " .. location(entry))
end

WayflareLocationPinMixin = {}

function WayflareLocationPinMixin:OnLoad()
    self:SetScalingLimits(1, 1, 1)
    self.rim = fill(self, "BACKGROUND", 0, 0, 0, 1)
    self.face = self:CreateTexture(nil, "ARTWORK")
    self.face:SetPoint("TOPLEFT", 2, -2)
    self.face:SetPoint("BOTTOMRIGHT", -2, 2)
    self.glyph = self:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.glyph:SetPoint("CENTER")
    self.glyph:SetTextColor(0.03, 0.08, 0.1)
end

function WayflareLocationPinMixin:OnAcquired(entry)
    self.entry = entry
    local color = accents[entry[5]]
    self.face:SetColorTexture(color[1], color[2], color[3], 1)
    self.rim:SetColorTexture(selected == entry and 0.92 or 0.04, selected == entry and 0.98 or 0.1, 0.14, 1)
    self.glyph:SetText(symbols[entry[5]])
    self:SetPosition(entry[2] / 100, entry[3] / 100)
end

function WayflareLocationPinMixin:OnMouseEnter()
    local entry = self.entry
    if not entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(entry[4], 1, 0.9, 0.7, true)
    GameTooltip:AddLine(categoryNames[entry[5]] .. "  |  " .. location(entry), 0.55, 0.9, 0.85)
    if entry[7] and entry[7] ~= "" then GameTooltip:AddLine(entry[7], 0.86, 0.88, 0.92, true) end
    if entry[8] then GameTooltip:AddLine("Classic reference. Verify in Forever.", 1, 0.76, 0.36) end
    GameTooltip:Show()
end

function WayflareLocationPinMixin:OnMouseLeave()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

function WayflareLocationPinMixin:OnReleased()
    self:OnMouseLeave()
    self.entry = nil
end

function WayflareLocationPinMixin:OnClick(mouseButton)
    if mouseButton == "LeftButton" and self.entry then
        choose(self.entry, false)
    end
end

local function drawDetails()
    pane.name:SetText(selected and selected[4] or "Select an NPC or map pin")
    pane.coords:SetText(selected and (zoneName(selected[1]) .. "   /   " .. location(selected)) or "")
    local note = selected and selected[7] or ""
    if selected and selected[8] then
        note = (note ~= "" and (note .. "\n") or "") .. "Classic reference. Verify in Forever."
    end
    pane.note:SetText(note)
    pane.waypoint:SetEnabled(selected ~= nil)
    local isSaved = selected ~= nil and selected[5] == "saved"
    pane.remove:SetShown(isSaved)
    pane.save:SetShown(not isSaved)
end

local function drawRows()
    if not pane or not pane:IsShown() then return end
    local activeMap = map:GetMapID()
    results = collect(pane.thisMap and activeMap or nil)
    offset = math.max(0, math.min(offset, #results - pageSize))
    pane.count:SetText(#results == 0 and "No matches. Try All zones or clear your search." or
        string.format("%d–%d of %d locations", offset + 1, math.min(offset + pageSize, #results), #results))
    for index, row in ipairs(rows) do
        local entry = results[offset + index]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            local color = accents[entry[5]]
            row.kind:SetText(symbols[entry[5]])
            row.kind:SetTextColor(color[1], color[2], color[3])
            row.name:SetText(entry[4])
            row.meta:SetText(zoneName(entry[1]) .. "  /  " .. location(entry))
            row.background:SetColorTexture(0.09, selected == entry and 0.28 or 0.14,
                selected == entry and 0.28 or 0.18, 1)
        end
    end
    pane.prev:SetEnabled(offset > 0)
    pane.next:SetEnabled(offset + pageSize < #results)
    drawDetails()
end

refresh = function()
    if provider then provider:RefreshAllData() end
    drawRows()
end

choose = function(entry, navigate)
    selected = entry
    pane:Show()
    pane.status:SetText("")
    if navigate then map:SetMapID(entry[1]) end
    refresh()
end

local function createAtlas()
    pane = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    pane:SetSize(330, 557)
    pane:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
    pane:SetFrameStrata("DIALOG")
    pane:SetClampedToScreen(true)
    pane:SetMovable(true)
    pane:EnableMouse(true)
    pane:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    pane:SetBackdropColor(0.045, 0.075, 0.105, 0.98)
    pane:SetBackdropBorderColor(0.24, 0.48, 0.49, 1)
    pane:Hide()

    local bar = CreateFrame("Frame", nil, pane)
    bar:SetPoint("TOPLEFT", 0, -1)
    bar:SetSize(294, 53)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() pane:StartMoving() end)
    bar:SetScript("OnDragStop", function() pane:StopMovingOrSizing() end)
    local title = label(bar, "GameFontNormalHuge", 15, -10, "WAYFLARE")
    title:SetTextColor(0.38, 0.94, 0.84)
    label(bar, "GameFontHighlightSmall", 16, -36, "NPC & QUEST ATLAS")
    button(pane, 296, -10, 24, 24, "X", function() pane:Hide() end)

    local search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    search:SetSize(260, 28)
    search:SetPoint("TOPLEFT", 20, -60)
    search:SetAutoFocus(false)
    search:SetMaxLetters(100)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    local placeholder = label(search, "GameFontDisableSmall", 2, -8, "Search NPC, quest, or zone")
    search:SetScript("OnTextChanged", function(self)
        query = self:GetText():lower():match("^%s*(.-)%s*$")
        placeholder:SetShown(self:GetText() == "")
        offset = 0
        refresh()
    end)
    button(pane, 288, -61, 26, 25, "X", function() search:SetText(""); search:ClearFocus() end)

    for index, filter in ipairs({{"all", "All"}, {"quest", "! Quests"}, {"service", "+ Services"}, {"saved", "* Saved"}}) do
        local key = filter[1]
        filters[key] = button(pane, 14 + (index - 1) * 76, -95, 72, 25, filter[2], function()
            category, offset = key, 0
            for name, control in pairs(filters) do
                control:SetEnabled(name ~= category)
            end
            refresh()
        end)
    end
    filters.all:Disable()
    button(pane, 14, -128, 95, 23, "All zones", function(self)
        pane.thisMap = not pane.thisMap
        offset = 0
        self:SetText(pane.thisMap and "Map zone" or "All zones")
        drawRows()
    end)
    button(pane, 115, -128, 95, 23, WayflareDB.allFactions and "Both factions" or "My faction", function(self)
        WayflareDB.allFactions = not WayflareDB.allFactions
        offset = 0
        self:SetText(WayflareDB.allFactions and "Both factions" or "My faction")
        refresh()
    end)
    button(pane, 216, -128, 98, 23, WayflareDB.pins and "Pins on" or "Pins off", function(self)
        WayflareDB.pins = not WayflareDB.pins
        self:SetText(WayflareDB.pins and "Pins on" or "Pins off")
        refresh()
    end)

    for index = 1, pageSize do
        local row = button(pane, 14, -159 - (index - 1) * 39, 300, 36, "", function(self)
            if self.entry then choose(self.entry, true) end
        end)
        row.kind = label(row, "GameFontNormalLarge", 9, -8)
        row.name = label(row, "GameFontHighlight", 28, -4)
        row.name:SetWidth(260)
        row.name:SetWordWrap(false)
        row.meta = label(row, "GameFontDisableSmall", 28, -20)
        rows[index] = row
    end
    local function scroll(delta)
        offset = offset + delta
        drawRows()
    end
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel", function(_, delta) scroll(-delta) end)
    pane.prev = button(pane, 14, -397, 30, 23, "<", function() scroll(-pageSize) end)
    pane.next = button(pane, 284, -397, 30, 23, ">", function() scroll(pageSize) end)
    pane.count = label(pane, "GameFontHighlightSmall", 48, -402)
    pane.count:SetWidth(233)
    pane.count:SetJustifyH("CENTER")
    pane.name = label(pane, "GameFontNormal", 16, -431)
    pane.name:SetWidth(298)
    pane.name:SetWordWrap(false)
    pane.coords = label(pane, "GameFontHighlightSmall", 16, -449)
    pane.note = label(pane, "GameFontDisableSmall", 16, -465)
    pane.note:SetSize(298, 29)
    pane.note:SetJustifyV("TOP")
    pane.waypoint = button(pane, 14, -501, 145, 26, "Set waypoint", function()
        if selected then waypoint(selected) end
    end)
    pane.save = button(pane, 166, -501, 148, 26, "Save targeted NPC", function()
        saveLocation("")
    end)
    pane.remove = button(pane, 166, -501, 148, 26, "Remove saved pin", function()
        for index, entry in ipairs(WayflareDB.saved) do
            if entry == selected then
                table.remove(WayflareDB.saved, index)
                selected = nil
                refresh()
                break
            end
        end
    end)
    pane.status = label(pane, "GameFontHighlightSmall", 16, -536, "")
    pane.status:SetTextColor(0.38, 0.94, 0.84)
end

local function attachMap()
    if map then return true end
    if not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasDataProviderMixin and MapCanvasPinMixin) then
        return false
    end
    map = WorldMapFrame
    WayflareLocationPinMixin = CreateFromMixins(MapCanvasPinMixin, WayflareLocationPinMixin)
    createAtlas()

    provider = CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(pinTemplate)
    end
    function provider:RefreshAllData()
        self:RemoveAllData()
        local currentMap = self:GetMap()
        local id = currentMap:GetMapID()
        if id and WayflareDB.pins then
            for _, entry in ipairs(collect(id)) do currentMap:AcquirePin(pinTemplate, entry) end
        end
        drawRows()
    end
    map:AddDataProvider(provider)
    local toggle = button(map, 0, 0, 80, 20, "Wayflare", function()
        if pane:IsShown() then pane:Hide() else openAtlas() end
    end)
    toggle:ClearAllPoints()
    toggle:SetPoint("TOPRIGHT", map, "TOPRIGHT", -38, -24)
    toggle:SetFrameLevel(map:GetFrameLevel() + 20)
    map:HookScript("OnHide", function() pane:Hide() end)
    return true
end

openAtlas = function()
    if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_WorldMap") end
    if not attachMap() then
        say("The world map is unavailable on this client.")
        return
    end
    if not map:IsShown() then ShowUIPanel(map) end
    if map:IsShown() then
        pane:Show()
        refresh()
    else
        say("Open the world map and try again.")
    end
end

saveLocation = function(name)
    if name == "" then
        if UnitExists("target") and not UnitIsPlayer("target") then
            local targetName = UnitName("target")
            if not (issecretvalue and issecretvalue(targetName)) then name = targetName or "" end
        end
        if name == "" then
            say("Target an NPC or type /wayflare save followed by a location name.")
            return
        end
    end
    name = name:gsub("|", ""):sub(1, 80)
    if name == "" then return end
    local id = C_Map.GetBestMapForUnit("player")
    local position = id and C_Map.GetPlayerMapPosition(id, "player")
    if (issecretvalue and issecretvalue(position)) or not position then
        say("Your current map position is unavailable.")
        return
    end
    local x, y = position:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then
        say("Your current map position is unavailable.")
        return
    end
    if not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return end
    local saved = WayflareDB.saved
    local entry = {id, x * 100, y * 100, name, "saved", nil, "Recorded at your position."}
    for index, old in ipairs(saved) do
        if old[1] == id and old[4]:lower() == name:lower() then
            saved[index] = entry
            if selected == old then selected = entry end
            refresh()
            if pane and pane:IsShown() then pane.status:SetText("Saved at " .. location(entry)) end
            say("Updated " .. name .. " at " .. location(entry))
            return
        end
    end
    saved[#saved + 1] = entry
    refresh()
    if pane and pane:IsShown() then pane.status:SetText("Saved at " .. location(entry)) end
    say("Saved " .. name .. " at " .. location(entry))
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        if type(WayflareDB) ~= "table" then WayflareDB = {} end
        if type(WayflareDB.saved) ~= "table" then WayflareDB.saved = {} end
        if WayflareDB.pins == nil then WayflareDB.pins = true end
    elseif (event == "PLAYER_LOGIN" or name == "Blizzard_WorldMap") and WayflareDB then
        attachMap()
    end
end)

SLASH_WAYFLARE1 = "/wayflare"
SLASH_WAYFLARE2 = "/wf"
SlashCmdList.WAYFLARE = function(message)
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "save" then
        saveLocation(argument)
    elseif command == "" then
        if pane and pane:IsShown() then pane:Hide() else openAtlas() end
    else
        say("/wf opens the atlas. /wf save [name] saves your current position.")
    end
end
