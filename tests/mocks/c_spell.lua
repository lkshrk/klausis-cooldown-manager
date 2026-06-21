---@diagnostic disable: unused-local
local M = {}

local frame = require("tests.mocks.frame")
local stateRef = {}

-- Wrap a scalar as a SecretNumber when secrets mode is active.
-- Live-combat contract: C_Spell.GetSpellCooldown returns secret startTime/duration/modRate
-- on any cooldown with a running state.
local function secretWrap(value)
    if value == nil or value == 0 then
        return value
    end
    if _G._issecretvalueEnabled and type(value) == "number" then
        return frame.makeSecretNumber(value)
    end
    return value
end

local function ensureState(state)
    state.spellCooldowns = state.spellCooldowns or {}
    state.spellCharges = state.spellCharges or {}
    state.spellNames = state.spellNames or {}
    state.spellTextures = state.spellTextures or {}
    state.spellAutoCast = state.spellAutoCast or {}
    state.spellUsable = state.spellUsable or {}
    state.spellKnown = state.spellKnown or {}
    state.playerSpells = state.playerSpells or {}
    state.activeOverrides = state.activeOverrides or {}
end

local function normalizeCooldown(info)
    local data = type(info) == "table" and info or {}

    local rawStart = data.startTime
    local rawDuration = data.duration
    local rawModRate = data.modRate
    local startTime = type(rawStart) == "number" and rawStart or 0
    local duration = type(rawDuration) == "number" and rawDuration or 0
    local modRate = type(rawModRate) == "number" and rawModRate or 1

    local isEnabled = data.isEnabled
    if isEnabled == nil then
        isEnabled = true
    end
    if type(isEnabled) == "number" then
        isEnabled = isEnabled ~= 0
    end

    -- 12.0.1 live contract: C_Spell.GetSpellCooldown always provides `isActive`
    -- (non-secret bool). Tests may pre-supply it; otherwise compute from plain
    -- fixture inputs BEFORE wrapping as secrets.
    local isActive = data.isActive
    if isActive == nil then
        isActive = isEnabled == true and startTime > 0 and duration > 0
    end

    return {
        startTime = secretWrap(startTime),
        duration = secretWrap(duration),
        isEnabled = isEnabled == true,
        modRate = secretWrap(modRate),
        isOnGCD = data.isOnGCD == true,
        isActive = isActive,
        maxCharges = type(data.maxCharges) == "number" and data.maxCharges or nil,
    }
end

local function normalizeCharges(info)
    local data = type(info) == "table" and info or {}
    return {
        currentCharges = type(data.currentCharges) == "number" and data.currentCharges or 0,
        maxCharges = type(data.maxCharges) == "number" and data.maxCharges or 0,
        cooldownStartTime = type(data.cooldownStartTime) == "number" and data.cooldownStartTime or 0,
        cooldownDuration = type(data.cooldownDuration) == "number" and data.cooldownDuration or 0,
        chargeModRate = type(data.chargeModRate) == "number" and data.chargeModRate or 1,
    }
end

local function buildDurationObject(data, startKey, durationKey, modRateKey)
    local durationUtil = _G.C_DurationUtil
    if type(durationUtil) ~= "table" or type(durationUtil.CreateDuration) ~= "function" then
        return nil
    end

    local startTime = type(data) == "table" and data[startKey] or nil
    local duration = type(data) == "table" and data[durationKey] or nil
    local modRate = type(data) == "table" and data[modRateKey] or 1
    if startTime == nil or duration == nil then
        return nil
    end

    local durationObject = durationUtil.CreateDuration()
    if type(durationObject) ~= "table" or type(durationObject.SetTimeFromStart) ~= "function" then
        return nil
    end

    -- DurationObject snapshot carries secret scalars in 12.0 live.
    durationObject:SetTimeFromStart(secretWrap(startTime), secretWrap(duration), secretWrap(modRate))
    return durationObject
end

local function install()
    _G.C_Spell = {
        GetSpellCooldown = function(spellIdentifier)
            local data = stateRef.spellCooldowns[spellIdentifier]
            if type(data) == "function" then
                data = data(spellIdentifier)
            end

            if data == nil then
                data = stateRef.spellDefaultCooldown
            end

            -- Per API spec: may return nil if spell not found
            if data == nil then
                return nil
            end

            return normalizeCooldown(data)
        end,

        GetSpellCastCount = function(spellID)
            return stateRef.spellCastCount and stateRef.spellCastCount[spellID]
        end,

        GetSpellCharges = function(spellIdentifier)
            local data = stateRef.spellCharges[spellIdentifier]
            if type(data) == "function" then
                data = data(spellIdentifier)
            end

            if data == nil then
                data = stateRef.spellDefaultCharges
            end

            -- Per API spec: may return nil
            if data == nil then
                return nil
            end

            return normalizeCharges(data)
        end,

        GetSpellDisplayCount = function(spellIdentifier)
            -- Call the live GetSpellCharges (may be overridden by tests)
            local getCharges = _G.C_Spell and _G.C_Spell.GetSpellCharges
            if type(getCharges) ~= "function" then return "" end
            local ok, data = pcall(getCharges, spellIdentifier)
            if not ok or type(data) ~= "table" then return "" end
            local current = data.currentCharges
            if current == nil then return "" end
            return tostring(current)
        end,

        GetSpellChargeDuration = function(spellIdentifier)
            local data = stateRef.spellCharges[spellIdentifier]
            if type(data) == "function" then
                data = data(spellIdentifier)
            end

            if data == nil then
                data = stateRef.spellDefaultCharges
            end

            if type(data) == "table" and type(data.chargeDurationObject) == "table" then
                return data.chargeDurationObject
            end

            return buildDurationObject(data, "cooldownStartTime", "cooldownDuration", "chargeModRate")
        end,

        GetSpellCooldownDuration = function(spellIdentifier)
            local data = stateRef.spellCooldowns[spellIdentifier]
            if type(data) == "function" then
                data = data(spellIdentifier)
            end

            if data == nil then
                data = stateRef.spellDefaultCooldown
            end

            if type(data) == "table" and type(data.durationObject) == "table" then
                return data.durationObject
            end

            return buildDurationObject(data, "startTime", "duration", "modRate")
        end,

        GetSpellName = function(spellID)
            return stateRef.spellNames[spellID]
        end,

        GetSpellTexture = function(spellID)
            return stateRef.spellTextures[spellID]
        end,

        GetSpellInfo = function(spellID)
            local name = stateRef.spellNames[spellID]
            local icon = stateRef.spellTextures[spellID]
            if name then
                return {
                    name = name,
                    iconID = icon,
                    spellID = spellID,
                    castTime = 0,
                    minRange = 0,
                    maxRange = 0,
                }
            end
            return nil
        end,

        GetSpellAutoCast = function(spellID)
            local data = stateRef.spellAutoCast[spellID]
            if type(data) == "function" then
                return data(spellID)
            end

            if type(data) == "table" then
                return data.autoCastAllowed == true, data.autoCastEnabled == true
            end

            return false, false
        end,

        IsSpellUsable = function(spellID)
            local data = stateRef.spellUsable[spellID]
            if type(data) == "function" then
                return data(spellID)
            end

            if type(data) == "table" then
                return data.usable == true, data.noMana == true
            end

            return true, false
        end,

        IsSpellKnown = function(spellID, isPet)
            local data = stateRef.spellKnown[spellID]
            if type(data) == "function" then
                return data(spellID, isPet)
            end
            return data == true
        end,

        IsPlayerSpell = function(spellID)
            local data = stateRef.playerSpells[spellID]
            if type(data) == "function" then
                return data(spellID)
            end
            return data == true
        end,

        GetOverrideSpell = function(spellID, spec, onlyKnown)
            local active = stateRef.activeOverrides[spellID]
            if active ~= nil then
                return active
            end
            return spellID
        end,
    }
end

function M.setup(state)
    stateRef = state or {}
    ensureState(stateRef)
    install()
end

function M.reset(state)
    stateRef = state or stateRef or {}
    stateRef.spellCooldowns = {}
    stateRef.spellCharges = {}
    stateRef.spellNames = {}
    stateRef.spellTextures = {}
    stateRef.spellAutoCast = {}
    stateRef.spellUsable = {}
    stateRef.spellKnown = {}
    stateRef.playerSpells = {}
    stateRef.activeOverrides = {}
    stateRef.spellDefaultCooldown = nil
    stateRef.spellDefaultCharges = nil
    stateRef.spellCastCount = {}
    install()
end

return M
