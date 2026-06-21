local Spell = KCDM.Module("Spell")

local Secret = KCDM.Secret
local Duration = KCDM.Duration

local function safeAPICall(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then return nil end
    return result
end

local function safeCall(ns, method, ...)
    local api = _G[ns]
    if type(api) ~= "table" or type(api[method]) ~= "function" then
        return
    end
    return safeAPICall(api[method], ...)
end

local function computeCooldownActive(startTime, duration, enabled, explicitIsActive)
    if explicitIsActive ~= nil then
        return explicitIsActive == true
    end

    if enabled == false then
        return false
    end

    if type(startTime) ~= "number" or Secret.Is(startTime) then
        return false
    end

    if type(duration) ~= "number" or Secret.Is(duration) then
        return false
    end

    return startTime > 0 and duration > 0
end

local function normalizeEnabled(value)
    if type(value) == "number" then
        return value ~= 0
    end
    return value
end

local function getSpellCooldownDuration(spellID, isChargeCooldown)
    if type(spellID) ~= "number" then
        return
    end

    local method = isChargeCooldown == true and "GetSpellChargeDuration" or "GetSpellCooldownDuration"
    local durationObject = safeCall("C_Spell", method, spellID)
    if not Duration.IsDurationObject(durationObject) then
        return
    end

    return durationObject
end


function Spell.GetCooldown(spellID)
    if type(spellID) ~= "number" then
        return { ok = false }
    end

    local data = safeCall("C_Spell", "GetSpellCooldown", spellID)
    if type(data) ~= "table" then
        return { ok = false }
    end

    local enabled = normalizeEnabled(data.isEnabled)
    local isActive = computeCooldownActive(data.startTime, data.duration, enabled, data.isActive)

    -- Always prefer native DurationObject from API — handles secrets, drives widget natively.
    local durationObject = getSpellCooldownDuration(spellID, false)
    if durationObject == nil then
        durationObject = isActive and Duration.CreateFromStart(data.startTime, data.duration, data.modRate)
            or Duration.CreateZero()
    end

    -- Charge info: GetSpellCharges returns nil for non-charge spells.
    -- Use GetSpellDisplayCount for the display value (returns secret string
    -- in combat, directly forwardable to FontString:SetText — LAB pattern).
    local charges = nil
    local chargesData = safeCall("C_Spell", "GetSpellCharges", spellID)
    if type(chargesData) == "table" then
        local maxCharges = chargesData.maxCharges
        if maxCharges == nil or (type(maxCharges) == "number" and not Secret.Is(maxCharges) and maxCharges > 1) then
            local displayCount = safeCall("C_Spell", "GetSpellDisplayCount", spellID)
            charges = { current = displayCount, max = maxCharges }
        end
    end

    return {
        ok = true,
        cooldownTiming = {
            startTime = data.startTime,
            duration = data.duration,
            modRate = data.modRate,
            enabled = enabled,
            isOnGCD = data.isOnGCD,
            isActive = isActive,
            durationObject = durationObject,
        },
        charges = charges,
    }
end

function Spell.GetCharges(spellID)
    if type(spellID) ~= "number" then
        return
    end

    local C_Spell = _G.C_Spell
    if not C_Spell then return end

    -- CAST_COUNT spells (Implosion etc): use GetSpellCastCount
    local MagicValues = KCDM.MagicValues
    if MagicValues and MagicValues.IsCastCountSpell(spellID) then
        return safeCall("C_Spell", "GetSpellDisplayCount", spellID)
    end

    -- Charge spells: GetSpellCharges returns nil for non-charge spells.
    -- GetSpellDisplayCount returns secret-safe string for SetText.
    if type(C_Spell.GetSpellCharges) ~= "function" then return end
    local okCharges, chargesData = pcall(C_Spell.GetSpellCharges, spellID)
    if not okCharges or type(chargesData) ~= "table" then return end

    local maxCharges = chargesData.maxCharges
    if type(maxCharges) == "number" and not Secret.Is(maxCharges) and maxCharges <= 1 then
        return
    end

    return safeCall("C_Spell", "GetSpellDisplayCount", spellID)
end

function Spell.GetInfo(spellID)
    if type(spellID) ~= "number" then
        return
    end

    local info = safeCall("C_Spell", "GetSpellInfo", spellID)
    if type(info) ~= "table" then
        return
    end

    return info
end

function Spell.GetName(spellID)
    local info = Spell.GetInfo(spellID)
    if info then
        return info.name
    end
    return safeCall("C_Spell", "GetSpellName", spellID)
end

function Spell.GetTexture(spellID)
    local info = Spell.GetInfo(spellID)
    if info then
        return info.iconID
    end
    return safeCall("C_Spell", "GetSpellTexture", spellID)
end

function Spell.GetOriginalSpellTexture(spellID)
    local info = Spell.GetInfo(spellID)
    if info and info.originalIconID then
        return info.originalIconID
    end
    return Spell.GetTexture(spellID)
end

function Spell.RequestLoadSpellData(spellID)
    if type(spellID) ~= "number" then
        return
    end
    safeCall("C_Spell", "RequestLoadSpellData", spellID)
end

function Spell.IsInRange(spellID, targetUnit)
    if type(spellID) ~= "number" then
        return
    end
    return safeCall("C_Spell", "IsSpellInRange", spellID, targetUnit or "target")
end

function Spell.IsUsable(spellID)
    if type(spellID) ~= "number" then
        return nil, nil
    end

    local C_Spell = _G.C_Spell
    if not C_Spell or type(C_Spell.IsSpellUsable) ~= "function" then
        return nil, nil
    end

    local ok, usable, noMana = pcall(C_Spell.IsSpellUsable, spellID)
    if not ok then
        return nil, nil
    end

    return usable, noMana
end

function Spell.GetAutoCast(spellID)
    if type(spellID) ~= "number" then
        return nil, nil
    end

    local C_Spell = _G.C_Spell
    if not C_Spell or type(C_Spell.GetSpellAutoCast) ~= "function" then
        return nil, nil
    end

    local ok, autoCastAllowed, autoCastEnabled = pcall(C_Spell.GetSpellAutoCast, spellID)
    if not ok then
        return nil, nil
    end

    return autoCastAllowed, autoCastEnabled
end

function Spell.GetIDForSpellIdentifier(input)
    if type(input) ~= "string" then
        return
    end

    local C_Spell = _G.C_Spell
    if not C_Spell or type(C_Spell.GetSpellIDForSpellIdentifier) ~= "function" then
        return
    end

    local ok, spellID = pcall(C_Spell.GetSpellIDForSpellIdentifier, input)
    if not ok then
        return
    end

    return spellID
end

function Spell.IsKnown(spellID, bank)
    if type(spellID) ~= "number" then
        return false
    end

    local C_SpellBook = _G.C_SpellBook
    if not C_SpellBook or type(C_SpellBook.IsSpellKnown) ~= "function" then
        return false
    end

    local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID, bank)
    if not ok then
        return false
    end

    return known == true
end

function Spell.FindBaseSpellByID(spellID)
    if type(spellID) ~= "number" then
        return spellID
    end

    local C_SpellBook = _G.C_SpellBook
    if not C_SpellBook or type(C_SpellBook.FindBaseSpellByID) ~= "function" then
        return spellID
    end

    local ok, baseSpellID = pcall(C_SpellBook.FindBaseSpellByID, spellID)
    if not ok or type(baseSpellID) ~= "number" then
        return spellID
    end

    if Secret.Is(baseSpellID) then
        return spellID
    end

    return baseSpellID
end

function Spell.FindOverrideByID(spellID)
    if type(spellID) ~= "number" then
        return spellID
    end

    local C_SpellBook = _G.C_SpellBook
    if not C_SpellBook or type(C_SpellBook.FindSpellOverrideByID) ~= "function" then
        return spellID
    end

    local ok, overrideSpellID = pcall(C_SpellBook.FindSpellOverrideByID, spellID)
    if not ok or type(overrideSpellID) ~= "number" then
        return spellID
    end

    if Secret.Is(overrideSpellID) then
        return spellID
    end

    return overrideSpellID
end

function Spell.GetOverrideSpell(spellID)
    if type(spellID) ~= "number" then
        return spellID
    end

    local C_Spell = _G.C_Spell
    if not C_Spell or type(C_Spell.GetOverrideSpell) ~= "function" then
        return spellID
    end

    local ok, overrideSpellID = pcall(C_Spell.GetOverrideSpell, spellID)
    if not ok or type(overrideSpellID) ~= "number" then
        return spellID
    end

    if Secret.Is(overrideSpellID) then
        return spellID
    end

    return overrideSpellID
end

KCDM.Spell = Spell
