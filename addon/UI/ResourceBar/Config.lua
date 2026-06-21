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

local DEFAULT_TEXT = {
    main = {
        fontFace = "Fonts\\FRIZQT__.TTF",
        fontSize = 12,
        fontFlags = "OUTLINE",
        color = { r = 1, g = 1, b = 1, a = 1 },
        point = "CENTER",
        relativePoint = "CENTER",
        offsetX = 0,
        offsetY = 0,
    },
    additional = {
        labelFormat = "none",
        fontFace = "Fonts\\FRIZQT__.TTF",
        fontSize = 12,
        fontFlags = "OUTLINE",
        color = { r = 1, g = 1, b = 1, a = 1 },
        point = "RIGHT",
        relativePoint = "RIGHT",
        offsetX = -6,
        offsetY = 0,
    },
}

local DEFAULT_COMMON = {
    showPrediction = true,
    matchAnchorWidth = false,
    width = 200,
    height = 20,
    backgroundColor = { 0.1, 0.1, 0.1, 0.8 },
    borderWidth = 1,
    borderColor = { 0, 0, 0, 1 },
    useClassColor = true,
    visibilityMode = "always",
    texture = "Solid",
    anchor = {
        point = "CENTER",
        relativeTo = "UIParent",
        relativePoint = "CENTER",
        offsetX = 0,
        offsetY = -50,
    },
    frameStrata = "MEDIUM",
    reverseFill = false,
    separators = {
        mode = "none",
        step = 20,
        values = {},
    },
}

local VALID_SEPARATOR_MODES = {
    none = true,
    percent = true,
    absolute = true,
}

local DEFAULTS = {
    [BAR_PRIMARY] = {
        enabled = false,
        useClassColor = false,
    },
    [BAR_SECONDARY] = {
        enabled = false,
        useClassColor = true,
        foregroundColor = { 0.6, 0.2, 0.9, 1.0 },
    },
    [BAR_HEALTH] = {
        enabled = false,
        useClassColor = false,
        foregroundColor = { 0.85, 0.2, 0.2, 1.0 },
        absorb = {
            mode = "disabled",
            texture = "Stripes",
            color = { r = 1, g = 1, b = 1, a = 0.7 },
            showAmount = false,
        },
    },
}

local BAR_DB_KEYS = {
    [BAR_PRIMARY] = "primaryResourceBar",
    [BAR_SECONDARY] = "secondaryResourceBar",
    [BAR_HEALTH] = "healthBar",
}

local function normalizeBarType(barType)
    if VALID_BAR_TYPES[barType] then
        return barType
    end
    return BAR_SECONDARY
end

local function getBarDBKey(barType)
    return BAR_DB_KEYS[normalizeBarType(barType)]
end

local function normalizeSeparatorsConfig(config)
    local separators = type(config.separators) == "table" and config.separators or {}
    if not VALID_SEPARATOR_MODES[separators.mode] then
        separators.mode = "none"
    end
    if type(separators.step) ~= "number" or separators.step <= 0 then
        separators.step = 20
    end
    if type(separators.values) ~= "table" then
        separators.values = {}
    end
    config.separators = separators
end

local function normalizeAbsorbConfig(config, barType)
    if normalizeBarType(barType) ~= BAR_HEALTH then
        return
    end

    local defaults = DEFAULTS[BAR_HEALTH].absorb or {}
    config.absorb = type(config.absorb) == "table" and config.absorb or {}
    config.absorb.mode = config.absorb.mode or defaults.mode or "disabled"
    config.absorb.texture = config.absorb.texture or defaults.texture or "Solid"
    config.absorb.color = type(config.absorb.color) == "table" and config.absorb.color or defaults.color
    config.absorb.showAmount = config.absorb.showAmount == true
end

local function getDB(barType)
    local db = KCDM.DB.Get()
    if not db then return nil end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    return db[key]
end

local getConfig

local function normalizeTextConfig(config)
    config.text = type(config.text) == "table" and config.text or {}

    if type(config.mainText) == "table" and type(config.text.main) ~= "table" then
        config.text.main = config.mainText
    end
    if type(config.additionalText) == "table" and type(config.text.additional) ~= "table" then
        config.text.additional = config.additionalText
    end

    config.text.main = type(config.text.main) == "table" and config.text.main or {}
    config.text.additional = type(config.text.additional) == "table" and config.text.additional or {}

    if config.labelFormat ~= nil and config.text.main.labelFormat == nil then
        config.text.main.labelFormat = config.labelFormat
    end
    if config.additionalLabelFormat ~= nil and config.text.additional.labelFormat == nil then
        config.text.additional.labelFormat = config.additionalLabelFormat
    end

    for key, defaults in pairs(DEFAULT_TEXT) do
        local textConfig = config.text[key]
        textConfig.fontFace = textConfig.fontFace or defaults.fontFace
        textConfig.fontSize = textConfig.fontSize or defaults.fontSize
        textConfig.fontFlags = textConfig.fontFlags or defaults.fontFlags
        textConfig.color = type(textConfig.color) == "table" and textConfig.color or defaults.color
        if defaults.labelFormat ~= nil and textConfig.labelFormat == nil then
            textConfig.labelFormat = defaults.labelFormat
        end
        textConfig.point = textConfig.point or defaults.point
        textConfig.relativePoint = textConfig.relativePoint or defaults.relativePoint
        textConfig.offsetX = textConfig.offsetX or defaults.offsetX
        textConfig.offsetY = textConfig.offsetY or defaults.offsetY
        -- template is an optional string token path; absence means fall back to labelFormat
        if textConfig.template ~= nil and type(textConfig.template) ~= "string" then
            textConfig.template = nil
        end
    end

    config.labelFormat = nil
    config.additionalLabelFormat = nil
    config.mainText = nil
    config.additionalText = nil
end

local function getTextConfig(barType, textKey)
    local config = getConfig(barType)
    normalizeTextConfig(config)
    return config.text[textKey or "main"]
end

local function getDefaultLabelFormat(barType, textKey, powerType)
    textKey = textKey or "main"
    barType = normalizeBarType(barType)

    if textKey == "additional" then
        return "none"
    end

    if barType == BAR_PRIMARY or barType == BAR_HEALTH then
        return "currentMax"
    end

    local powerTypes = (Enum and Enum.PowerType) or {}
    if powerType == "SOUL_FRAGMENTS"
        or powerType == powerTypes.ComboPoints
        or powerType == powerTypes.HolyPower
        or powerType == powerTypes.Chi
        or powerType == powerTypes.ArcaneCharges
        or powerType == powerTypes.Essence
        or powerType == powerTypes.Runes
        or powerType == powerTypes.SoulShards
    then
        return "current"
    end

    return "currentMax"
end

getConfig = function(barType)
    barType = normalizeBarType(barType)
    local config = getDB(barType)
    if not config then
        local fallback = {}
        for key, value in pairs(DEFAULT_COMMON) do
            if type(value) == "table" then
                local copy = {}
                for k2, v2 in pairs(value) do copy[k2] = v2 end
                fallback[key] = copy
            else
                fallback[key] = value
            end
        end
        fallback.enabled = DEFAULTS[barType].enabled
        fallback.useClassColor = DEFAULTS[barType].useClassColor == true
        if DEFAULTS[barType].foregroundColor ~= nil then
            fallback.foregroundColor = DEFAULTS[barType].foregroundColor
        end
        normalizeTextConfig(fallback)
        normalizeSeparatorsConfig(fallback)
        normalizeAbsorbConfig(fallback, barType)
        return fallback
    end

    config.enabled = config.enabled == true
    config.showPrediction = config.showPrediction ~= false
    config.matchAnchorWidth = config.matchAnchorWidth == true
    config.width = config.width or DEFAULT_COMMON.width
    config.height = config.height or DEFAULT_COMMON.height
    if config.foregroundColor == nil and DEFAULTS[barType].foregroundColor ~= nil then
        config.foregroundColor = DEFAULTS[barType].foregroundColor
    end
    config.backgroundColor = config.backgroundColor or DEFAULT_COMMON.backgroundColor
    config.borderWidth = config.borderWidth ~= nil and config.borderWidth or DEFAULT_COMMON.borderWidth
    config.borderColor = config.borderColor or DEFAULT_COMMON.borderColor
    if config.useClassColor == nil then
        config.useClassColor = DEFAULTS[barType].useClassColor == true
    else
        config.useClassColor = config.useClassColor == true
    end
    config.visibilityMode = config.visibilityMode or DEFAULT_COMMON.visibilityMode
    config.texture = config.texture or DEFAULT_COMMON.texture
    config.anchor = config.anchor or DEFAULT_COMMON.anchor
    config.frameStrata = config.frameStrata or DEFAULT_COMMON.frameStrata
    config.reverseFill = config.reverseFill == true
    normalizeSeparatorsConfig(config)
    normalizeTextConfig(config)
    normalizeAbsorbConfig(config, barType)

    return config
end

local function isEnabled(barType)
    local config = getConfig(barType)
    return config.enabled == true
end

local function isAnyEnabled()
    return isEnabled(BAR_PRIMARY) or isEnabled(BAR_SECONDARY) or isEnabled(BAR_HEALTH)
end

local function setEnabled(enabled, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].enabled = enabled == true
end

local function setLabelFormat(format, barType)
    local textConfig = getTextConfig(barType, "main")
    textConfig.labelFormat = format
end

local function setTextValue(barType, textKey, key, value)
    local textConfig = getTextConfig(barType, textKey)
    textConfig[key] = value
end

local function setMatchAnchorWidth(match, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].matchAnchorWidth = match == true
end

local function setSize(width, height, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].width = width
    db[key].height = height
end

local function setForegroundColor(r, g, b, a, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].foregroundColor = { r, g, b, a or 1 }
end

local function setBackgroundColor(r, g, b, a, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].backgroundColor = { r, g, b, a or 0.8 }
end

local function setAnchor(anchor, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].anchor = anchor
end

local function setFrameStrata(strata, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].frameStrata = strata
end

local function setBorderWidth(width, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].borderWidth = width
end

local function setBorderColor(r, g, b, a, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].borderColor = { r, g, b, a or 1 }
end

local function setUseClassColor(use, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].useClassColor = use == true
end

local function setVisibilityMode(mode, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].visibilityMode = mode
end

local function setTexture(texture, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].texture = texture
end

local function setShowPrediction(show, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].showPrediction = show == true
end

local function setAbsorbConfigValue(barType, key, value)
    local db = KCDM.DB.Get()
    if not db then return end
    local dbKey = getBarDBKey(barType)
    db[dbKey] = db[dbKey] or {}
    db[dbKey].absorb = type(db[dbKey].absorb) == "table" and db[dbKey].absorb or {}
    db[dbKey].absorb[key] = value
end

function UI.ResourceBar.GetConfig(barType)
    return getConfig(barType)
end

function UI.ResourceBar.GetPrimaryConfig()
    return getConfig(BAR_PRIMARY)
end

function UI.ResourceBar.GetSecondaryConfig()
    return getConfig(BAR_SECONDARY)
end

function UI.ResourceBar.GetHealthConfig()
    return getConfig(BAR_HEALTH)
end

function UI.ResourceBar.IsEnabled(barType)
    return isEnabled(barType)
end

function UI.ResourceBar.IsAnyEnabled()
    return isAnyEnabled()
end

function UI.ResourceBar.GetBarDBKey(barType)
    return getBarDBKey(barType)
end

function UI.ResourceBar.NormalizeBarType(barType)
    return normalizeBarType(barType)
end

function UI.ResourceBar.SetEnabled(enabled, barType)
    setEnabled(enabled, barType)
end

function UI.ResourceBar.SetBarEnabled(barType, enabled)
    setEnabled(enabled, barType)
end

function UI.ResourceBar.SetLabelFormat(format, barType)
    setLabelFormat(format, barType)
end

function UI.ResourceBar.GetTextConfig(barType, textKey)
    return getTextConfig(barType, textKey)
end

function UI.ResourceBar.SetTextConfigValue(barType, textKey, key, value)
    setTextValue(barType, textKey, key, value)
end

function UI.ResourceBar.GetResolvedLabelFormat(barType, textKey, powerType)
    local textConfig = getTextConfig(barType, textKey)
    return textConfig.labelFormat or getDefaultLabelFormat(barType, textKey, powerType)
end

function UI.ResourceBar.SetMatchAnchorWidth(match, barType)
    setMatchAnchorWidth(match, barType)
end

function UI.ResourceBar.SetConfigSize(width, height, barType)
    setSize(width, height, barType)
end

function UI.ResourceBar.SetConfigForegroundColor(r, g, b, a, barType)
    setForegroundColor(r, g, b, a, barType)
end

function UI.ResourceBar.SetConfigBackgroundColor(r, g, b, a, barType)
    setBackgroundColor(r, g, b, a, barType)
end

function UI.ResourceBar.SetConfigAnchor(anchor, barType)
    setAnchor(anchor, barType)
end

function UI.ResourceBar.SetConfigFrameStrata(strata, barType)
    setFrameStrata(strata, barType)
end

function UI.ResourceBar.SetConfigBorderWidth(width, barType)
    setBorderWidth(width, barType)
end

function UI.ResourceBar.SetConfigBorderColor(r, g, b, a, barType)
    setBorderColor(r, g, b, a, barType)
end

function UI.ResourceBar.SetConfigUseClassColor(use, barType)
    setUseClassColor(use, barType)
end

function UI.ResourceBar.SetConfigVisibilityMode(mode, barType)
    setVisibilityMode(mode, barType)
end

function UI.ResourceBar.SetConfigTexture(texture, barType)
    setTexture(texture, barType)
end

function UI.ResourceBar.SetConfigShowPrediction(show, barType)
    setShowPrediction(show, barType)
end

function UI.ResourceBar.SetAbsorbConfigValue(barType, key, value)
    setAbsorbConfigValue(barType, key, value)
end

local function setReverseFill(reverseFill, barType)
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].reverseFill = reverseFill == true
end

local function setSeparatorMode(mode, barType)
    if not VALID_SEPARATOR_MODES[mode] then
        mode = "none"
    end
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].separators = type(db[key].separators) == "table" and db[key].separators or {}
    db[key].separators.mode = mode
end

local function setSeparatorStep(step, barType)
    if type(step) ~= "number" or step <= 0 then return end
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].separators = type(db[key].separators) == "table" and db[key].separators or {}
    db[key].separators.step = step
end

local function setSeparatorValues(values, barType)
    if type(values) ~= "table" then return end
    local db = KCDM.DB.Get()
    if not db then return end
    local key = getBarDBKey(barType)
    db[key] = db[key] or {}
    db[key].separators = type(db[key].separators) == "table" and db[key].separators or {}
    local copy = {}
    for i, v in ipairs(values) do copy[i] = v end
    db[key].separators.values = copy
end

local function setTextTemplate(barType, textKey, template)
    local textConfig = getTextConfig(barType, textKey)
    if textConfig then
        textConfig.template = template
    end
end

function UI.ResourceBar.SetConfigReverseFill(reverseFill, barType)
    setReverseFill(reverseFill, barType)
end

function UI.ResourceBar.SetConfigSeparatorMode(mode, barType)
    setSeparatorMode(mode, barType)
end

function UI.ResourceBar.SetConfigSeparatorStep(step, barType)
    setSeparatorStep(step, barType)
end

function UI.ResourceBar.SetConfigSeparatorValues(values, barType)
    setSeparatorValues(values, barType)
end

function UI.ResourceBar.SetTextTemplate(barType, textKey, template)
    setTextTemplate(barType, textKey, template)
end
