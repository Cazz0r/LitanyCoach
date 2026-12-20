-- Config.lua: saved settings: schema, defaults, migrations. The engine is SavedVars.lua.
--
-- CHANGING THE SAVED FORMAT (checklist):
--   * New setting?      add it to the schema with a default. Nothing else needed; old data is filled in.
--   * Removed setting?  delete it from the schema. It is dropped from old data automatically.
--   * Renamed, moved or reshaped a setting?  bump `current` and add steps[newVersion].
--     The function receives the saved table at the previous layout and edits it in place.
--   * Tighten or loosen a limit?  edit min/max/values in the schema.
--   Then add a fixture of the old layout to the harness.
local ADDON, ns = ...

local function isPoint(v)
    return #v == 5 and type(v[1]) == "string" and type(v[2]) == "string" and type(v[3]) == "string"
        and type(v[4]) == "number" and type(v[5]) == "number"
end

local function bool(def) return { type = "boolean", default = def } end

ns.DB_SPEC = {
    current = 1,
    versionKey = "dbVersion",     -- the keys 0.2.x already saved; kept so no data needs renaming
    backupKey = "backup",
    -- Layout 1 is everything saved by 0.1.0 to 0.2.2; unversioned data counts as layout 1.
    steps = {
        [1] = function() end,
    },
    schema = { type = "table", dropUnknown = true, fields = {
        enabled          = bool(true),
        coachInCombat    = bool(true),
        coachOutOfCombat = bool(false),   -- off by default
        coachIn          = { type = "table", dropUnknown = true, fields = {   -- where the warning may play
            world        = bool(true),    -- open world (not in an instance)
            dungeon      = bool(true),
            raid         = bool(true),
            battleground = bool(true),
        } },
        minimap          = { type = "table", dropUnknown = true, fields = {
            hide  = bool(false),
            angle = { type = "number", default = 215, min = 0, max = 360 },
        } },
        sound            = bool(true),    -- warn when you repeat your last heal
        soundKey         = { type = "string", default = "beep" },   -- see ns.SOUNDS in Alerts.lua
        channel          = { type = "string", default = "Master", values = { "Master", "SFX", "Music", "Ambience", "Dialog" } },
        minInterval      = { type = "number", default = 0.4, min = 0, max = 10 },
        procSound        = bool(false),
        warnWhen         = { type = "string", default = "sent", values = { "sent", "success" } },
        showDisplay      = bool(true),
        locked           = bool(false),
        point            = { type = "table", default = { "CENTER", "UIParent", "CENTER", 0, -200 }, check = isPoint },
        scale            = { type = "number", default = 1, min = 0.5, max = 3 },
        lifetime         = { type = "table", dropUnknown = true, fields = {   -- every judged heal, for the lifetime proc rate
            procs   = { type = "number", default = 0, min = 0, int = true },
            repeats = { type = "number", default = 0, min = 0, int = true },
        } },
        best             = { type = "table", dropUnknown = true, fields = {   -- your record: most different heals in a row
            streak = { type = "number", default = 0, min = 0, int = true },
            at     = { type = "number", default = 0, min = 0 },                -- when it was set (seconds since 1970)
        } },
    } },
}

local function say(msg) print("|cff66ccffLitanyCoach:|r " .. msg) end

-- Loads and repairs the saved variable. Data we cannot safely upgrade (made by a newer addon,
-- or an upgrade that failed) is never rewritten: we work on a repaired copy and the saved
-- variable stays as found.
function ns.InitDB()
    if type(LitanyCoachDB) ~= "table" then LitanyCoachDB = nil end
    LitanyCoachDB = LitanyCoachDB or {}
    local db, report = ns.SavedVars.Load(LitanyCoachDB, ns.DB_SPEC)
    ns.db, ns.dbReport = db, report
    for _, line in ipairs(ns.SavedVars.Messages(report, "/lcoach")) do say(line) end
    return db
end

-- Settings back to defaults, keeping a backup. Used by /lcoach data reset.
function ns.ResetDB()
    if ns.dbReport and ns.dbReport.readonly then return false, "saved settings are read-only this session" end
    ns.SavedVars.Reset(LitanyCoachDB, ns.DB_SPEC)
    ns.InitDB()
    return true
end

-- Bring back the pre-upgrade (or pre-reset) data and re-check it. Returns true or false, reason.
function ns.RestoreDB()
    local ok, err = ns.SavedVars.Restore(LitanyCoachDB, ns.DB_SPEC)
    if not ok then return false, err end
    ns.InitDB()
    return true
end

ns.Loader.Mark("Config")
