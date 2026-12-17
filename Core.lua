-- Core.lua: pure Litany of Light logic. No WoW API calls in this file.
--
-- Litany of Light restores mana when you cast a heal that is a DIFFERENT spell
-- from your previous heal. Different ranks of the same spell count as the same
-- spell, so spells are compared by name.
--
-- Two moments matter:
--   * a cast is SENT   -> we can warn before it lands ("this repeats your last heal")
--   * a cast SUCCEEDS  -> we commit it as the new "last heal" and update counters

local ADDON, ns = ...

local Core = {}
ns.Core = Core
Core.__index = Core

-- Healing spells that take part in Litany. Each is listed by one spell ID (any rank will do: every rank
-- has the same name). Main.lua turns the IDs into the spell names in the player's own language.
Core.HEAL_SPELL_IDS = {
    2053,       -- Lesser Heal
    6064,       -- Heal
    10965,      -- Greater Heal
    10917,      -- Flash Heal
    10929,      -- Renew
    10961,      -- Prayer of Healing
    1240827,    -- Prayer of Mending
    1240723,    -- Penance
    27801,      -- Holy Nova
    19240,      -- Desperate Prayer (racial)
    1277370,    -- Divine Grace (racial)
}

-- English names, used until the IDs above can be looked up (and if a lookup ever fails).
Core.DEFAULT_HEALS = {
    "Lesser Heal", "Heal", "Greater Heal", "Flash Heal", "Renew",
    "Prayer of Healing", "Prayer of Mending", "Penance", "Holy Nova",
    "Desperate Prayer", "Divine Grace",
}

-- Channelled heals fire one cast event, then more events for each tick. Only the
-- first counts. Value = seconds in which later events are treated as ticks when
-- no SENT event is available to tell us.
Core.CHANNELS = { ["Penance"] = 3 }

-- Spells that can also be cast on an enemy. An enemy cast is not a heal.
Core.DUAL_TARGET = { ["Penance"] = true }

local INFLIGHT_TTL = 10 -- seconds before an unfinished cast is forgotten

function Core:AddHeal(name) self.heals[name] = true end

function Core.New(opts)
    opts = opts or {}
    local self = setmetatable({}, Core)
    self.heals = {}
    for _, n in ipairs(opts.heals or Core.DEFAULT_HEALS) do self.heals[n] = true end
    self:Reset()
    return self
end

function Core:Reset()
    self.last = nil              -- name of the last committed heal
    self.inflight = {}           -- castGUID -> { name, t, hostile }
    self.armed = {}              -- channel name -> true when SENT seen and not yet counted
    self.channelUntil = {}
    self.haveSent = false
    self.seenGUID = {}
    self.stats = { procs = 0, repeats = 0, streak = 0 }
end

function Core:IsHeal(name)
    return name ~= nil and self.heals[name] == true
end

-- The last COMMITTED heal, or nil if there is none.
function Core:CommittedLast()
    return self.last
end

-- The heal a NEW cast would follow: the newest cast still in flight, else the last committed.
-- Used for warnings only, so queued casts (spell queue window) are judged in order.
function Core:EffectiveLast(now)
    local bestName, bestT
    for guid, c in pairs(self.inflight) do
        if now - c.t > INFLIGHT_TTL then
            self.inflight[guid] = nil
        elseif not c.hostile and (not bestT or c.t >= bestT) then
            bestName, bestT = c.name, c.t
        end
    end
    return bestName or self:CommittedLast()
end

local function verdictFor(prev, name)
    if prev == nil then return "first" end
    if prev == name then return "repeat" end
    return "proc"
end

-- Pure classification against in-flight casts: "ignored" | "first" | "proc" | "repeat"
function Core:Classify(name, now)
    if not self:IsHeal(name) then return "ignored" end
    return verdictFor(self:EffectiveLast(now), name)
end

-- UNIT_SPELLCAST_SENT. hostile = true if the target is an enemy (damage Penance).
-- Returns the verdict if this cast should be coached, else nil.
function Core:OnSent(name, castGUID, now, hostile)
    self.haveSent = true
    if not self:IsHeal(name) then return nil end
    if Core.CHANNELS[name] then self.armed[name] = true end
    if hostile and Core.DUAL_TARGET[name] then
        if castGUID then self.inflight[castGUID] = { name = name, t = now, hostile = true } end
        return nil
    end
    local verdict = self:Classify(name, now)
    if castGUID then self.inflight[castGUID] = { name = name, t = now } end
    return verdict
end

-- UNIT_SPELLCAST_FAILED / INTERRUPTED: forget the cast without committing it.
function Core:OnStopped(castGUID, name)
    if castGUID then self.inflight[castGUID] = nil end
    if name and Core.CHANNELS[name] then self.armed[name] = nil end
end

-- UNIT_SPELLCAST_SUCCEEDED. Returns verdict ("first"|"proc"|"repeat") if counted, else nil.
function Core:OnSucceeded(name, castGUID, now)
    if not self:IsHeal(name) then return nil end

    local flight = castGUID and self.inflight[castGUID]
    if castGUID then self.inflight[castGUID] = nil end
    if castGUID then
        if self.seenGUID[castGUID] then return nil end
        self.seenGUID[castGUID] = now
    end
    if flight and flight.hostile then return nil end

    local ch = Core.CHANNELS[name]
    if ch then
        if self.haveSent then
            if not self.armed[name] then return nil end   -- a tick, not a cast
            self.armed[name] = nil
        else
            if self.channelUntil[name] and now < self.channelUntil[name] then return nil end
            self.channelUntil[name] = now + ch
        end
    end

    -- Counted against the committed last heal, not against casts still in flight.
    local verdict = verdictFor(self:CommittedLast(), name)
    self:Commit(name, verdict)
    return verdict
end

function Core:Commit(name, verdict)
    local s = self.stats
    if verdict == "proc" then
        s.procs = s.procs + 1
        s.streak = s.streak + 1
    elseif verdict == "repeat" then
        s.repeats = s.repeats + 1
        s.streak = 0
    else -- first
        s.streak = 0
    end
    self.last = name
end

-- Share of counted heals (excluding the opener) that triggered Litany, 0..1, or nil.
function Core:ProcRate()
    local s = self.stats
    local n = s.procs + s.repeats
    if n == 0 then return nil end
    return s.procs / n
end

ns.Loader.Mark("Core")
return Core
