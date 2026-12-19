-- Alerts.lua: audible alerts. Plays a warning when you repeat your last heal, and an optional
-- chime when Litany of Light triggers.
local ADDON, ns = ...

local SOUND_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Sounds\\"

-- Bundled sounds first; client sound kits are fallbacks if a file is missing.
ns.SOUNDS = {
    { key = "beep",   label = "Double beep (default)", file = SOUND_DIR .. "beep.ogg" },
    { key = "rumble", label = "Low rumble",           file = SOUND_DIR .. "rumble.ogg" },
    { key = "buzz",   label = "Short buzz",            file = SOUND_DIR .. "buzz.ogg" },
    { key = "raid",   label = "Raid warning (client)", kit = "RAID_WARNING" },
    { key = "ping",   label = "Map ping (client)",     kit = "MAP_PING" },
}
ns.CHIME = { key = "chime", file = SOUND_DIR .. "chime.ogg" }

local Alerts = {}
ns.Alerts = Alerts
local lastPlayed = -1e9

local function find(key)
    for _, s in ipairs(ns.SOUNDS) do if s.key == key then return s end end
    return ns.SOUNDS[1]
end

local function play(s, channel)
    if s.file and PlaySoundFile then
        local ok = PlaySoundFile(s.file, channel)
        if ok ~= false then return true end
    end
    if s.kit and SOUNDKIT and SOUNDKIT[s.kit] and PlaySound then
        PlaySound(SOUNDKIT[s.kit], channel)
        return true
    end
    return false
end

-- force = true ignores the throttle (used by /lcoach test).
function Alerts.Warn(force)
    local db = ns.db
    if not db or (not db.sound and not force) then return false end
    local now = GetTime()
    if issecretvalue and issecretvalue(now) then now = lastPlayed + (db.minInterval or 0) end   -- hidden clock: do not throttle
    if not force and (now - lastPlayed) < (db.minInterval or 0) then return false end
    lastPlayed = now
    return play(find(db.soundKey), db.channel or "Master")
end

function Alerts.Proc(force)
    local db = ns.db
    if not db or (not db.procSound and not force) then return false end
    return play(ns.CHIME, db.channel or "Master")
end

function Alerts.ResetThrottle() lastPlayed = -1e9 end

ns.Loader.Mark("Alerts")
