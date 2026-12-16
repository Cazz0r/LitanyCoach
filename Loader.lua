-- Loader.lua: load-health check, so a /reload is enough to update this addon, and the cases
-- where it is not are caught loudly instead of causing half-updated behaviour.
--
-- What /reload re-reads: the contents of Lua files that were already listed in the TOC when
-- the game started. What it does NOT pick up: edits to the TOC itself (file list, ## Version,
-- ## SavedVariables), files added or renamed since the game started, and new asset files.
-- Those need a full restart of the game.
--
-- So every file marks itself loaded as its last line, and Check() compares:
--   * the version in the code against the version the game read from the TOC
--   * the files we expect against the files that actually ran
-- A mismatch means the game is running a stale TOC, and we say so once.
local ADDON, ns = ...

local Loader = {}
ns.Loader = Loader

-- Keep in step with `## Version` in the TOC (a harness test enforces this).
Loader.CODE_VERSION = "0.2.5"

-- Every Lua file in the TOC, by the name it passes to Mark (a harness test enforces this).
Loader.MANIFEST = { "Loader", "SavedVars", "Config", "Core", "Talents", "Alerts", "Display", "MinimapButton",
    "SettingsPanel", "Main" }

local loaded = {}
function Loader.Mark(name) loaded[name] = true end

local function tocVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or nil
end

-- Returns a list of problems (empty when healthy).
function Loader.Check()
    local problems = {}
    local toc = tocVersion()
    if toc and toc ~= Loader.CODE_VERSION then
        problems[#problems + 1] = string.format(
            "the addon was updated while the game was open (the game still thinks it is version %s, but the new version is %s)", toc, Loader.CODE_VERSION)
    end
    local missing = {}
    for _, name in ipairs(Loader.MANIFEST) do
        if not loaded[name] then missing[#missing + 1] = name end
    end
    if #missing > 0 then
        problems[#problems + 1] = "some parts of the addon have not loaded (" .. table.concat(missing, ", ") ..
            "). They were added since the game started, or hit an error"
    end
    return problems
end

local reported = false
function Loader.Report()
    if reported then return end
    local problems = Loader.Check()
    if #problems == 0 then return end
    reported = true
    print("|cffff5555" .. ADDON .. ":|r this update needs the game closed and reopened before it works properly. Typing /reload is not enough. " ..
        "Until then some features may be missing or out of date. (" .. table.concat(problems, "; ") .. ")")
end

function Loader.Describe()
    local toc = tocVersion()
    local problems = Loader.Check()
    local lines = { string.format("addon version %s", Loader.CODE_VERSION) }
    lines[#lines + 1] = (#problems == 0) and "everything loaded correctly. Typing /reload is enough to apply future updates to existing parts."
        or ("the game needs to be closed and reopened to finish updating: " .. table.concat(problems, "; "))
    return lines
end

Loader.Mark("Loader")
