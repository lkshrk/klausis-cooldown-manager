local Events = KCDM.Events
Events.Player = Events.Player or {}

local glowingSpells = {}

function Events.Player.IsSpellGlowing(source, id, unit)
    local spellID = source
    local sourceType = "spell"
    local sourceUnit = unit or "player"

    if type(source) == "table" then
        sourceType = source.type or "spell"
        spellID = source.id
        sourceUnit = source.unit or "player"
    elseif type(source) == "string" and type(id) == "number" then
        sourceType = source
        spellID = id
    end

    if type(spellID) ~= "number" then
        return false
    end

    local dataStore = KCDM.DataStore
    if dataStore then
        local key = KCDM.Entry.ComposeKey(sourceType, spellID, sourceUnit)
        local entry = dataStore.Get(key)
        if type(entry) == "table" then
            return entry.isGlowing == true
        end
    end
    return glowingSpells[spellID] == true
end

function Events.Player.SetGlowState(spellID, glowing)
    if type(spellID) ~= "number" then
        return
    end

    local dataStore = KCDM.DataStore
    if dataStore then
        if glowing then
            local entry = dataStore.GetOrCreate("spell", spellID, "player")
            entry:SetGlowing(true)
        else
            local key = KCDM.Entry.ComposeKey("spell", spellID, "player")
            local entry = dataStore.Get(key)
            if type(entry) == "table" then
                entry:SetGlowing(false)
            end
        end

        local C_Spell = _G.C_Spell

        -- Also set glow on base spell entry (event fires with override ID)
        if type(C_Spell) == "table" and type(C_Spell.GetBaseSpell) == "function" then
            local ok, baseID = pcall(C_Spell.GetBaseSpell, spellID)
            if ok and type(baseID) == "number" and baseID ~= spellID then
                local baseKey = KCDM.Entry.ComposeKey("spell", baseID, "player")
                local baseEntry = dataStore.Get(baseKey)
                if type(baseEntry) == "table" then
                    baseEntry:SetGlowing(glowing == true)
                end
            end
        end

        -- Also set glow on override spell entry (event fires with base ID)
        if type(C_Spell) == "table" and type(C_Spell.GetOverrideSpell) == "function" then
            local ok, overrideID = pcall(C_Spell.GetOverrideSpell, spellID)
            if ok and type(overrideID) == "number" and overrideID ~= spellID then
                local overrideKey = KCDM.Entry.ComposeKey("spell", overrideID, "player")
                local overrideEntry = dataStore.Get(overrideKey)
                if type(overrideEntry) == "table" then
                    overrideEntry:SetGlowing(glowing == true)
                end
            end

            -- Forward scan: glow fires on override 434635, entry tracks base 105174.
            -- GetBaseSpell may not know buff-driven overrides. Check all spell entries
            -- to see if their active override matches the glow spellID.
            local spellEntries = dataStore.GetEntriesByType("spell")
            for _, entry in pairs(spellEntries) do
                if type(entry) == "table" and type(entry.id) == "number" and entry.id ~= spellID then
                    local eOk, eOverride = pcall(C_Spell.GetOverrideSpell, entry.id)
                    if eOk and eOverride == spellID then
                        entry:SetGlowing(glowing == true)
                    end
                end
            end
        end
    end
    glowingSpells[spellID] = glowing or nil
    Events.RequestRefresh()
end

function Events.Player.ScanGlowState()
    local C_SAO = _G.C_SpellActivationOverlay
    if type(C_SAO) ~= "table" or type(C_SAO.IsSpellOverlayed) ~= "function" then
        return
    end

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesByType) ~= "function" then
        return
    end

    local C_Spell = _G.C_Spell
    local hasGetOverride = type(C_Spell) == "table" and type(C_Spell.GetOverrideSpell) == "function"
    local hasGetBase = type(C_Spell) == "table" and type(C_Spell.GetBaseSpell) == "function"

    local spellEntries = dataStore.GetEntriesByType("spell")
    for _, entry in pairs(spellEntries) do
        if type(entry) == "table" and type(entry.id) == "number" then
            local id = entry.id
            local isGlowing = false

            -- Check the entry's own spell ID
            local ok, overlayed = pcall(C_SAO.IsSpellOverlayed, id)
            if ok and overlayed == true then
                isGlowing = true
            end

            -- Check the active override (entry tracks base, glow on override)
            if not isGlowing and hasGetOverride then
                local oOk, overrideID = pcall(C_Spell.GetOverrideSpell, id)
                if oOk and type(overrideID) == "number" and overrideID ~= id then
                    ok, overlayed = pcall(C_SAO.IsSpellOverlayed, overrideID)
                    if ok and overlayed == true then
                        isGlowing = true
                    end
                end
            end

            -- Check the base spell (entry tracks override, glow on base)
            if not isGlowing and hasGetBase then
                local bOk, baseID = pcall(C_Spell.GetBaseSpell, id)
                if bOk and type(baseID) == "number" and baseID ~= id then
                    ok, overlayed = pcall(C_SAO.IsSpellOverlayed, baseID)
                    if ok and overlayed == true then
                        isGlowing = true
                    end
                end
            end

            if isGlowing then
                entry:SetGlowing(true)
                glowingSpells[id] = true
            end
        end
    end
end

function Events.Player.OnCombatEnded()
    local auraService = KCDM.AuraService
    if auraService and auraService.OnCombatEnded then
        auraService.OnCombatEnded()
    end
end

function Events.Player.OnPetChanged()
    local spellIndex = KCDM.SpellIndex:Instance()
    spellIndex.OnPetChanged(spellIndex)
end

function Events.Player.OnSpellbookChanged()
    local spellIndex = KCDM.SpellIndex:Instance()
    spellIndex.OnSpellbookChanged(spellIndex)
end

function Events.Player.OnBagsChanged()
    local spellIndex = KCDM.SpellIndex:Instance()
    spellIndex.OnBagsChanged(spellIndex)
end

local function rebuildSpecFilterAndRefreshUI()
    if type(KCDM.SpecFilter) == "table" and type(KCDM.SpecFilter.RebuildCache) == "function" then
        KCDM.SpecFilter.RebuildCache()
    end

    local Config = KCDM.Config
    local configInternal = Config and Config._internal
    if configInternal and type(configInternal.RefreshConfigUI) == "function" then
        configInternal.RefreshConfigUI()
    end
end

Events.Player._rebuildSpecFilterAndRefreshUI = rebuildSpecFilterAndRefreshUI

function Events.Player.OnTalentChanged()
    local ok, inCombat = pcall(InCombatLockdown)
    if ok and inCombat then
        return
    end
    Events.Player.OnSpellbookChanged()
    rebuildSpecFilterAndRefreshUI()
    Events.RequestRefresh()
end

local function switchSpecProfile()
    local aceDB = KCDM.db
    if type(aceDB) ~= "table" then return end

    local global = aceDB.global
    if type(global) ~= "table" or global.specProfilesEnabled ~= true then return end

    local specID = KCDM.Profile.GetCurrentSpecID()
    if not specID then return end

    local map = global.specProfileMap or {}
    local targetProfile = map[tostring(specID)]
    if type(targetProfile) ~= "string" or targetProfile == "" then return end

    local currentProfile = aceDB:GetCurrentProfile()
    if targetProfile == currentProfile then return end

    local profiles = aceDB.profiles or {}
    if not profiles[targetProfile] then return end

    KCDM.Profile.ApplyProfile(targetProfile)
end

function Events.Player.OnSpecializationChanged(unit)
    if unit ~= "player" then return end

    switchSpecProfile()
    Events.Player.OnSpellbookChanged()
    rebuildSpecFilterAndRefreshUI()

    -- Refresh CDM aura info for new spec (which spells have auras)
    local CDMBridge = KCDM.CDMBridge
    if CDMBridge and type(CDMBridge.PopulateAuraInfo) == "function" then
        pcall(CDMBridge.PopulateAuraInfo)
    end
    -- Reclassify displayMode against fresh CDM data.
    if KCDM.DataStore and type(KCDM.DataStore.ClassifyAllEntries) == "function" then
        KCDM.DataStore.ClassifyAllEntries()
    end

    -- Check if the new spec has an aura helper layout
    local StockCDM = KCDM.StockCDM
    if StockCDM and type(StockCDM.CheckAuraHelperLayout) == "function" then
        StockCDM.CheckAuraHelperLayout()
    end

    Events.RequestRefresh()
end

return Events.Player
