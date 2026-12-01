local addonName, atlas = ...
local map, pane, provider
local selected
local query, offset = "", 0
local matches, searchStatus = {}, "Type an NPC name or title to search."
local rows = {}
local pageSize = 6
local pinLimit = 100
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

local function collect(mapID)
    if not mapID then return matches end
    local results = {}
    for _, entry in ipairs(matches) do
        if entry[1] == mapID then results[#results + 1] = entry end
    end
    return results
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
    self.face:SetColorTexture(0.38, 0.94, 0.84, 1)
    self.rim:SetColorTexture(selected == entry and 0.92 or 0.04, selected == entry and 0.98 or 0.1, 0.14, 1)
    self.glyph:SetText("+")
    self:SetPosition(entry[2] / 100, entry[3] / 100)
end

function WayflareLocationPinMixin:OnMouseEnter()
    local entry = self.entry
    if not entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(entry[4], 1, 0.9, 0.7, true)
    if entry[5] and entry[5] ~= "" then GameTooltip:AddLine(entry[5], 0.85, 0.88, 0.92, true) end
    GameTooltip:AddLine("QuestieDB  |  " .. location(entry), 0.55, 0.9, 0.85)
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
    pane.note:SetText(selected and (selected[5] or "") or "")
    pane.waypoint:SetEnabled(selected ~= nil)
end

local function drawRows()
    if not pane or not pane:IsShown() then return end
    local activeMap = map:GetMapID()
    local results = collect(pane.thisMap and activeMap or nil)
    offset = math.max(0, math.min(offset, #results - pageSize))
    pane.count:SetText(#results == 0 and (searchStatus ~= "" and searchStatus or "No matching QuestieDB locations.") or
        string.format("%d–%d of %d locations", offset + 1, math.min(offset + pageSize, #results), #results))
    for index, row in ipairs(rows) do
        local entry = results[offset + index]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            row.name:SetText(entry[4])
            local meta = zoneName(entry[1]) .. " / " .. location(entry)
            if entry[5] and entry[5] ~= "" then meta = entry[5] .. "  ·  " .. meta end
            row.meta:SetText(meta)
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
    pane:SetSize(330, 525)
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
    label(bar, "GameFontHighlightSmall", 16, -36, "QUESTIEDB NPC ATLAS")
    button(pane, 296, -10, 24, 24, "X", function() pane:Hide() end)

    local search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    search:SetSize(260, 28)
    search:SetPoint("TOPLEFT", 20, -60)
    search:SetAutoFocus(false)
    search:SetMaxLetters(100)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    local placeholder = label(search, "GameFontDisableSmall", 2, -8, "Search NPC name or title")
    search:SetScript("OnTextChanged", function(self)
        query = self:GetText():lower():match("^%s*(.-)%s*$")
        placeholder:SetShown(self:GetText() == "")
        offset, selected, matches = 0, nil, {}
        searchStatus = query == "" and "Type an NPC name or title to search." or "Searching QuestieDB…"
        pane.status:SetText("")
        refresh()
        atlas.SearchQuestie(query, function(entries, message)
            matches, searchStatus = entries, message or ""
            refresh()
        end)
    end)
    button(pane, 288, -61, 26, 25, "X", function() search:SetText(""); search:ClearFocus() end)

    button(pane, 14, -96, 125, 23, "All maps", function(self)
        pane.thisMap = not pane.thisMap
        offset = 0
        self:SetText(pane.thisMap and "Current map" or "All maps")
        drawRows()
    end)
    button(pane, 216, -96, 98, 23, WayflareDB.pins and "Pins on" or "Pins off", function(self)
        WayflareDB.pins = not WayflareDB.pins
        self:SetText(WayflareDB.pins and "Pins on" or "Pins off")
        refresh()
    end)

    for index = 1, pageSize do
        local row = button(pane, 14, -127 - (index - 1) * 39, 300, 36, "", function(self)
            if self.entry then choose(self.entry, true) end
        end)
        row.name = label(row, "GameFontHighlight", 10, -4)
        row.name:SetWidth(260)
        row.name:SetWordWrap(false)
        row.meta = label(row, "GameFontDisableSmall", 10, -20)
        row.meta:SetWidth(280)
        row.meta:SetWordWrap(false)
        rows[index] = row
    end
    local function scroll(delta)
        offset = offset + delta
        drawRows()
    end
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel", function(_, delta) scroll(-delta) end)
    pane.prev = button(pane, 14, -365, 30, 23, "<", function() scroll(-pageSize) end)
    pane.next = button(pane, 284, -365, 30, 23, ">", function() scroll(pageSize) end)
    pane.count = label(pane, "GameFontHighlightSmall", 48, -370)
    pane.count:SetWidth(233)
    pane.count:SetJustifyH("CENTER")
    pane.name = label(pane, "GameFontNormal", 16, -399)
    pane.name:SetWidth(298)
    pane.name:SetWordWrap(false)
    pane.coords = label(pane, "GameFontHighlightSmall", 16, -417)
    pane.note = label(pane, "GameFontDisableSmall", 16, -433)
    pane.note:SetSize(298, 29)
    pane.note:SetJustifyV("TOP")
    pane.waypoint = button(pane, 14, -469, 145, 26, "Set waypoint", function()
        if selected then waypoint(selected) end
    end)
    pane.status = label(pane, "GameFontHighlightSmall", 16, -504, "")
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
            if selected and selected[1] == id then currentMap:AcquirePin(pinTemplate, selected) end
            local count = 0
            for _, entry in ipairs(collect(id)) do
                if entry ~= selected then
                    if count == pinLimit then break end
                    currentMap:AcquirePin(pinTemplate, entry)
                    count = count + 1
                end
            end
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

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        if type(WayflareDB) ~= "table" then WayflareDB = {} end
        if WayflareDB.pins == nil then WayflareDB.pins = true end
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
    local command = message:match("^%s*(%S*)"):lower()
    if command == "resetbutton" then
        WayflareDB.launcherPosition = nil
        if launcher then placeLauncher() end
    elseif command == "" then
        toggleAtlas()
    else
        say("/wf opens the QuestieDB atlas. /wf resetbutton returns the button to the minimap.")
    end
end
