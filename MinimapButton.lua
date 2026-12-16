-- MinimapButton.lua: a standalone minimap button (no library). Left-click opens the settings,
-- right-click switches the addon on or off, drag to move it around the minimap.
local ADDON, ns = ...

local Btn = {}
ns.MinimapButton = Btn

local ICON = 134943
local RADIUS_PAD = 5

-- Pure helpers (tested without the client).
function Btn.OffsetFor(angleDeg, radius)
    local a = math.rad(angleDeg)
    return math.cos(a) * radius, math.sin(a) * radius
end

function Btn.AngleFrom(centerX, centerY, cursorX, cursorY)
    return math.deg(math.atan2(cursorY - centerY, cursorX - centerX)) % 360
end

local button

local function place()
    if not button then return end
    local radius = (Minimap:GetWidth() / 2) + RADIUS_PAD
    local x, y = Btn.OffsetFor(ns.db.minimap.angle or 215, radius)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function dragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.db.minimap.angle = Btn.AngleFrom(mx, my, cx / scale, cy / scale)
    place()
end

local function tooltip(self)
    if not GameTooltip.SetOwner then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Litany Coach")
    local state = ns.db.enabled and "|cff66ff66on|r" or "|cffff6666off|r"
    GameTooltip:AddLine("Status: " .. state, 1, 1, 1)
    if ns.Talents then GameTooltip:AddLine("Litany of Light: " .. ns.Talents.Describe(), 0.8, 0.8, 0.8) end
    GameTooltip:AddLine("Left-click: settings", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: turn on or off", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Drag: move", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function Btn.Create()
    if button then return button end
    button = CreateFrame("Button", "LitanyCoachMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetTexture(ICON)
    icon:SetPoint("CENTER", button, "CENTER", 0, 1)
    button.icon = icon

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.db.enabled = not ns.db.enabled
            if ns.ApplyState then ns.ApplyState() end
            if ns.RefreshSettings then ns.RefreshSettings() end
            print("|cff66ccffLitanyCoach:|r " .. (ns.db.enabled and "on" or "off"))
        else
            ns.OpenSettings()
        end
    end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", dragUpdate) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", function() if GameTooltip.Hide then GameTooltip:Hide() end end)

    place()
    button:SetShown(not ns.db.minimap.hide)
    return button
end

function Btn.Update()
    if not button then return end
    place()
    button:SetShown(not ns.db.minimap.hide)
    if button.icon.SetDesaturated then button.icon:SetDesaturated(not ns.db.enabled) end
end

ns.Loader.Mark("MinimapButton")
