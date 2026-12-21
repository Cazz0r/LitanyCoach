-- SettingsPanel.lua: options page under Game Menu > Options > AddOns > Litany Coach.
-- Uses only plain widgets (checkbox, button, text) so it does not depend on newer templates.
local ADDON, ns = ...

local panel, category
local refreshers = {}

local function cycleNext(list, current)
    for i, v in ipairs(list) do
        if v.key == current then return list[i % #list + 1] end
    end
    return list[1]
end

local CHANNELS = { { key = "Master", label = "Master" }, { key = "SFX", label = "Effects" }, { key = "Music", label = "Music" },
    { key = "Ambience", label = "Ambience" }, { key = "Dialog", label = "Dialog" } }
local WHEN = { { key = "sent", label = "As the cast begins" }, { key = "success", label = "When the cast lands" } }

local function labelFor(list, key)
    for _, v in ipairs(list) do if v.key == key then return v.label end end
    return tostring(key)
end

-- CreateFrame that falls back to no template if this client does not know the template.
local function safeCreate(frameType, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, frameType, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(frameType, name, parent)
end

-- The About window: opens when a version label is clicked, or with /lcoach about.
-- Plain facts for a problem report.
local about
local function aboutLines()
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    add("Made by Cazz0r")
    add("Copyright (c) 2026 Cazz0r. All rights reserved.")
    add("Version " .. tostring(ns.Loader and ns.Loader.CODE_VERSION or "?"))
    local ok, gameVersion, gameBuild = pcall(GetBuildInfo)
    if ok and gameVersion then add(string.format("Game %s (build %s)", tostring(gameVersion), tostring(gameBuild))) end
    local dbOk, dbText = pcall(function() return ns.SavedVars and ns.dbReport and ns.SavedVars.StatusText(ns.dbReport) end)
    if dbOk and dbText then add("Saved data: " .. tostring(dbText)) end
    local talentOk, talentText = pcall(function() return ns.Talents and ns.Talents.Describe() end)
    if talentOk and talentText then add("Litany of Light: " .. tostring(talentText)) end
    return lines
end

function ns.ShowAbout()
    if not about then
        local f = safeCreate("Frame", "LitanyCoachAbout", UIParent, "BackdropTemplate")
        f:SetSize(380, 270)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        if f.SetBackdrop then
            f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
            f:SetBackdropColor(0.05, 0.05, 0.08, 0.97)
            f:SetBackdropBorderColor(0.4, 0.4, 0.45, 1)
        end
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -14)
        f.title:SetText("Litany Coach")
        local close = safeCreate("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
        close:SetScript("OnClick", function() f:Hide() end)
        f.facts = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.facts:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -46)
        f.facts:SetWidth(348); f.facts:SetJustifyH("LEFT")
        f.facts:SetSpacing(3)
        f.about = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.about:SetPoint("TOPLEFT", f.facts, "BOTTOMLEFT", 0, -14)
        f.about:SetWidth(348); f.about:SetJustifyH("LEFT")
        f.about:SetSpacing(3)
        f.about:SetText("Plays a warning sound when you cast the same heal twice in a row, so you keep Litany of Light's mana return going. It only listens to your own heals. It never casts anything for you.\n\nType /lcoach help for the commands, or /lcoach config for the settings.\n\nReporting a problem: type /lcoach version, then post what it shows, with what you saw, in the comments on the Litany Coach page on CurseForge. Suggestions and feature requests go there too.")
        f.ok = safeCreate("Button", nil, f, "UIPanelButtonTemplate")
        f.ok:SetSize(80, 22)
        f.ok:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
        f.ok:SetText("Close")
        f.ok:SetScript("OnClick", function() f:Hide() end)
        if UISpecialFrames then table.insert(UISpecialFrames, "LitanyCoachAbout") end
        about = f
    end
    about.facts:SetText(table.concat(aboutLines(), "\n"))
    about:Show()
    -- Fit the window to its text: the description follows the facts, and the Close button
    -- sits under both, however many lines the facts take.
    local factsH = about.facts.GetStringHeight and about.facts:GetStringHeight() or 0
    local aboutH = about.about.GetStringHeight and about.about:GetStringHeight() or 0
    if factsH > 0 and aboutH > 0 then about:SetHeight(46 + factsH + 14 + aboutH + 18 + 22 + 14) end
    return about
end

-- Makes a version label clickable: it opens the About window and lights up under the mouse.
function ns.LinkToAbout(label, parent)
    local b = safeCreate("Button", nil, parent)
    b:SetAllPoints(label)
    b:SetScript("OnClick", function() ns.ShowAbout() end)
    b:SetScript("OnEnter", function() if label.SetTextColor then label:SetTextColor(1, 1, 1) end end)
    b:SetScript("OnLeave", function() if label.SetTextColor then label:SetTextColor(0.5, 0.5, 0.5) end end)
    return b
end

local function build()
    panel = CreateFrame("Frame", "LitanyCoachSettings")
    panel.name = "Litany Coach"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("Litany Coach")
    -- Next to the title; click it for the About window.
    panel.versionText = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.versionText:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 2)
    panel.versionText:SetText("v" .. tostring(ns.Loader and ns.Loader.CODE_VERSION or "?"))
    panel.versionLink = ns.LinkToAbout(panel.versionText, panel)

    -- Records box, top right: your best streak and when you set it, with a button to clear it.
    local box = safeCreate("Frame", nil, panel, "BackdropTemplate")
    box:SetSize(320, 64)
    box:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -10)
    if box.SetBackdrop then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        box:SetBackdropColor(0, 0, 0, 0.35)
        box:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.6)
    end
    local recordTitle = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    recordTitle:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -8)
    local recordDate = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    recordDate:SetPoint("TOPLEFT", recordTitle, "BOTTOMLEFT", 0, -3)
    local recordRate = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    recordRate:SetPoint("TOPLEFT", recordDate, "BOTTOMLEFT", 0, -3)
    panel.recordBox = box
    local function refreshRecords()
        local best, life = ns.db.best, ns.db.lifetime
        if best.streak > 0 then
            recordTitle:SetText(string.format("Best streak: %d in a row", best.streak))
            recordDate:SetText(date("%a %d %b %Y, %H:%M", best.at))
        else
            recordTitle:SetText("Best streak: none yet")
            recordDate:SetText("Cast different heals one after another")
        end
        local judged = life.procs + life.repeats
        if judged > 0 then
            recordRate:SetText(string.format("Lifetime proc rate: %d%% (%d of %d heals)",
                math.floor(life.procs / judged * 100 + 0.5), life.procs, judged))
        else
            recordRate:SetText("Lifetime proc rate: none yet")
        end
    end
    refreshers[#refreshers + 1] = refreshRecords
    -- Called after each heal; only does anything while the page is open.
    function ns.RefreshRecords() if panel and panel:IsShown() then refreshRecords() end end
    -- Clearing asks twice: the first click arms the button for a few seconds.
    local clear = safeCreate("Button", nil, box, "UIPanelButtonTemplate")
    clear:SetSize(62, 22)
    clear:SetPoint("RIGHT", box, "RIGHT", -10, 0)
    clear:SetText("Clear")
    local armed = 0
    clear:SetScript("OnClick", function(self)
        if armed > 0 then
            armed = 0
            ns.db.best.streak, ns.db.best.at = 0, 0
            ns.db.lifetime.procs, ns.db.lifetime.repeats = 0, 0
            self:SetText("Clear")
            ns.RefreshSettings()
            return
        end
        armed = 1
        self:SetText("Sure?")
        C_Timer.After(3, function() if armed == 1 and clear:GetText() == "Sure?" then armed = 0; clear:SetText("Clear") end end)
    end)
    clear:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Clear the records", 1, 1, 1)
        GameTooltip:AddLine("Forgets your best streak and your lifetime proc rate so you can start again. Click twice to confirm. This cannot be undone.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    clear:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    panel.recordClear = clear

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Audible alerts for Litany of Light.")

    local y = -64
    local function nextY(h) local cur = y; y = y - (h or 28); return cur end

    -- Mouse-over help for a control.
    local function tip(frame, title, body)
        if not (frame and body) then return end
        local function enter(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:AddLine(body, nil, nil, nil, true)
            GameTooltip:Show()
        end
        local function leave() if GameTooltip then GameTooltip:Hide() end end
        if frame.HookScript then frame:HookScript("OnEnter", enter); frame:HookScript("OnLeave", leave)
        else frame:SetScript("OnEnter", enter); frame:SetScript("OnLeave", leave) end
    end

    -- A checkbox with its label; the label is part of the click target and the tooltip area.
    -- rowY puts it on a row that is already taken (to sit beside another checkbox).
    local function check(label, key, after, x, help, rowY)
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", panel, "TOPLEFT", x or 14, rowY or nextY(26))
        local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        text:SetText(label)
        cb.label = text
        if cb.SetHitRectInsets then cb:SetHitRectInsets(0, -((text:GetStringWidth() or 0) + 6), 0, 0) end
        cb:SetScript("OnClick", function(self)
            ns.db[key] = self:GetChecked() and true or false
            if after then after() end
        end)
        tip(cb, label, help)
        refreshers[#refreshers + 1] = function() cb:SetChecked(ns.db[key] and true or false) end
        return cb
    end

    local function button(label, width, x, rowY, onClick, helpTitle, help)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(width, 22)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, rowY)
        b:SetText(label)
        b:SetScript("OnClick", onClick)
        tip(b, helpTitle, help)
        return b
    end

    -- Section heading with a thin rule under it, and extra space above every section but the first.
    local firstHeader = true
    local function header(text)
        if not firstHeader then nextY(8) end
        firstHeader = false
        local top = nextY(30)
        local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, top)
        fs:SetText(text)
        local line = panel:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(0.5, 0.5, 0.5, 0.5)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, top - 22)
        line:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, top - 22)
    end

    -- A smaller label that groups a few controls under a section heading.
    -- Flush left, level with the section heading; the controls beneath it are indented.
    local subCount = 0
    local function subheading(text)
        subCount = subCount + 1
        if subCount > 1 then nextY(4) end     -- breathing room between groups
        local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, nextY(20))
        fs:SetText(text)
    end

    header("General")
    check("Enable Litany Coach", "enabled", function() ns.ApplyState() end, nil,
        "Turns the whole addon on or off. The panel, the sounds and the minimap button all follow this.")
    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    status:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, nextY(20))
    refreshers[#refreshers + 1] = function() status:SetText("Litany of Light: " .. ns.Talents.Describe() .. ". Coaching only runs while it is learned, and is checked again on every spec or talent change.") end

    header("When to coach")
    -- The two rows below share one set of columns: a label at the left, the boxes from x = 90.
    local combatRow = nextY(26)
    local coachLead = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    coachLead:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, combatRow - 6)
    coachLead:SetText("Coach")
    check("In combat", "coachInCombat", nil, 90,
        "Play the warning and the chime while you are in combat.", combatRow)
    check("Out of combat", "coachOutOfCombat", nil, 215,
        "Also play them out of combat. Your heals are tracked either way, so this only changes whether you hear anything. Off by default.", combatRow)

    -- One row of four checkboxes: where the warning may play.
    do
        local rowY = nextY(26)
        local lead = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        lead:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, rowY - 6)
        lead:SetText("Coach in")
        local places = {
            { "world", "Open world", 90, "Anywhere outside a dungeon, raid or battleground." },
            { "dungeon", "Dungeons", 215, "Five-player dungeons." },
            { "raid", "Raids", 325, "Raid instances, such as Onyxia's Lair." },
            { "battleground", "Battlegrounds", 410, "Battlegrounds. Being in a raid group there does not count as a raid." },
        }
        for _, p in ipairs(places) do
            local field = p[1]
            local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
            cb:SetPoint("TOPLEFT", panel, "TOPLEFT", p[3], rowY)
            local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            text:SetText(p[2])
            cb.label = text
            if cb.SetHitRectInsets then cb:SetHitRectInsets(0, -((text:GetStringWidth() or 0) + 6), 0, 0) end
            cb:SetScript("OnClick", function(self) ns.db.coachIn[field] = self:GetChecked() and true or false end)
            tip(cb, "Coach in " .. p[2]:lower(), p[4] .. " Untick to stay silent there. Your heals are still tracked.")
            refreshers[#refreshers + 1] = function() cb:SetChecked(ns.db.coachIn[field] and true or false) end
            panel["coachIn_" .. field] = cb
        end
    end

    -- Greys a control (and its label) out when the option it depends on is off.
    local function greyUnless(on, ctl, label)
        on = on and true or false
        if ctl.SetEnabled then ctl:SetEnabled(on) end
        if label then label:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5) end
    end

    -- A labelled choice from a list: label on the left, control in a column beside it. A drop-down
    -- where the game provides one, otherwise a button that cycles the choices.
    local LABEL_X, CONTROL_X, TEST_X = 16, 130, 350
    local function choice(o)
        local row = nextY(28)
        local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("TOPLEFT", panel, "TOPLEFT", LABEL_X, row - 5)
        text:SetText(o.label)
        local ctl, isDropdown
        local okDd, dd = pcall(CreateFrame, "DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
        if okDd and dd and dd.SetupMenu then
            ctl, isDropdown = dd, true
            dd:SetSize(200, 26)
            dd:SetPoint("TOPLEFT", panel, "TOPLEFT", CONTROL_X, row)
            dd:SetupMenu(function(_, root)
                for _, c in ipairs(o.list) do
                    root:CreateRadio(c.label,
                        function() return ns.db[o.key] == c.key end,
                        function() ns.db[o.key] = c.key; if o.onPick then o.onPick(c) end end)
                end
            end)
            panel[o.name .. "Dropdown"] = dd
        else
            ctl = button("", 200, CONTROL_X, row, function()
                local c = cycleNext(o.list, ns.db[o.key])
                ns.db[o.key] = c.key
                if o.onPick then o.onPick(c) end
                ns.RefreshSettings()
            end)
        end
        tip(ctl, o.label, o.help)
        if o.note then
            local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            fs:SetPoint("LEFT", ctl, "RIGHT", 10, 0)
            fs:SetText(o.note)
        end
        refreshers[#refreshers + 1] = function()
            if isDropdown then ctl:GenerateMenu() else ctl:SetText(labelFor(o.list, ns.db[o.key])) end
            if o.requires then greyUnless(ns.db[o.requires], ctl, text) end
        end
        return row
    end

    header("Sound")

    subheading("Repeat warning")
    check("Play a warning when I repeat my last heal", "sound", function() ns.RefreshSettings() end, nil,
        "Plays your warning sound when you cast the same heal twice in a row, so you can switch to a different heal and keep Litany of Light's mana coming.")
    -- Changing the sound plays it, so you hear what you picked.
    local soundRow = choice({ name = "sound", list = ns.SOUNDS, key = "soundKey", label = "Sound", requires = "sound",
        help = "The sound used for the repeat warning. Picking one plays it.",
        onPick = function() ns.Alerts.Warn(true) end })
    button("Test", 70, TEST_X, soundRow, function() ns.Alerts.Warn(true) end,
        "Test the warning", "Plays the warning sound now, on the channel chosen below. Works even while the warning is off.")
    choice({ name = "when", list = WHEN, key = "warnWhen", label = "Timing", requires = "sound",
        help = "As the cast begins: you hear it before the heal lands, so you can still cancel it. When the cast lands: you hear it after the repeat has gone through." })

    subheading("Litany chime")
    local chime = check("Soft chime when Litany of Light triggers", "procSound", nil, nil,
        "Plays a soft chime when a heal triggers Litany of Light, meaning it differs from your last heal.")
    -- Test button in the same column as the warning's Test button; plays even while the chime is off.
    local chimeRow = y + 26
    panel.chimeTest = button("Test", 70, TEST_X, chimeRow - 3, function() ns.Alerts.Proc(true) end,
        "Test the chime", "Plays the chime now, even while the chime option is off.")

    subheading("Output")
    choice({ name = "channel", list = CHANNELS, key = "channel", label = "Channel", note = "used by the warning and the chime",
        help = "Which volume slider the warning and the chime use. Master follows your overall volume; Effects, Music, Ambience and Dialog follow those sliders, so muting one mutes the sounds." })

    header("Display")
    check("Show the panel", "showDisplay", function() ns.ApplyState() end, nil,
        "Shows the small panel with your last heal, procs, repeats and streak.")
    check("Lock the panel position", "locked", function() ns.Display.ApplyLock() end, nil,
        "Stops the panel being moved or resized. Unlock it to drag the panel, or to drag its bottom-right corner to resize it.")
    local mm = check("Show the minimap button", nil, nil, nil,
        "Shows or hides the minimap button. Left-click it to open these settings; right-click to turn the addon on or off.")
    mm:SetScript("OnClick", function(self)
        ns.db.minimap.hide = not self:GetChecked()
        ns.MinimapButton.Update()
    end)
    refreshers[#refreshers + 1] = function() mm:SetChecked(not ns.db.minimap.hide) end

    panel:SetScript("OnShow", function() ns.RefreshSettings() end)
    panel.OnRefresh = function() ns.RefreshSettings() end
end

function ns.RefreshSettings()
    for _, fn in ipairs(refreshers) do fn() end
end

function ns.BuildSettings()
    if panel then return end
    build()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        ns.category = category
    end
end

function ns.OpenSettings()
    if Settings and Settings.OpenToCategory and category then
        local id = category.GetID and category:GetID() or category
        Settings.OpenToCategory(id)
    else
        print("|cff66ccffLitanyCoach:|r the AddOns settings window is not available here. Use /lcoach help for commands.")
    end
end

ns.Loader.Mark("SettingsPanel")
