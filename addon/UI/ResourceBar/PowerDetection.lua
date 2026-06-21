-- luacheck: globals UnitHealth UnitPowerType
local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}

local BAR_PRIMARY = "primary"
local BAR_SECONDARY = "secondary"
local BAR_HEALTH = "health"

local VALID_BAR_TYPES = {
    [BAR_PRIMARY] = true,
    [BAR_SECONDARY] = true,
    [BAR_HEALTH] = true,
}

local function normalizeBarType(barType)
    if VALID_BAR_TYPES[barType] then
        return barType
    end
    return BAR_SECONDARY
end

local function detectPrimaryPower()
    if type(UnitPowerType) ~= "function" then
        return
    end

    local powerType = UnitPowerType("player")
    if powerType == nil then
        return
    end
    return powerType
end

local function detectSecondaryPower()
    local powerTypes = (Enum and Enum.PowerType) or {}
    local _, class = UnitClass("player")
    local spec = GetSpecialization()
    local specID = spec and GetSpecializationInfo(spec)

    if not specID then
        return
    end

    local MagicValues = KCDM.MagicValues
    local SPEC = MagicValues and MagicValues.SPEC or {}

    if class == "WARLOCK" then
        return powerTypes.SoulShards
    elseif class == "PALADIN" then
        return powerTypes.HolyPower
    elseif class == "ROGUE" then
        return powerTypes.ComboPoints
    elseif class == "DRUID" then
        local form = GetShapeshiftFormID()
        if form == 1 then
            return powerTypes.ComboPoints
        end
    elseif class == "MONK" then
        if specID == SPEC.WINDWALKER then
            return powerTypes.Chi
        elseif specID == SPEC.BREWMASTER then
            return "STAGGER"
        end
    elseif class == "MAGE" and specID == SPEC.ARCANE then
        return powerTypes.ArcaneCharges
    elseif class == "EVOKER" then
        return powerTypes.Essence
    elseif class == "DEATHKNIGHT" then
        return powerTypes.Runes
    elseif class == "DEMONHUNTER" then
        if specID == SPEC.VENGEANCE then
            return "SOUL_FRAGMENTS"
        end
    elseif class == "SHAMAN" and specID == SPEC.ENHANCEMENT then
        return powerTypes.Maelstrom
    end

    return
end

local function getPowerTypeName(powerType)
    local powerTypes = (Enum and Enum.PowerType) or {}
    if powerType == nil then return "None" end
    if powerType == "HEALTH" then return "Health" end
    if powerType == "STAGGER" then return "Stagger" end
    if powerType == "SOUL_FRAGMENTS" then return "Soul Fragments" end

    for name, value in pairs(powerTypes) do
        if value == powerType then
            return name:gsub("([a-z])([A-Z])", "%1 %2")
        end
    end

    return "Unknown"
end

local function detectPowerForBar(barType)
    barType = normalizeBarType(barType)
    if barType == BAR_PRIMARY then
        return detectPrimaryPower()
    elseif barType == BAR_HEALTH then
        return "HEALTH"
    end
    return detectSecondaryPower()
end

local function getPowerValues(powerType)
    local powerTypes = (Enum and Enum.PowerType) or {}
    if not powerType then return nil, nil end

    local current, max

    if powerType == "HEALTH" then
        if type(UnitHealth) ~= "function" or type(UnitHealthMax) ~= "function" then
            return nil, nil
        end
        current = UnitHealth("player")
        max = UnitHealthMax("player")
    elseif powerType == "STAGGER" then
        current = type(UnitStagger) == "function" and (UnitStagger("player") or 0) or 0
        max = type(UnitHealthMax) == "function" and (UnitHealthMax("player") or 1) or 1
    elseif powerType == "SOUL_FRAGMENTS" then
        local MagicValues = KCDM.MagicValues
        local spellID = MagicValues and MagicValues.SOUL_FRAGMENTS or 203981
        local auraAPI = C_UnitAuras
        local auraData = auraAPI and auraAPI.GetPlayerAuraBySpellID and auraAPI.GetPlayerAuraBySpellID(spellID) or nil
        current = auraData and auraData.applications or 0
        max = 5
    elseif powerType == powerTypes.Runes then
        current = 0
        max = 6
        for i = 1, 6 do
            local runeReady = false
            if type(GetRuneCooldown) == "function" then
                local _, _, ready = GetRuneCooldown(i)
                runeReady = ready == true
            end
            if runeReady then
                current = current + 1
            end
        end
    else
        if type(UnitPower) ~= "function" or type(UnitPowerMax) ~= "function" then
            return nil, nil
        end
        current = UnitPower("player", powerType)
        max = UnitPowerMax("player", powerType)
    end

    return current, max
end

function UI.ResourceBar.DetectSecondaryPower()
    return detectSecondaryPower()
end

function UI.ResourceBar.DetectPrimaryPower()
    return detectPrimaryPower()
end

function UI.ResourceBar.DetectPowerForBar(barType)
    return detectPowerForBar(barType)
end

function UI.ResourceBar.GetPowerTypeName(powerType)
    return getPowerTypeName(powerType)
end

function UI.ResourceBar.GetCurrentPowerValues(powerType)
    return getPowerValues(powerType)
end
