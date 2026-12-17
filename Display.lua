-- Display.lua: a small movable panel showing your last heal and whether it
-- triggered Litany of Light, plus simple session counters.
local ADDON, ns = ...

local Display = {}
ns.Display = Display

local GREEN = { 0.2, 1.0, 0.3 }
local RED = { 1.0, 0.25, 0.2 }
local GREY = { 0.75, 0.75, 0.75 }

local WIDTH = 250
local MIN_SCALE, MAX_SCALE = 0.5, 3          -- same limits as the saved `scale` setting
local frame

local function spellIcon(name)
    -- Icon lookup is best-effort; the panel works without it.
    if C_Spell and C_Spell.GetSpellInfo and name then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(info) == "table" and info.iconID then return info.iconID end
    end
    return 134400
end

function Display.Create()
    if frame then return frame end
    frame = CreateFrame("Frame", "LitanyCoachFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, 52)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        frame:SetBackdropColor(0, 0, 0, 0.55)
        frame:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    end

    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(36, 36)
    frame.icon:SetPoint("LEFT", frame, "LEFT", 8, 0)

    frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.status:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", 8, -2)
    frame.status:SetJustifyH("LEFT")
    if frame.status.SetWordWrap then frame.status:SetWordWrap(false) end

    frame.detail = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.detail:SetPoint("BOTTOMLEFT", frame.icon, "BOTTOMRIGHT", 8, 2)
    frame.detail:SetJustifyH("LEFT")
    if frame.detail.SetWordWrap then frame.detail:SetWordWrap(false) end

    frame:SetScript("OnDragStart", function(self)
        if not ns.db.locked then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        if p then ns.db.point = { p, "UIParent", rp, x, y } end
    end)

    -- Resize grip, bottom-right corner. Dragging it scales the whole panel; the top-left corner stays put.
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or ns.db.locked then return end
        local s, left, top = frame:GetScale(), frame:GetLeft(), frame:GetTop()
        if not (left and top) then return end
        local fromLeft, fromTop = left * s, top * s          -- the fixed corner, in screen units
        self:SetScript("OnUpdate", function()
            -- OnUpdate has no error guard of its own, so this carries one (GOTCHAS: timers).
            pcall(function()
                local cx = GetCursorPosition() / UIParent:GetEffectiveScale()
                local scale = math.max(MIN_SCALE, math.min(MAX_SCALE, (cx - fromLeft) / WIDTH))
                scale = math.floor(scale * 100 + 0.5) / 100
                frame:SetScale(scale)
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", fromLeft / scale, fromTop / scale)
            end)
        end)
    end)
    local function finish(self)
        if not self:GetScript("OnUpdate") then return end
        self:SetScript("OnUpdate", nil)
        ns.db.scale = frame:GetScale()
        local p, _, rp, x, y = frame:GetPoint()
        if p then ns.db.point = { p, "UIParent", rp, x, y } end
    end
    grip:SetScript("OnMouseUp", finish)
    grip:SetScript("OnHide", finish)
    grip:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Resize the panel", 1, 1, 1)
        GameTooltip:AddLine("Drag to make the panel bigger or smaller. Lock the panel position to hide this corner.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    frame.grip = grip
    grip:SetShown(not ns.db.locked)

    local p = ns.db.point
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
    frame:SetScale(ns.db.scale or 1)
    return frame
end

local function color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- The panel keeps a fixed width; each line of text shrinks until it fits beside the icon.
local MIN_SIZE = 7
local TEXT_WIDTH = WIDTH - 8 - 36 - 8 - 8      -- left padding, icon, gap, right padding

local function shrinkToFit(fs)
    if not (fs.GetFont and fs.SetFont) then return end
    if not fs.baseFont then
        local path, size, flags = fs:GetFont()
        if not path or not size then return end
        fs.baseFont = { path, size, flags }
    end
    local path, size, flags = fs.baseFont[1], fs.baseFont[2], fs.baseFont[3]
    fs:SetFont(path, size, flags)
    local w = fs:GetStringWidth() or 0
    if w > TEXT_WIDTH and w > 0 then
        fs:SetFont(path, math.max(MIN_SIZE, math.floor(size * TEXT_WIDTH / w)), flags)
    end
end

local function fit()
    if not frame then return end
    shrinkToFit(frame.status)
    shrinkToFit(frame.detail)
end

-- verdict: "first" | "proc" | "repeat" | nil (nothing cast yet)
function Display.Update(core, lastName, verdict, note)
    if not frame then return end
    local s = core.stats
    if note then
        frame.status:SetText("Litany Coach")
        color(frame.status, GREY)
        frame.detail:SetText(note)
        frame.icon:SetTexture(134943)
        fit()
        return
    end
    if not lastName then
        frame.status:SetText("Litany: ready")
        color(frame.status, GREY)
        frame.detail:SetText("Cast any heal")
        frame.icon:SetTexture(134400)
        fit()
        return
    end
    frame.icon:SetTexture(spellIcon(lastName))
    if verdict == "repeat" then
        frame.status:SetText("REPEAT: " .. lastName)
        color(frame.status, RED)
    elseif verdict == "proc" then
        frame.status:SetText("Litany: " .. lastName)
        color(frame.status, GREEN)
    else
        frame.status:SetText(lastName)
        color(frame.status, GREY)
    end
    local rate = core:ProcRate()
    frame.detail:SetText(string.format("Procs %d  Repeats %d  Streak %d%s",
        s.procs, s.repeats, s.streak, rate and string.format("  (%d%%)", math.floor(rate * 100 + 0.5)) or ""))
    fit()
end

-- The resize corner shows only while the panel is unlocked.
function Display.ApplyLock()
    if frame and frame.grip then frame.grip:SetShown(not ns.db.locked) end
end

function Display.SetShown(show)
    if not frame then return end
    frame:SetShown(show)
end

ns.Loader.Mark("Display")
