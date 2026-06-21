-- Config/Panels/FontUtils.lua — Font value helpers and group text config utilities.
local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local function getUITextInternal()
    local ui = KCDM.UI
    if type(ui) ~= "table" then
        return
    end
    local uiInternal = ui._internal
    if type(uiInternal) ~= "table" then
        return
    end
    return uiInternal
end

function internal.GetFontNameFromStoredValue(value)
    local uiInternal = getUITextInternal()
    if uiInternal and type(uiInternal.GetFontNameFromStoredValue) == "function" then
        return uiInternal.GetFontNameFromStoredValue(value)
    end
    return
end

function internal.GetFontValues(storedValue)
    local uiInternal = getUITextInternal()
    if uiInternal and type(uiInternal.GetFontValues) == "function" then
        return uiInternal.GetFontValues(storedValue)
    end
    return {}
end

function internal.GetFontChoice(storedValue)
    local uiInternal = getUITextInternal()
    if uiInternal and type(uiInternal.GetFontChoice) == "function" then
        return uiInternal.GetFontChoice(storedValue)
    end
    return storedValue
end

function internal.GetFontStyleValues()
    return {
        [""] = internal.t("CONFIG_EFFECT_NONE"),
        OUTLINE = internal.t("CONFIG_FONT_FLAG_OUTLINE"),
        THICKOUTLINE = internal.t("CONFIG_FONT_FLAG_THICK_OUTLINE"),
        MONOCHROME = internal.t("CONFIG_FONT_FLAG_MONOCHROME"),
        ["OUTLINE,MONOCHROME"] = internal.t("CONFIG_FONT_FLAG_OUTLINE_MONOCHROME"),
        ["THICKOUTLINE,MONOCHROME"] = internal.t("CONFIG_FONT_FLAG_THICK_OUTLINE_MONOCHROME"),
    }
end

local function createDefaultTextConfig(point, relativePoint, offsetX, offsetY)
    return {
        fontFace = "Fonts\\FRIZQT__.TTF",
        fontSize = 14,
        fontFlags = "OUTLINE",
        color = { r = 1, g = 1, b = 1, a = 1 },
        point = point,
        relativePoint = relativePoint,
        offsetX = offsetX,
        offsetY = offsetY,
    }
end

function internal.EnsureGroupTextConfig(group, textKey)
    if not group then
        return
    end

    group.text = type(group.text) == "table" and group.text or {}
    local defaults = textKey == "altText"
        and createDefaultTextConfig("BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)
        or createDefaultTextConfig("CENTER", "CENTER", 0, 0)

    group.text[textKey] = type(group.text[textKey]) == "table" and group.text[textKey] or {}
    local textConfig = group.text[textKey]

    textConfig.fontFace = textConfig.fontFace or defaults.fontFace
    textConfig.fontSize = textConfig.fontSize or defaults.fontSize
    textConfig.fontFlags = textConfig.fontFlags or defaults.fontFlags
    if textConfig.scaleWithIcon == nil then
        textConfig.scaleWithIcon = true
    end
    textConfig.color = type(textConfig.color) == "table" and textConfig.color or {}
    textConfig.color.r = textConfig.color.r ~= nil and textConfig.color.r or defaults.color.r
    textConfig.color.g = textConfig.color.g ~= nil and textConfig.color.g or defaults.color.g
    textConfig.color.b = textConfig.color.b ~= nil and textConfig.color.b or defaults.color.b
    textConfig.color.a = textConfig.color.a ~= nil and textConfig.color.a or defaults.color.a
    textConfig.point = textConfig.point or defaults.point
    textConfig.relativePoint = textConfig.relativePoint or defaults.relativePoint
    textConfig.offsetX = textConfig.offsetX or defaults.offsetX
    textConfig.offsetY = textConfig.offsetY or defaults.offsetY

    return textConfig
end

Config._internal = internal
KCDM.Config = Config
