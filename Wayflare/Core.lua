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
    npc = {0.58, 0.77, 1},
    saved = {0.81, 0.66, 1},
}
local symbols = {quest = "!", service = "+", npc = "•", saved = "*"}
local categoryNames = {quest = "Quest giver", service = "Service NPC", npc = "NPC", saved = "Saved location"}
local pinTemplate = "WayflareLocationPinTemplate"
local refresh, choose, openAtlas

local function say(message)
    print("|cff62efd5Wayflare|r  " .. message)
end

local function zoneName(id)
    local info = C_Map.GetMapInfo(id)
    return info and info.name or ("Map " .. id)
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
    if query == "" then return true end
    local searchable = entry[4] .. " " .. zoneName(entry[1]) .. " " .. (entry[7] or "") .. " " .. (entry[10] or "")
    return searchable:lower():find(query, 1, true) ~= nil
end

local function collect(mapID)
    local matches = {}
    for _, entries in ipairs({WayflareDB.learned, WayflareDB.saved}) do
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
    if entry[10] then GameTooltip:AddLine(entry[10], 0.85, 0.88, 0.92, true) end
    GameTooltip:AddLine(categoryNames[entry[5]] .. "  |  " .. location(entry), 0.55, 0.9, 0.85)
    if entry[7] and entry[7] ~= "" then GameTooltip:AddLine(entry[7], 0.86, 0.88, 0.92, true) end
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
    pane.note:SetText(selected and selected[10] and (selected[10] .. "\n" .. note) or note)
    pane.waypoint:SetEnabled(selected ~= nil)
    pane.remove:SetShown(selected ~= nil)
end

local function drawRows()
    if not pane or not pane:IsShown() then return end
    local activeMap = map:GetMapID()
    results = collect(pane.thisMap and activeMap or nil)
    offset = math.max(0, math.min(offset, #results - pageSize))
    pane.count:SetText(#results == 0 and "No locations. Speak to an NPC or import a library." or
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
            row.meta:SetText(entry[10] or (zoneName(entry[1]) .. "  /  " .. location(entry)))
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

local function createLibraryPanel(parent)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", 8, -54)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetFrameLevel(parent:GetFrameLevel() + 10)
    panel:EnableMouse(true)
    panel:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    panel:SetBackdropColor(0.045, 0.075, 0.105, 1)
    panel:SetBackdropBorderColor(0.24, 0.48, 0.49, 1)
    panel:Hide()

    label(panel, "GameFontNormalLarge", 12, -12, "Share locations")
    local help = label(panel, "GameFontHighlightSmall", 12, -38,
        "Export to copy your library, or replace this text with a friend's code and select Import.")
    help:SetWidth(275)
    button(panel, 276, -8, 25, 24, "X", function() panel:Hide() end)

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -75)
    scroll:SetPoint("BOTTOMRIGHT", -32, 104)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(GameFontHighlightSmall)
    edit:SetWidth(266)
    edit:SetHeight(305)
    edit:SetTextInsets(4, 4, 4, 4)
    edit:SetScript("OnEscapePressed", edit.ClearFocus)
    scroll:SetScrollChild(edit)
    fill(scroll, "BACKGROUND", 0.02, 0.04, 0.06, 1)

    local status = label(panel, "GameFontHighlightSmall", 12, -444)
    status:SetWidth(285)
    button(panel, 12, -401, 140, 26, "Export", function()
        local code, errorMessage = atlas.ExportLibrary(WayflareDB.learned, WayflareDB.saved)
        if not code then status:SetText(errorMessage); return end
        edit:SetText(code)
        edit:SetFocus()
        edit:HighlightText()
        status:SetText("Press Ctrl+C to copy, then send the code to a friend.")
    end)
    button(panel, 161, -401, 140, 26, "Import", function()
        local added, skipped, enriched = atlas.ImportLibrary(edit:GetText(), WayflareDB.learned, WayflareDB.saved)
        if not added then status:SetText(skipped); return end
        edit:ClearFocus()
        status:SetText(string.format("Imported %d. Added %d titles. Skipped %d duplicates.", added, enriched, skipped))
        refresh()
    end)
    panel:SetScript("OnHide", function() edit:ClearFocus() end)
    return panel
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
    local placeholder = label(search, "GameFontDisableSmall", 2, -8, "Search name, title, or zone")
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
    button(pane, 115, -128, 95, 23, "Library", function()
        pane.library:SetShown(not pane.library:IsShown())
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
    pane.remove = button(pane, 166, -501, 148, 26, "Remove location", function()
        local entries = selected[5] == "saved" and WayflareDB.saved or WayflareDB.learned
        for index, entry in ipairs(entries) do
            if entry == selected then
                table.remove(entries, index)
                selected = nil
                refresh()
                break
            end
        end
    end)
    pane.status = label(pane, "GameFontHighlightSmall", 16, -536, "")
    pane.status:SetTextColor(0.38, 0.94, 0.84)
    pane.library = createLibraryPanel(pane)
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

local function toggleAtlas()
    if pane and pane:IsShown() then pane:Hide() else openAtlas() end
end

local launcher

local function placeLauncher()
    launcher:ClearAllPoints()
    local position = WayflareDB.launcherPosition
    if type(position) == "table" and type(position.x) == "number" and type(position.y) == "number"
        and position.x >= 0 and position.x <= 1 and position.y >= 0 and position.y <= 1 then
        launcher:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
            position.x * UIParent:GetWidth(), position.y * UIParent:GetHeight())
    elseif Minimap then
        launcher:SetPoint("CENTER", Minimap, "CENTER", -Minimap:GetWidth() * 0.46, Minimap:GetHeight() * 0.20)
    else
        launcher:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -175, -65)
    end
end

local function createLauncher()
    launcher = CreateFrame("Button", "WayflareLauncher", UIParent)
    launcher:SetSize(28, 28)
    launcher:SetFrameStrata("HIGH")
    launcher:SetClampedToScreen(true)
    launcher:SetMovable(true)
    launcher:EnableMouse(true)
    launcher:RegisterForClicks("LeftButtonUp")
    launcher:RegisterForDrag("LeftButton")

    local logo = launcher:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("CENTER", 0, 1)
    logo:SetSize(19, 19)
    logo:SetTexture("Interface\\AddOns\\Wayflare\\AddonIcon")
    local mask = launcher:CreateMaskTexture()
    mask:SetAllPoints(logo)
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    logo:AddMaskTexture(mask)

    local rim = launcher:CreateTexture(nil, "OVERLAY")
    rim:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    rim:SetSize(49, 49)
    rim:SetPoint("TOPLEFT", 0, 0)
    launcher:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    launcher:SetScript("OnClick", toggleAtlas)
    launcher:SetScript("OnDragStart", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        self:StartMoving()
    end)
    launcher:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local w, h = UIParent:GetSize()
        if x and y and w > 0 and h > 0 then
            WayflareDB.launcherPosition = {x = x / w, y = y / h}
        end
        placeLauncher()
    end)
    launcher:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:AddLine("Wayflare", 1, 0.82, 0)
        GameTooltip:AddLine("Click to open the NPC atlas. Drag to move.", 1, 1, 1)
        GameTooltip:Show()
    end)
    launcher:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    placeLauncher()
end

local function saveLocation(name)
    if name == "" then
        say("Use /wf save followed by a name to save a custom pin.")
        return
    end
    name = name:gsub("|", ""):sub(1, 80)
    if name == "" then return end
    local id, x, y = atlas.GetLocation()
    if not id then
        say("Your current map position is unavailable.")
        return
    end
    local saved = WayflareDB.saved
    local entry = {id, x, y, name, "saved", nil, "Recorded at your position."}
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
local interactions = {
    GOSSIP_SHOW = "npc",
    QUEST_GREETING = "quest",
    QUEST_DETAIL = "quest",
    QUEST_PROGRESS = "quest",
    QUEST_COMPLETE = "quest",
    MERCHANT_SHOW = "service",
    TRAINER_SHOW = "service",
    TAXIMAP_OPENED = "service",
}
for event in pairs(interactions) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        if type(WayflareDB) ~= "table" then WayflareDB = {} end
        if type(WayflareDB.saved) ~= "table" then WayflareDB.saved = {} end
        if type(WayflareDB.learned) ~= "table" then WayflareDB.learned = {} end
        if WayflareDB.pins == nil then WayflareDB.pins = true end
    elseif WayflareDB and interactions[event] then
        local kind = interactions[event]
        if event == "GOSSIP_SHOW" and C_GossipInfo
                and C_GossipInfo.GetNumAvailableQuests and C_GossipInfo.GetNumActiveQuests then
            local available = C_GossipInfo.GetNumAvailableQuests()
            local active = C_GossipInfo.GetNumActiveQuests()
            if not (issecretvalue and (issecretvalue(available) or issecretvalue(active)))
                and ((available or 0) > 0 or (active or 0) > 0) then
                kind = "quest"
            end
        end
        local entry, isNew = atlas.LearnNPC(kind, WayflareDB.learned)
        if entry then
            if isNew then say("Learned " .. entry[4] .. " at " .. location(entry)) end
            refresh()
        end
    elseif event == "PLAYER_LOGIN" and WayflareDB then
        createLauncher()
        attachMap()
    elseif event == "ADDON_LOADED" and name == "Blizzard_WorldMap" and WayflareDB then
        attachMap()
    end
end)

SLASH_WAYFLARE1 = "/wayflare"
SLASH_WAYFLARE2 = "/wf"
SlashCmdList.WAYFLARE = function(message)
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "library" then
        openAtlas()
        if pane and pane:IsShown() then pane.library:Show() end
    elseif command == "save" then
        saveLocation(argument)
    elseif command == "resetbutton" then
        WayflareDB.launcherPosition = nil
        if launcher then placeLauncher() end
    elseif command == "" then
        toggleAtlas()
    else
        say("/wf opens the atlas. /wf library shares locations. /wf save <name> adds a custom pin. /wf resetbutton puts the button back on the minimap.")
    end
end
