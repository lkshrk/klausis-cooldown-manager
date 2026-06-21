-- luacheck: globals CreateUnitHealPredictionCalculator UnitGetIncomingHeals UnitGetDetailedHealPrediction
local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}
UI.ResourceBar.Prediction = UI.ResourceBar.Prediction or {}

local Secret = KCDM.Secret

local BAR_PRIMARY = "primary"
local BAR_SECONDARY = "secondary"
local BAR_HEALTH = "health"
local BAR_KEYS = { BAR_PRIMARY, BAR_SECONDARY, BAR_HEALTH }

local currentCastSpellID = nil
local currentCastCostsByType = {}
local healCalculator = nil

local function canUseAsCostKey(value)
    if value == nil then
        return false
    end
    if Secret.Is(value) then
        return false
    end
    local valueType = type(value)
    return valueType == "number" or valueType == "string" or valueType == "boolean"
end

local function getSpellPowerCosts(spellID)
    local costsByType = {}
    if not spellID then
        return costsByType
    end

    local api = C_Spell
    if not api or not api.GetSpellPowerCost then
        return costsByType
    end

    local ok, costs = pcall(function()
        return api.GetSpellPowerCost(spellID)
    end)
    if not ok or type(costs) ~= "table" then
        return costsByType
    end

    for _, costInfo in ipairs(costs) do
        if type(costInfo) == "table" then
            local powerType = costInfo.type
            local cost = costInfo.cost
            local costPercent = costInfo.costPercent
            if canUseAsCostKey(powerType) then
                local entry = {}
                if type(cost) == "number" and not Secret.Is(cost) then
                    entry.cost = cost
                end
                if type(costPercent) == "number" and not Secret.Is(costPercent) then
                    entry.costPercent = costPercent
                end
                if entry.cost ~= nil or entry.costPercent ~= nil then
                    costsByType[powerType] = entry
                end
            end
        end
    end

    return costsByType
end

local function getCostInfoForPowerType(powerType)
    if not canUseAsCostKey(powerType) then
        return
    end
    return currentCastCostsByType[powerType]
end

local function clearBarPrediction(barType)
    if UI.ResourceBar.ClearFramePredictionForBar then
        UI.ResourceBar.ClearFramePredictionForBar(barType)
    end
end

local function updatePredictionForBar(barType)
    if not UI.ResourceBar.IsEnabled or not UI.ResourceBar.IsEnabled(barType) then
        clearBarPrediction(barType)
        return
    end

    local config = UI.ResourceBar.GetConfig and UI.ResourceBar.GetConfig(barType) or {}
    if config.showPrediction == false then
        clearBarPrediction(barType)
        return
    end

    if not UI.ResourceBar.GetCurrentPowerValues or not UI.ResourceBar.DetectPowerForBar then
        clearBarPrediction(barType)
        return
    end

    local powerType = UI.ResourceBar.DetectPowerForBar(barType)
    if not powerType or Secret.Is(powerType) then
        clearBarPrediction(barType)
        return
    end

    local current, max = UI.ResourceBar.GetCurrentPowerValues(powerType)
    if barType == BAR_HEALTH then
        if not healCalculator and type(CreateUnitHealPredictionCalculator) == "function" then
            healCalculator = CreateUnitHealPredictionCalculator()
            if healCalculator then
                pcall(function()
                    healCalculator:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
                    healCalculator:SetIncomingHealOverflowPercent(1.0)
                end)
            end
        end

        if not healCalculator then
            local incomingHeals = type(UnitGetIncomingHeals) == "function" and UnitGetIncomingHeals("player") or nil
            if incomingHeals == nil then
                clearBarPrediction(barType)
                return
            end
            if not Secret.Is(incomingHeals) and incomingHeals <= 0 then
                clearBarPrediction(barType)
                return
            end
            if UI.ResourceBar.SetFramePredictionForBar then
                UI.ResourceBar.SetFramePredictionForBar(barType, nil, incomingHeals, max, "heal", nil)
            end
            return
        end

        local ok, allHeal, _, _, healClamped = pcall(function()
            UnitGetDetailedHealPrediction("player", nil, healCalculator)
            return healCalculator:GetIncomingHeals()
        end)
        if not ok or allHeal == nil then
            clearBarPrediction(barType)
            return
        end
        if not Secret.Is(allHeal) and allHeal <= 0 then
            clearBarPrediction(barType)
            return
        end
        if UI.ResourceBar.SetFramePredictionForBar then
            UI.ResourceBar.SetFramePredictionForBar(barType, nil, allHeal, max, "heal", healClamped)
        end
        return
    end

    local costInfo = getCostInfoForPowerType(powerType)
    if type(costInfo) == "table" and type(costInfo.costPercent) == "number" and costInfo.costPercent > 0 then
        if UI.ResourceBar.SetFramePredictionForBar then
            UI.ResourceBar.SetFramePredictionForBar(barType, current, costInfo.costPercent, max, "costPercent")
        end
        return
    end

    if current == nil or max == nil then
        clearBarPrediction(barType)
        return
    end

    if Secret.Is(current) or Secret.Is(max) then
        clearBarPrediction(barType)
        return
    end

    local cost = type(costInfo) == "table" and costInfo.cost or 0
    if type(cost) == "number" and cost > 0 then
        local predictedValue = current - cost
        if UI.ResourceBar.SetFramePredictionForBar then
            UI.ResourceBar.SetFramePredictionForBar(barType, current, predictedValue, max, "cost")
        end
    else
        clearBarPrediction(barType)
    end
end

local function updatePrediction()
    for _, barType in ipairs(BAR_KEYS) do
        updatePredictionForBar(barType)
    end
end

local function onSpellCastStart(unit, _, spellID)
    if unit ~= "player" then return end

    currentCastSpellID = spellID
    currentCastCostsByType = getSpellPowerCosts(spellID)

    for _, barType in ipairs(BAR_KEYS) do
        if UI.ResourceBar.IsEnabled and UI.ResourceBar.IsEnabled(barType) then
            updatePredictionForBar(barType)
        end
    end
end

local function clearCurrentCastIfMatching(spellID)
    if spellID == currentCastSpellID then
        currentCastSpellID = nil
        currentCastCostsByType = {}
    end
end

local function onSpellCastSucceeded(unit, _, spellID)
    if unit ~= "player" then return end
    clearCurrentCastIfMatching(spellID)
    for _, barType in ipairs(BAR_KEYS) do
        if UI.ResourceBar.IsEnabled and UI.ResourceBar.IsEnabled(barType) then
            updatePredictionForBar(barType)
        end
    end
end

local function onSpellCastStop(unit, _, spellID)
    if unit ~= "player" then return end
    clearCurrentCastIfMatching(spellID)
    for _, barType in ipairs(BAR_KEYS) do
        if UI.ResourceBar.IsEnabled and UI.ResourceBar.IsEnabled(barType) then
            updatePredictionForBar(barType)
        end
    end
end

local function onUnitPowerUpdate(unit)
    if unit ~= "player" then return end
    if not UI.ResourceBar.IsEnabled or not UI.ResourceBar.IsEnabled(BAR_PRIMARY) then
        return
    end
    updatePredictionForBar(BAR_PRIMARY)
end

local function onUnitHealthUpdate(unit)
    if unit ~= "player" then return end
    if not UI.ResourceBar.IsEnabled or not UI.ResourceBar.IsEnabled(BAR_HEALTH) then
        return
    end
    updatePredictionForBar(BAR_HEALTH)
end

function UI.ResourceBar.Prediction.OnEvent(event, ...)
    if event == "UNIT_SPELLCAST_START" then
        onSpellCastStart(...)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        onSpellCastSucceeded(...)
    elseif event == "UNIT_SPELLCAST_STOP"
        or event == "UNIT_SPELLCAST_INTERRUPTED"
        or event == "UNIT_SPELLCAST_FAILED"
    then
        onSpellCastStop(...)
    elseif event == "UNIT_POWER_UPDATE" then
        onUnitPowerUpdate(...)
    elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_HEAL_PREDICTION"
        or event == "UNIT_ABSORB_AMOUNT_CHANGED"
    then
        onUnitHealthUpdate(...)
    end
end

function UI.ResourceBar.Prediction.Update()
    updatePrediction()
end

function UI.ResourceBar.Prediction.Clear()
    currentCastSpellID = nil
    currentCastCostsByType = {}
    for _, barType in ipairs(BAR_KEYS) do
        clearBarPrediction(barType)
    end
end

-- === FRAME-LEVEL DISPLAY (barType-based, called from ResourceBar/init.lua) ===
-- These functions display prediction on the managed bar frames.
-- They use UI.ResourceBar._getFrame to access frames without depending on Frame.lua internals.

local PREDICTION_ALPHA = 0.75

local function isPublicNumber(value)
    return type(value) == "number" and not (Secret and Secret.Is(value))
end

local function clampColor(v)
    if type(v) ~= "number" then return 0 end
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end

local function calculatePredictionColor(r, g, b)
    r = clampColor(r or 0)
    g = clampColor(g or 0)
    b = clampColor(b or 0)
    local luminance = (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
    local mixTarget = luminance > 0.58 and 0 or 1
    local mixAmount = luminance > 0.58 and 0.4 or 0.35
    return clampColor(r + ((mixTarget - r) * mixAmount)),
           clampColor(g + ((mixTarget - g) * mixAmount)),
           clampColor(b + ((mixTarget - b) * mixAmount))
end

local function setPredictionDisplay(barType, current, predictedValue, max, predictionType, isOverheal)
    local f = UI.ResourceBar._getFrame and UI.ResourceBar._getFrame(barType)
    if not f or not f.PredictionBar or not f.StatusBar then return end

    local baseR, baseG, baseB = f.StatusBar:GetStatusBarColor()
    local predictionR, predictionG, predictionB = calculatePredictionColor(baseR, baseG, baseB)

    if f.OverhealGlow then
        f.OverhealGlow:Hide()
    end

    if predictionType == "costPercent" then
        if type(predictedValue) ~= "number" or (Secret and Secret.Is(predictedValue)) or predictedValue <= 0 then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end

        local getStatusBarTexture = f.StatusBar.GetStatusBarTexture
        local texture = type(getStatusBarTexture) == "function" and getStatusBarTexture(f.StatusBar) or nil
        local barWidth = f.StatusBar:GetWidth()
        if not texture or not barWidth or barWidth <= 0 then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end

        local overlayWidth = barWidth * (predictedValue / 100)
        if overlayWidth <= 0 then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end
        if overlayWidth > barWidth then overlayWidth = barWidth end

        f.PredictionBar:ClearAllPoints()
        f.PredictionBar:SetPoint("TOP", f.StatusBar, "TOP", 0, 0)
        f.PredictionBar:SetPoint("BOTTOM", f.StatusBar, "BOTTOM", 0, 0)
        f.PredictionBar:SetPoint("RIGHT", texture, "RIGHT", 0, 0)
        f.PredictionBar:SetWidth(overlayWidth)
        f.PredictionBar:SetMinMaxValues(0, 1)
        f.PredictionBar:SetValue(1)
        f.PredictionBar:SetStatusBarColor(predictionR, predictionG, predictionB)
        f.PredictionBar:SetAlpha(PREDICTION_ALPHA)
        f.PredictionBar:Show()
        f.StatusBar:SetAlpha(1.0)
        return
    end

    if predictionType == "heal" then
        if predictedValue == nil then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end
        if Secret and not Secret.Is(predictedValue) and predictedValue <= 0 then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end

        local getStatusBarTexture = f.StatusBar.GetStatusBarTexture
        local texture = type(getStatusBarTexture) == "function" and getStatusBarTexture(f.StatusBar) or nil
        if not texture then
            f.PredictionBar:Hide()
            f.StatusBar:SetAlpha(1.0)
            return
        end

        pcall(function() f.PredictionBar:SetMinMaxValues(0, max) end)
        f.PredictionBar:ClearAllPoints()
        f.PredictionBar:SetPoint("TOP", f, "TOP", 0, 0)
        f.PredictionBar:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
        -- With reverseFill, the filled portion is on the right and empty grows
        -- from the left; anchor incoming-heal overlay on the left edge instead.
        local reverseFill = false
        if type(f.StatusBar.GetReverseFill) == "function" then
            local ok, reversed = pcall(f.StatusBar.GetReverseFill, f.StatusBar)
            reverseFill = ok and reversed == true
        end
        if reverseFill then
            f.PredictionBar:SetPoint("RIGHT", texture, "LEFT", 0, 0)
            f.PredictionBar:SetPoint("LEFT", f, "LEFT", -5, 0)
        else
            f.PredictionBar:SetPoint("LEFT", texture, "RIGHT", 0, 0)
            f.PredictionBar:SetPoint("RIGHT", f, "RIGHT", 5, 0)
        end
        f.PredictionBar:SetStatusBarColor(predictionR, predictionG, predictionB)
        f.PredictionBar:SetAlpha(PREDICTION_ALPHA)
        pcall(function() f.PredictionBar:SetValue(predictedValue) end)
        f.PredictionBar:Show()
        f.StatusBar:SetAlpha(1.0)

        if f.OverhealGlow and type(f.OverhealGlow.SetAlphaFromBoolean) == "function" then
            f.OverhealGlow:SetAlphaFromBoolean(isOverheal, 1, 0)
        end
        return
    end

    if not isPublicNumber(current) or not isPublicNumber(predictedValue) or not isPublicNumber(max) then
        f.PredictionBar:Hide()
        f.StatusBar:SetAlpha(1.0)
        return
    end

    f.PredictionBar:SetMinMaxValues(0, max)
    local displayValue = predictedValue
    if displayValue < 0 then displayValue = 0 end
    if displayValue > max then displayValue = max end

    if predictionType == "cost" then
        f.StatusBar:SetAlpha(1.0)
        pcall(function() f.StatusBar:SetValue(displayValue) end)
        f.PredictionBar:SetStatusBarColor(predictionR, predictionG, predictionB)
        f.PredictionBar:SetAlpha(PREDICTION_ALPHA)
        pcall(function() f.PredictionBar:SetValue(current) end)
        f.PredictionBar:Show()
    else
        f.PredictionBar:Hide()
        f.StatusBar:SetAlpha(1.0)
    end
end

local function clearPredictionDisplay(barType)
    local f = UI.ResourceBar._getFrame and UI.ResourceBar._getFrame(barType)
    if f then
        if f.PredictionBar then f.PredictionBar:Hide() end
        if f.OverhealGlow then f.OverhealGlow:Hide() end
        if f.StatusBar then f.StatusBar:SetAlpha(1.0) end
    end
end

function UI.ResourceBar.SetFramePredictionForBar(barType, current, predictedValue, max, predictionType, isOverheal)
    setPredictionDisplay(barType, current, predictedValue, max, predictionType, isOverheal)
end

function UI.ResourceBar.ClearFramePredictionForBar(barType)
    clearPredictionDisplay(barType)
end

function UI.ResourceBar.SetFramePrediction(current, predictedValue, max, predictionType)
    setPredictionDisplay("secondary", current, predictedValue, max, predictionType)
end

function UI.ResourceBar.ClearFramePrediction()
    clearPredictionDisplay("secondary")
end

KCDM.UI = UI
