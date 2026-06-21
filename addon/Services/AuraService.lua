local AuraService = KCDM.Module("AuraService")
local Visibility = KCDM.Visibility

local VIS_ALWAYS = 0
local CDM_SETTING_VISIBILITY = 6

local function isHarmfulSpell(spellID)
    local ok, helpful = pcall(_G.C_Spell.IsSpellHelpful, spellID)
    if ok and helpful ~= nil and not issecretvalue(helpful) then
        return helpful == false
    end

    return KCDM.CDMBridge.SpellHasAura(spellID) and not KCDM.CDMBridge.IsSpellSelfAura(spellID)
end

local function applyCDMVisibilitySettings()
    local mgr = rawget(_G, "EditModeManagerFrame")
    if not mgr or not mgr.OnSystemSettingChange then
        return
    end

    local MagicValues = KCDM.MagicValues
    local viewers = MagicValues and MagicValues.CDM_VIEWERS or {}
    for _, viewerName in ipairs(viewers) do
        local viewer = _G[viewerName]
        if viewer and viewer.visibleSetting ~= VIS_ALWAYS then
            pcall(mgr.OnSystemSettingChange, mgr, viewer, CDM_SETTING_VISIBILITY, VIS_ALWAYS)
        end
    end

    if mgr.SaveLayouts then
        pcall(mgr.SaveLayouts, mgr)
    end
end

function AuraService.ShowAllCDMFrames()
    -- Cannot call EditMode protected functions during combat. Caller is the
    -- delayed PLAYER_LOGIN init path; combat at login is unusual but possible
    -- after a /reload mid-fight.
    if Visibility.InCombatLockdown() then
        return
    end

    applyCDMVisibilitySettings()
end

function AuraService.OnCombatEnded()
    local dataStore = KCDM.DataStore
    local spellEntries = type(dataStore) == "table" and dataStore.GetEntriesByType("spell") or nil
    if type(spellEntries) ~= "table" then
        return
    end

    local clearedSpellIDs = {}
    for _, entry in pairs(spellEntries) do
        if type(entry) == "table" and type(entry.id) == "number" and isHarmfulSpell(entry.id) then
            entry:ClearAuraFields()

            if not clearedSpellIDs[entry.id] then
                KCDM.CDMBridge.ClearRuntimeAuraState(entry.id)
                clearedSpellIDs[entry.id] = true
            end
        end
    end
end

KCDM.AuraService = AuraService
