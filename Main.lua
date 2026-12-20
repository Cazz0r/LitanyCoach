-- Main.lua: event wiring and slash commands.
local ADDON, ns = ...

local PREFIX = "|cff66ccffLitanyCoach:|r "
local function say(msg) print(PREFIX .. msg) end

local core
local lastVerdict
local isPriest = false
local errorShown = false

-- The game hides some values from addons ("secret values"); comparing one raises an error.
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function spellName(spellID)
    if C_Spell and C_Spell.GetSpellName then
        local n = C_Spell.GetSpellName(spellID)
        if n then return n end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if type(info) == "table" then return info.name end
    end
    if GetSpellInfo then return (GetSpellInfo(spellID)) end
end

-- Tracking happens only for a Priest with the addon on and Litany of Light learned.
local function active()
    return ns.db and ns.db.enabled and isPriest and ns.Talents.Learned()
end

-- Sounds follow the combat settings. The heal chain is tracked either way, so the first heal
-- of a fight is judged against your last heal even if you healed out of combat.
-- Where you are: the game reports the instance type ("none" outdoors, "party" dungeons, "raid",
-- "pvp" battlegrounds). A group state would not do: a battleground puts you in a raid group.
-- Anything unreadable or unknown allows coaching.
local function contentAllowed()
    local ok, _, kind = pcall(IsInInstance)
    if not ok or secret(kind) then return true end
    local where = ns.db.coachIn
    if kind == "none" then return where.world
    elseif kind == "party" then return where.dungeon
    elseif kind == "raid" then return where.raid
    elseif kind == "pvp" then return where.battleground end
    return true
end

local function coachingAllowed()
    if not contentAllowed() then return false end
    local inCombat = UnitAffectingCombat("player")
    if secret(inCombat) then inCombat = true end        -- a hidden answer can only mean a fight
    if inCombat then return ns.db.coachInCombat end
    return ns.db.coachOutOfCombat
end

local function inactiveNote()
    if not ns.db.enabled then return "Turned off" end
    if not isPriest then return "Priests only" end
    if not ns.Talents.Learned() then return "Litany of Light not learned" end
    return nil
end

local function refresh()
    ns.Display.Update(core, core.last, lastVerdict, inactiveNote())
end

-- Re-evaluates everything that depends on settings, class or talents.
function ns.ApplyState()
    if not core then return end
    ns.Display.SetShown(isPriest and ns.db.enabled and ns.db.showDisplay)
    ns.MinimapButton.Update()
    refresh()
end

function ns.ResetAll()
    core:Reset()
    lastVerdict = nil
    ns.Alerts.ResetThrottle()
    refresh()
end

-- Looks up the heal spell IDs and teaches the core their names in this client's language. Spell data
-- can be late at login, so this runs again on the first casts until every ID has resolved.
local healsResolved = false
local function resolveHeals()
    if healsResolved or not core then return end
    local all = true
    for _, id in ipairs(ns.Core.HEAL_SPELL_IDS) do
        local name = spellName(id)
        if name and not secret(name) then core:AddHeal(name) else all = false end
    end
    healsResolved = all
end

local function rawTargetIsHostile(target)
    -- SENT gives the target's name. Treat the cast as hostile only if the current target is an
    -- enemy whose name matches, so a friendly Penance is never ignored by mistake. When the game hides
    -- the name, the attackable target is taken as the target of the cast.
    if UnitExists and UnitCanAttack and UnitExists("target") and UnitCanAttack("player", "target") then
        if target == nil or secret(target) or target == "" then return true end
        local tn = UnitName and UnitName("target")
        if secret(tn) then return true end
        return tn ~= nil and tn == target
    end
    return false
end

-- Anything the game refuses to let us read counts as "not hostile": the cast is judged as a heal.
local function targetIsHostile(target)
    local ok, hostile = pcall(rawTargetIsHostile, target)
    return ok and hostile == true
end

-- True if any of these values is hidden from addons. Handlers run this on every event argument first.
local function anySecret(...)
    for i = 1, select("#", ...) do
        if secret((select(i, ...))) then return true end
    end
    return false
end

local function onSent(unit, target, castGUID, spellID)
    if anySecret(unit, castGUID, spellID) or unit ~= "player" or not active() then return end
    resolveHeals()
    local name, now = spellName(spellID), GetTime()
    if anySecret(name, now) then return end
    local verdict = core:OnSent(name, castGUID, now, targetIsHostile(target))
    if verdict == "repeat" and ns.db.warnWhen == "sent" and coachingAllowed() then
        ns.Alerts.Warn()
    end
end

local function onSucceeded(unit, castGUID, spellID)
    if anySecret(unit, castGUID, spellID) or unit ~= "player" or not active() then return end
    local name, now = spellName(spellID), GetTime()
    if anySecret(name, now) then return end
    local verdict = core:OnSucceeded(name, castGUID, now)
    if not verdict then return end
    lastVerdict = verdict
    local best, life = ns.db.best, ns.db.lifetime
    if verdict == "proc" then life.procs = life.procs + 1 elseif verdict == "repeat" then life.repeats = life.repeats + 1 end
    if core.stats.streak > best.streak then best.streak, best.at = core.stats.streak, time() end
    if ns.RefreshRecords then ns.RefreshRecords() end
    if coachingAllowed() then
        if verdict == "repeat" and ns.db.warnWhen == "success" then
            ns.Alerts.Warn()
        elseif verdict == "proc" then
            ns.Alerts.Proc()
        end
    end
    refresh()
end

local function onStopped(unit, castGUID, spellID)
    if anySecret(unit, castGUID, spellID) or unit ~= "player" then return end
    local name = spellName(spellID)
    if secret(name) then return end
    core:OnStopped(castGUID, name)
end

-- Talent changes: re-read after a short pause (several events fire together on a spec swap).
local rescanPending = false
local function scheduleRescan(delay)
    if rescanPending then return end
    rescanPending = true
    C_Timer.After(delay or 0.6, function()
        rescanPending = false
        if not ns.db then return end
        -- Timers do not get the event handler's error guard, so this one carries its own.
        pcall(function()
            local changed = ns.Talents.Refresh()
            if changed then
                -- A different talent setup starts a fresh chain.
                core:Reset()
                lastVerdict = nil
            end
            ns.ApplyState()
            if ns.RefreshSettings then ns.RefreshSettings() end
        end)
    end)
end

local TALENT_EVENTS = { "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
    "CHARACTER_POINTS_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "SPELLS_CHANGED" }

local handlers = {
    UNIT_SPELLCAST_SENT = onSent,
    UNIT_SPELLCAST_SUCCEEDED = onSucceeded,
    UNIT_SPELLCAST_FAILED = onStopped,
    UNIT_SPELLCAST_INTERRUPTED = onStopped,
}

local function applyClass()
    local _, class = UnitClass("player")
    isPriest = (class == "PRIEST")
end

local frame = CreateFrame("Frame", "LitanyCoachEvents")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")

frame:SetScript("OnEvent", function(self, event, ...)
    local ok, err = pcall(function(...)
        if event == "ADDON_LOADED" then
            local loaded = ...
            if secret(loaded) or loaded ~= ADDON then return end
            ns.Loader.Report()
            ns.InitDB()
            core = ns.Core.New()
            ns.core = core
            resolveHeals()
            ns.Display.Create()
            ns.MinimapButton.Create()
            ns.BuildSettings()
            for e in pairs(handlers) do
                if not pcall(self.RegisterUnitEvent, self, e, "player") then self:RegisterEvent(e) end
            end
            for _, e in ipairs(TALENT_EVENTS) do pcall(self.RegisterEvent, self, e) end
            applyClass()
            ns.Talents.Refresh()
            ns.ApplyState()
        elseif event == "PLAYER_ENTERING_WORLD" then
            if ns.db then
                resolveHeals()
                applyClass()
                ns.Talents.Refresh()
                ns.ApplyState()
                scheduleRescan(2)    -- talent data can be late at login
            end
        elseif handlers[event] then
            handlers[event](...)
        elseif ns.db then
            scheduleRescan()         -- one of the talent events
        end
    end, ...)
    if not ok and not errorShown then
        errorShown = true
        say("something went wrong (shown once): " .. tostring(err))
    end
end)

---------------------------------------------------------------------------
-- Slash commands: /lcoach (alias /litanycoach)
---------------------------------------------------------------------------
local function status()
    say(string.format("v%s | %s | Litany of Light: %s", ns.Loader.CODE_VERSION, ns.db.enabled and "on" or "off", ns.Talents.Describe()))
end

local function help()
    say("commands (everything else is in the settings window):")
    print("  /lcoach config     open the settings window")
    print("  /lcoach on | off   turn the addon on or off")
    print("  /lcoach test       play the warning sound")
    print("  /lcoach reset      clear the counters and the last heal")
    print("  /lcoach about      who made it, the version and your game details")
    print("  /lcoach version    the addon version, and whether the game needs closing and reopening after an update")
    print("  /lcoach data       saved-settings health;  data check | restore | reset")
end

SLASH_LITANYCOACH1 = "/lcoach"
SLASH_LITANYCOACH2 = "/litanycoach"
SlashCmdList["LITANYCOACH"] = function(msg)
    if not core then return end
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower(); arg = arg:lower()

    if cmd == "" or cmd == "status" then
        status()
    elseif cmd == "help" or cmd == "?" then
        help()
    elseif cmd == "config" or cmd == "options" or cmd == "settings" then
        ns.OpenSettings()
    elseif cmd == "on" or cmd == "off" then
        ns.db.enabled = (cmd == "on")
        say("addon " .. cmd)
        ns.ApplyState()
        if ns.RefreshSettings then ns.RefreshSettings() end
    elseif cmd == "test" then
        local played = ns.Alerts.Warn(true)
        say(played and "played the warning." or "could not play the sound. The sound file may be missing; closing and reopening the game can fix that.")
    elseif cmd == "reset" then
        ns.ResetAll()
        say("reset.")
    elseif cmd == "about" then
        ns.ShowAbout()
    elseif cmd == "version" then
        for _, line in ipairs(ns.Loader.Describe()) do say(line) end
    elseif cmd == "data" then
        local SV, r = ns.SavedVars, ns.dbReport or {}
        if arg == "restore" then
            local ok, err = ns.RestoreDB()
            if ok then ns.ApplyState(); if ns.RefreshSettings then ns.RefreshSettings() end; say("backup restored and upgraded again.") else say(err) end
        elseif arg == "reset" then
            local ok, err = ns.ResetDB()
            if ok then
                ns.ApplyState()
                if ns.RefreshSettings then ns.RefreshSettings() end
                say("saved settings reset to defaults. /lcoach data restore undoes this.")
            else say(err) end
        elseif arg == "check" then
            ns.InitDB()
            ns.ApplyState()
            if ns.RefreshSettings then ns.RefreshSettings() end
            say("checked your saved settings: " .. SV.StatusText(ns.dbReport) .. (ns.dbReport.count > 0 and (" (" .. ns.dbReport.count .. " change" .. (ns.dbReport.count == 1 and "" or "s") .. ")") or "") .. ".")
        else
            say("saved " .. SV.Describe(LitanyCoachDB, ns.DB_SPEC) .. ".")
            say("last load: " .. SV.StatusText(r) .. ".")
            if SV.HasBackup(LitanyCoachDB, ns.DB_SPEC) then say("/lcoach data restore puts the backup back.") end
            for i = 1, math.min(#r, 8) do print("  " .. r[i]) end
            print("  /lcoach data check | restore | reset")
        end
    else
        help()
    end
end

ns.Loader.Mark("Main")
