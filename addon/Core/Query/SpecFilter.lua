-- luacheck: globals C_SpellBook C_ClassTalents C_Traits Enum
local SpecFilter = KCDM.Module("SpecFilter")

-- Set of spellIDs visible for the current spec: spellID -> true.
-- Built by RebuildCache(). Empty = fail open (show all).
local specSpellSet = {}
local cacheBuilt = false

local function safeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return
end

-- Populate specSpellSet from the player spellbook skill lines.
-- Includes: skill lines with specID == nil (class baseline) or specID == currentSpecID.
-- SpellBookItemInfo.isOffSpec == true entries are excluded.
local function populateFromSpellbook(currentSpecID)
    if type(C_SpellBook) ~= "table" then return end
    local numLines = safeCall(C_SpellBook.GetNumSpellBookSkillLines)
    if type(numLines) ~= "number" or numLines == 0 then return end

    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0

    for i = 1, numLines do
        local info = safeCall(C_SpellBook.GetSpellBookSkillLineInfo, i)
        if type(info) == "table" then
            -- Include baseline (nil specID) and current spec lines; skip offspec lines
            local lineSpecID = info.specID
            if lineSpecID == nil or lineSpecID == currentSpecID then
                local offset = info.itemIndexOffset or 0
                local count = info.numSpellBookItems or 0
                for slot = offset + 1, offset + count do
                    local itemInfo = safeCall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
                    if type(itemInfo) == "table" and not itemInfo.isOffSpec then
                        local actionID = itemInfo.actionID
                        if type(actionID) == "number" and actionID > 0 then
                            specSpellSet[actionID] = true
                        end
                    end
                end
            end
        end
    end
end

-- Populate specSpellSet from the talent tree for currentSpecID.
-- Walks: GetTraitTreeForSpec -> GetTreeNodes -> each node -> entries -> definition -> spellID
local function populateFromTalentTree(currentSpecID)
    if type(C_ClassTalents) ~= "table" or type(C_Traits) ~= "table" then return end
    local treeID = safeCall(C_ClassTalents.GetTraitTreeForSpec, currentSpecID)
    if type(treeID) ~= "number" then return end

    local configID = safeCall(C_ClassTalents.GetActiveConfigID)
    if type(configID) ~= "number" then return end

    local nodeIDs = safeCall(C_Traits.GetTreeNodes, treeID)
    if type(nodeIDs) ~= "table" then return end

    for _, nodeID in ipairs(nodeIDs) do
        local nodeInfo = safeCall(C_Traits.GetNodeInfo, configID, nodeID)
        if type(nodeInfo) == "table" and type(nodeInfo.entryIDs) == "table" then
            for _, entryID in ipairs(nodeInfo.entryIDs) do
                local entryInfo = safeCall(C_Traits.GetEntryInfo, configID, entryID)
                if type(entryInfo) == "table" and type(entryInfo.definitionID) == "number" then
                    local defInfo = safeCall(C_Traits.GetDefinitionInfo, entryInfo.definitionID)
                    if type(defInfo) == "table" and type(defInfo.spellID) == "number" and defInfo.spellID > 0 then
                        specSpellSet[defInfo.spellID] = true
                    end
                end
            end
        end
    end
end

-- Populate specSpellSet from PvP talents (all available, not just selected).
local function populateFromPvPTalents()
    if type(C_SpecializationInfo) ~= "table" then return end
    local getSlotInfo = C_SpecializationInfo.GetPvpTalentSlotInfo
    local getTalentInfo = C_SpecializationInfo.GetPvpTalentInfo
    if type(getSlotInfo) ~= "function" or type(getTalentInfo) ~= "function" then return end

    for slot = 1, 4 do
        local slotInfo = safeCall(getSlotInfo, slot)
        if type(slotInfo) == "table" and type(slotInfo.availableTalentIDs) == "table" then
            for _, talentID in ipairs(slotInfo.availableTalentIDs) do
                local info = safeCall(getTalentInfo, talentID)
                if type(info) == "table" and type(info.spellID) == "number" and info.spellID > 0 then
                    specSpellSet[info.spellID] = true
                end
            end
        end
    end
end

-- Rebuild the spec spell cache for the current specialization.
-- Called at login and on PLAYER_SPECIALIZATION_CHANGED / SPELLS_CHANGED.
function SpecFilter.RebuildCache()
    -- wipe current cache
    for k in pairs(specSpellSet) do
        specSpellSet[k] = nil
    end
    cacheBuilt = true

    local currentSpecID = KCDM.Profile and KCDM.Profile.GetCurrentSpecID and KCDM.Profile.GetCurrentSpecID()
    if type(currentSpecID) ~= "number" then
        -- No spec available (loading screen, classic, etc.) — leave cache empty (fail open)
        cacheBuilt = false
        return
    end

    populateFromSpellbook(currentSpecID)
    populateFromTalentTree(currentSpecID)
    populateFromPvPTalents()
end

-- Returns true if the entry should be shown for the current spec.
-- Items are always shown. Unknown spells (not in cache) are hidden when cache is built.
-- If cache was never built, fail open (show all).
function SpecFilter.IsVisibleForCurrentSpec(entry)
    if type(entry) ~= "table" then return true end
    -- Only filter player spells — items, pets, and auras always visible
    if entry.type ~= "spell" then return true end

    -- Fail open if cache was never built (e.g., very early in login)
    if not cacheBuilt then return true end

    -- If cache is empty (no spec detected), show all
    if next(specSpellSet) == nil then return true end

    local spellID = entry.id
    if type(spellID) ~= "number" then return true end

    return specSpellSet[spellID] == true
end

-- Returns true if the spec cache has been built (for testing / diagnostics).
function SpecFilter.IsCacheBuilt()
    return cacheBuilt
end

-- Returns the number of spells in the current spec cache (for testing / diagnostics).
function SpecFilter.CacheSize()
    local n = 0
    for _ in pairs(specSpellSet) do n = n + 1 end
    return n
end

KCDM.SpecFilter = SpecFilter
