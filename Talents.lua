-- Talents.lua: is Litany of Light learned in the ACTIVE talent setup?
-- Re-checked whenever talents or spec change, so swapping between primary and secondary
-- spec needs no manual toggling.
local ADDON, ns = ...

local Talents = {}
ns.Talents = Talents

Talents.NAME = "Litany of Light"
Talents.rank = nil      -- nil = could not tell, 0 = not learned, >0 = learned
Talents.maxRank = nil

local function spellName(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local n = C_Spell.GetSpellName(id)
        if n then return n end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if type(info) == "table" and info.name then return info.name end
    end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

-- Talent-tree API. Returns rank, maxRank; or nil when the API is absent or has no data yet.
local function scanTrees()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil end
    local configID = C_ClassTalents.GetActiveConfigID()
    if not configID then return nil end
    local cfg = C_Traits.GetConfigInfo(configID)
    if not cfg or not cfg.treeIDs then return nil end

    local nodesSeen, bestRank, bestMax = 0, 0, nil
    for _, treeID in ipairs(cfg.treeIDs) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            if node and node.entryIDs then
                nodesSeen = nodesSeen + 1
                for _, entryID in ipairs(node.entryIDs) do
                    local entry = C_Traits.GetEntryInfo(configID, entryID)
                    local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                    if def then
                        local name = def.overrideName or spellName(def.spellID)
                        if name == Talents.NAME then
                            local rank = tonumber(node.activeRank) or tonumber(node.currentRank) or 0
                            -- On a choice node, only the chosen entry counts.
                            if node.activeEntry and node.activeEntry.entryID and node.activeEntry.entryID ~= entryID then
                                rank = 0
                            end
                            if rank > bestRank then bestRank = rank end
                            bestMax = node.maxRanks or bestMax
                        end
                    end
                end
            end
        end
    end
    if nodesSeen == 0 then return nil end
    return bestRank, bestMax
end

-- Older talent API.
local function scanLegacy()
    if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return nil end
    local seen = 0
    for tab = 1, GetNumTalentTabs() do
        for i = 1, GetNumTalents(tab) do
            local name, _, _, _, rank, maxRank = GetTalentInfo(tab, i)
            seen = seen + 1
            if name == Talents.NAME then return tonumber(rank) or 0, maxRank end
        end
    end
    if seen == 0 then return nil end
    return 0
end

-- Updates Talents.rank. Returns true if the answer changed. An inconclusive scan keeps the
-- previous answer rather than flipping the addon on or off.
function Talents.Refresh()
    local ok, rank, maxRank = pcall(scanTrees)
    if not ok or rank == nil then
        ok, rank, maxRank = pcall(scanLegacy)
        if not ok then rank = nil end
    end
    if rank == nil then return false end
    local changed = (Talents.rank ~= rank)
    Talents.rank, Talents.maxRank = rank, maxRank
    return changed
end

-- True if we should coach. If we cannot tell, assume yes so a failed scan never silences you.
function Talents.Learned()
    if Talents.rank == nil then return true end
    return Talents.rank > 0
end

function Talents.Describe()
    if Talents.rank == nil then return "unknown (could not read talents)" end
    if Talents.rank == 0 then return "not learned in this talent setup" end
    return string.format("learned (rank %d%s)", Talents.rank, Talents.maxRank and ("/" .. Talents.maxRank) or "")
end

ns.Loader.Mark("Talents")
