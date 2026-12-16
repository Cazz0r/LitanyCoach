-- SavedVars.lua: keeps saved data healthy across addon versions. Pure Lua, no WoW API.
-- This file is IDENTICAL in every addon that uses it (a harness test enforces that). Change it
-- in one place, then copy it to the others.
--
--   Load(saved, spec)    the one call an addon makes at login: upgrade, repair, never lose data.
--                        Returns db, report. If report.readonly is set (newer data, or an upgrade
--                        that failed) db is a repaired COPY: use it, but do not assign it to the
--                        saved variable, so the original is left exactly as found.
--   Run(db, spec)        the engine under Load: upgrade step by step, repair, keep a backup
--   Sanitize(v, schema)  coerce/clamp/default values against a small schema
--   Restore(db, spec)    put back the backup taken before the last upgrade or repair
--   Reset(db, spec)      back to defaults, keeping a backup
--   Describe(db, spec)   one line of status;  Messages(report, cmd) lines to tell the player
--
-- spec = {
--   current    = 2,                         layout version of this release
--   steps      = { [n] = fn(db) },          upgrades layout n-1 to n, in place
--   schema     = struct schema for the whole saved table (see below)
--   versionKey = "dbVersion",               where the layout number is stored (default shown)
--   backupKey  = "_backup",                 where the pre-change copy is stored (default shown)
--   detect     = fn(db) -> version | nil,   optional: place data that predates version numbers
--   after      = fn(db, report),            optional: cross-checks a schema cannot express
-- }
-- versionKey and backupKey are managed here: they need no schema entry and are never pruned.
--
-- Changing the format later:
--   1. Bump spec.current.
--   2. Add spec.steps[newVersion] = function(db) ... end. It upgrades data from the previous
--      version in place (rename keys, move tables, delete retired keys). Steps run in order, so
--      a player skipping several releases still ends up current. Never edit an old step.
--   3. Update the schema. New keys with defaults, tighter limits, or removed keys need no step:
--      Sanitize fills, clamps and (with dropUnknown) prunes.
--   4. Add a harness fixture of the old format and assert the result.
--
-- Safety rules built in:
--   * Nothing is changed when data is already current and valid (no backup, no noise).
--   * Before any change a copy of the old data is stored under backupKey (one level; not nested).
--   * A step that errors is rolled back: the data is left exactly as it was found.
--   * Data from a NEWER layout, or a failed upgrade, is never rewritten (see Load).

local ADDON, ns = ...

local SV = {}
ns.SavedVars = SV

local MAX_MESSAGES = 25
local DEFAULT_VERSION_KEY = "dbVersion"
local DEFAULT_BACKUP_KEY = "_backup"

local function vkey(spec) return (spec and spec.versionKey) or DEFAULT_VERSION_KEY end
local function bkey(spec) return (spec and spec.backupKey) or DEFAULT_BACKUP_KEY end

---------------------------------------------------------------------------
-- Small utilities
---------------------------------------------------------------------------
local function copy(v, skipKey, seen)
    if type(v) ~= "table" then return v end
    if seen[v] then return seen[v] end
    local c = {}
    seen[v] = c
    for k, x in pairs(v) do
        if k ~= skipKey then c[copy(k, nil, seen)] = copy(x, nil, seen) end
    end
    return c
end

-- A deep copy that survives self-referencing tables. skipKey (optional) is left out at the top level.
function SV.DeepCopy(v, skipKey)
    return copy(v, skipKey, {})
end

-- Replace everything in dst with the contents of src, keeping dst's identity (WoW holds a
-- reference to the saved-variable table, so it must stay the same table).
local function replaceContents(dst, src)
    for k in pairs(dst) do dst[k] = nil end
    for k, v in pairs(src) do dst[k] = v end
end

local function isFinite(n) return n == n and n ~= math.huge and n ~= -math.huge end

---------------------------------------------------------------------------
-- Schema
--   { type = "number", default = 5, min = 0, max = 100, int = true }
--   { type = "boolean", default = true }
--   { type = "string", default = "x", max = 32, values = { "a", "b" } }   -- values: allowed choices
--   { type = "table", fields = { name = schema, ... }, dropUnknown = bool }   -- a struct
--   { type = "table", default = { ... } }      -- a table with no named fields (for example a fixed array)
--   { type = "map", keyType = "string"|"number", keyCheck = fn(key), value = schema }
--   { type = "any" }
-- Any entry may carry  check = function(v) -> bool  for a rule the fields cannot say.
---------------------------------------------------------------------------
function SV.Default(schema)
    local t = schema.type
    if t == "table" then
        if not schema.fields then return SV.DeepCopy(schema.default) or {} end
        local out = {}
        for name, field in pairs(schema.fields) do
            local d = SV.Default(field)
            if d ~= nil then out[name] = d end
        end
        return out
    elseif t == "map" then
        return {}
    elseif t == "any" then
        return SV.DeepCopy(schema.default)
    end
    return schema.default
end

local function note(report, msg)
    if report and #report < MAX_MESSAGES then report[#report + 1] = msg end
    if report then report.count = (report.count or 0) + 1 end
end

local function failsCheck(schema, v)
    return schema.check and not schema.check(v)
end

-- Returns the cleaned value. Tables given in are repaired in place so identity is kept.
-- Appends a message to `report` for every change.
function SV.Sanitize(value, schema, report, path)
    path = path or "root"
    local t = schema.type

    if t == "any" then
        if value == nil then return SV.Default(schema) end
        return value
    end

    if t == "number" then
        local n = value
        if type(n) == "string" then n = tonumber(n) end
        if type(n) ~= "number" or not isFinite(n) then
            if value ~= nil then note(report, path .. ": was not a valid number, so the default was used") end
            return schema.default
        end
        local out = n
        if schema.int and out ~= math.floor(out) then out = math.floor(out + 0.5) end
        if schema.min and out < schema.min then out = schema.min end
        if schema.max and out > schema.max then out = schema.max end
        if failsCheck(schema, out) then
            note(report, path .. ": was not valid, so the default was used")
            return schema.default
        end
        if out ~= value then note(report, string.format("%s: %s -> %s", path, tostring(value), tostring(out))) end
        return out
    end

    if t == "boolean" then
        if type(value) == "boolean" then return value end
        if value ~= nil then note(report, path .. ": was not on or off, so the default was used") end
        return schema.default
    end

    if t == "string" then
        if type(value) ~= "string" then
            if value ~= nil then note(report, path .. ": was not valid text, so the default was used") end
            return schema.default
        end
        if schema.max and #value > schema.max then
            note(report, path .. ": text was too long and was shortened")
            value = value:sub(1, schema.max)
        end
        if schema.values then
            local ok = false
            for _, allowed in ipairs(schema.values) do if value == allowed then ok = true end end
            if not ok then
                note(report, path .. ": was not an allowed choice, so the default was used")
                return schema.default
            end
        end
        if failsCheck(schema, value) then
            note(report, path .. ": was not valid, so the default was used")
            return schema.default
        end
        return value
    end

    if t == "table" then
        if type(value) ~= "table" then
            if value ~= nil then note(report, path .. ": was damaged, so the default was used") end
            return SV.Default(schema)
        end
        if failsCheck(schema, value) then
            note(report, path .. ": was not valid, so the default was used")
            return SV.Default(schema)
        end
        local fields = schema.fields or {}
        for name, field in pairs(fields) do
            -- A missing key is filled in silently: a new setting is routine, not a repair.
            value[name] = SV.Sanitize(value[name], field, report, path .. "." .. name)
        end
        if schema.dropUnknown then
            for k in pairs(value) do
                if fields[k] == nil then
                    value[k] = nil
                    note(report, path .. "." .. tostring(k) .. ": no longer used, removed")
                end
            end
        end
        return value
    end

    if t == "map" then
        if type(value) ~= "table" then
            if value ~= nil then note(report, path .. ": was damaged, so it was emptied") end
            return {}
        end
        for k, v in pairs(value) do
            local keyOk = type(k) == (schema.keyType or "string")
            if keyOk and schema.keyCheck then keyOk = schema.keyCheck(k) and true or false end
            if not keyOk then
                value[k] = nil
                note(report, path .. "[" .. tostring(k) .. "]: not valid, removed")
            else
                local cleaned = SV.Sanitize(v, schema.value, report, path .. "[" .. tostring(k) .. "]")
                if cleaned == nil then
                    value[k] = nil
                    note(report, path .. "[" .. tostring(k) .. "]: not valid, removed")
                else
                    value[k] = cleaned
                end
            end
        end
        return value
    end

    error("unknown schema type: " .. tostring(t))
end

-- Sanitize the whole saved table, with the version and backup entries set aside so the schema
-- never has to mention them and a root-level dropUnknown cannot remove them.
local function sanitizeRoot(db, spec, fixes)
    local vk, bk = vkey(spec), bkey(spec)
    local v, b = db[vk], db[bk]
    db[vk], db[bk] = nil, nil
    local ok, err = pcall(function()
        SV.Sanitize(db, spec.schema, fixes, "db")
        if spec.after then spec.after(db, fixes) end
    end)
    db[vk], db[bk] = v, b
    return ok, err
end

---------------------------------------------------------------------------
-- Run
-- Returns db, report. report = { status, from, to, count, messages... } where status is one of:
--   "ok" (nothing to do) | "migrated" | "repaired" | "newer" | "failed" | "reset"
---------------------------------------------------------------------------
local function versionOf(db, spec)
    local v = tonumber(db[vkey(spec)])
    if v == nil and spec.detect then v = spec.detect(db) end
    if v == nil then v = (next(db) == nil) and 0 or 1 end
    return math.floor(v)
end

function SV.Run(db, spec)
    local report = { status = "ok", count = 0 }
    local vk, bk = vkey(spec), bkey(spec)

    if type(db) ~= "table" then
        db = {}
        report.status = "reset"
        note(report, "saved settings were damaged; started fresh")
    end

    local from = versionOf(db, spec)
    report.from, report.to = from, spec.current

    if from > spec.current then
        report.status = "newer"
        note(report, string.format("saved settings are from a newer version (settings version %d, this addon knows %d); left alone", from, spec.current))
        return db, report
    end

    local wasEmpty = next(db) == nil
    local snapshot = SV.DeepCopy(db, bk)

    -- Step through each format change in order.
    for v = from + 1, spec.current do
        local step = spec.steps and spec.steps[v]
        if step then
            local ok, err = pcall(step, db)
            if not ok then
                local keepBackup = db[bk]
                replaceContents(db, snapshot)
                db[bk] = keepBackup
                report.status = "failed"
                note(report, string.format("updating to settings version %d failed (%s); settings left unchanged", v, tostring(err)))
                return db, report
            end
        end
        db[vk] = v
        if not wasEmpty then report.status = "migrated" end
    end
    db[vk] = spec.current

    -- Repair values: missing keys, wrong types, out-of-range numbers.
    local fixes = {}
    local ok, err = sanitizeRoot(db, spec, fixes)
    if not ok then
        local keepBackup = db[bk]
        replaceContents(db, snapshot)
        db[bk] = keepBackup
        report.status = "failed"
        note(report, "fixing the settings failed (" .. tostring(err) .. "); settings left unchanged")
        return db, report
    end

    local repaired = (fixes.count or 0) > 0 and not wasEmpty
    if repaired and report.status == "ok" then report.status = "repaired" end
    for _, m in ipairs(fixes) do note(report, m) end

    -- Keep the pre-change copy, once, so a bad upgrade can be undone.
    if not wasEmpty and (report.status == "migrated" or report.status == "repaired") then
        db[bk] = { version = from, data = snapshot }
    end
    return db, report
end

---------------------------------------------------------------------------
-- Load: what an addon calls. Never rewrites data it cannot safely upgrade.
--   report.readonly = true  when db is a repaired copy that must NOT replace the saved variable
--   report.status           as for Run
---------------------------------------------------------------------------
function SV.Load(saved, spec)
    local db, report = SV.Run(saved, spec)
    if report.status == "newer" or report.status == "failed" then
        -- Work on a repaired copy. The saved table stays as found, so the newer addon (or a
        -- fixed version of this one) still has every setting.
        local vk, bk = vkey(spec), bkey(spec)
        local work = SV.DeepCopy(db, bk)
        work[vk] = spec.current
        local fixes = {}
        sanitizeRoot(work, spec, fixes)
        report.readonly = true
        return work, report
    end
    return db, report
end

-- Lines to tell the player after Load. Empty when all is well, and also when the addon dealt
-- with something correctly on its own (an upgrade, a repaired value): those are not worth
-- interrupting the player for, and stay visible under /<cmd> data. Only things the player
-- should know about are reported: lost or damaged settings, and settings that cannot be saved.
function SV.Messages(report, cmd)
    local out = {}
    local s = report.status
    if s == "newer" then
        out[1] = "your saved settings came from a newer version of this addon, so they have been left alone. Changes you make this session will not be saved."
    elseif s == "failed" then
        out[1] = "your saved settings could not be updated for this version, so they have been left alone. Changes you make this session will not be saved. Type " .. (cmd or "") .. " data for details."
    elseif s == "reset" then
        out[1] = "your saved settings were missing or damaged, so they were reset to the defaults."
    end
    return out
end

-- Plain-language description of what happened at load, for /<cmd> data and check.
function SV.StatusText(report)
    local s = report and report.status or "ok"
    if s == "migrated" then return "your settings were updated from an older version" end
    if s == "repaired" then return "some invalid values were fixed" end
    if s == "newer" then return "the settings came from a newer version and were left alone" end
    if s == "failed" then return "updating the settings failed, so they were left alone" end
    if s == "reset" then return "the settings were damaged and were reset to the defaults" end
    return "nothing needed changing"
end

-- Put the stored backup back (the backup is consumed). Returns true, formatVersion; or false,
-- reason. Call Load again afterwards so the restored data is upgraded to the current format.
function SV.Restore(db, spec)
    local bk = bkey(spec)
    local b = type(db) == "table" and db[bk]
    if type(b) ~= "table" or type(b.data) ~= "table" then return false, "there is no backup" end
    replaceContents(db, SV.DeepCopy(b.data))
    return true, b.version
end

-- Back to defaults, keeping what was there as the backup (so /<cmd> data restore undoes it).
function SV.Reset(db, spec)
    local vk, bk = vkey(spec), bkey(spec)
    local snapshot = SV.DeepCopy(db, bk)
    local from = tonumber(db[vk]) or spec.current
    replaceContents(db, {})
    sanitizeRoot(db, spec, {})
    db[vk] = spec.current
    db[bk] = { version = from, data = snapshot }
end

function SV.HasBackup(db, spec)
    local b = type(db) == "table" and db[bkey(spec)]
    return type(b) == "table" and type(b.data) == "table"
end

function SV.DropBackup(db, spec)
    if type(db) == "table" then db[bkey(spec)] = nil end
end

function SV.Describe(db, spec)
    local b = db[bkey(spec)]
    local text = string.format("settings version %s (latest is %d)", tostring(db[vkey(spec)]), spec.current)
    if type(b) == "table" and type(b.data) == "table" then
        return text .. string.format("; a backup of your older version %s settings is kept", tostring(b.version))
    end
    return text .. "; no backup is kept"
end

ns.Loader.Mark("SavedVars")
return SV
