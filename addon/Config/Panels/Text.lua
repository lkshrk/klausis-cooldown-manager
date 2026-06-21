local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local getGlobalTextConfig

local function buildTextOptionDefs(getValue, setValue, getColorChannel, setColor, positionDefaults)
    return {
        {
            key = "fontRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_FONT"),
                    values = function()
                        return internal.GetFontValues(getValue("fontFace", "Fonts\\FRIZQT__.TTF"))
                    end,
                    get = function()
                        return internal.GetFontChoice(getValue("fontFace", "Fonts\\FRIZQT__.TTF"))
                    end,
                    set = function(value)
                        setValue("fontFace", value, "Fonts\\FRIZQT__.TTF")
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_STYLE"),
                    values = internal.GetFontStyleValues,
                    get = function()
                        return getValue("fontFlags", "OUTLINE")
                    end,
                    set = function(value)
                        setValue("fontFlags", value, "OUTLINE")
                    end,
                },
            },
        },
        {
            key = "scaleRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "ColorPicker",
                    width = 0.25,
                    itemWidth = 0.72,
                    label = internal.t("CONFIG_TEXT_COLOR"),
                    hasAlpha = true,
                    get = function()
                        return getColorChannel("r"), getColorChannel("g"), getColorChannel("b"), getColorChannel("a")
                    end,
                    set = function(r, g, b, a)
                        setColor(r, g, b, a)
                    end,
                },
                {
                    type = "CheckBox",
                    width = 0.25,
                    alignY = "center",
                    alignX = "center",
                    itemWidth = 0.8,
                    label = internal.t("CONFIG_SCALE_WITH_ICON"),
                    get = function()
                        return getValue("scaleWithIcon", true) == true
                    end,
                    set = function(value)
                        setValue("scaleWithIcon", value, true)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.50,
                    alignY = "center",
                    alignX = "center",
                    itemWidth = 0.9,
                    label = internal.t("CONFIG_TEXT_SIZE"),
                    min = 8,
                    max = 32,
                    step = 1,
                    disabled = function()
                        return getValue("scaleWithIcon", true) == true
                    end,
                    get = function()
                        return getValue("fontSize", 14)
                    end,
                    set = function(value)
                        if getValue("scaleWithIcon", true) ~= true then
                            setValue("fontSize", value, 14)
                        end
                    end,
                },
            },
        },
        {
            key = "anchorRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_POINT"),
                    values = internal.GetAnchorPointValues,
                    get = function()
                        return getValue("point", positionDefaults.point)
                    end,
                    set = function(value)
                        setValue("point", value, positionDefaults.point)
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_RELATIVE_POINT"),
                    values = internal.GetAnchorPointValues,
                    get = function()
                        return getValue("relativePoint", positionDefaults.relativePoint)
                    end,
                    set = function(value)
                        setValue("relativePoint", value, positionDefaults.relativePoint)
                    end,
                },
            },
        },
        {
            key = "offsetRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Slider",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_OFFSET_X"),
                    min = -200,
                    max = 200,
                    step = 1,
                    get = function()
                        return getValue("offsetX", positionDefaults.offsetX)
                    end,
                    set = function(value)
                        setValue("offsetX", value, positionDefaults.offsetX)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_OFFSET_Y"),
                    min = -200,
                    max = 200,
                    step = 1,
                    get = function()
                        return getValue("offsetY", positionDefaults.offsetY)
                    end,
                    set = function(value)
                        setValue("offsetY", value, positionDefaults.offsetY)
                    end,
                },
            },
        },
        {
            key = "fontSize",
            name = internal.t("CONFIG_TEXT_SIZE"),
            type = "range",
            hidden = true,
            min = 8,
            max = 32,
            step = 1,
            get = function()
                return getValue("fontSize", 14)
            end,
            set = function(_, value)
                setValue("fontSize", value, 14)
            end,
        },
    }
end

function internal.GetTextOptionDefs(textKey)
    local positionDefaults = textKey == "altText"
        and { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", offsetX = 0, offsetY = 0 }
        or { point = "CENTER", relativePoint = "CENTER", offsetX = 0, offsetY = 0 }

    local function getGroupTextConfig(groupIndex)
        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
        local textRoot = group and type(group.text) == "table" and group.text or nil
        local textConfig = textRoot and textRoot[textKey] or nil
        if type(textConfig) ~= "table" then
            return
        end
        return textConfig
    end

    local function getEffectiveTextValue(field, fallbackDefault)
        local groupIndex = internal.GetSelectedGroupIndex()
        if KCDM.DB and KCDM.DB.Config.GetEffective then
            return KCDM.DB.Config.GetEffective(groupIndex, "text", textKey, field, fallbackDefault)
        end

        local textConfig = getGroupTextConfig(groupIndex)
        if textConfig and textConfig[field] ~= nil then
            return textConfig[field]
        end

        local globalTextConfig = getGlobalTextConfig(textKey)
        if globalTextConfig[field] ~= nil then
            return globalTextConfig[field]
        end

        return fallbackDefault
    end

    local function getEffectiveTextColorChannel(channel)
        local groupIndex = internal.GetSelectedGroupIndex()
        local textConfig = getGroupTextConfig(groupIndex)
        local textColor = textConfig and type(textConfig.color) == "table" and textConfig.color or nil
        if textColor and textColor[channel] ~= nil then
            return textColor[channel]
        end

        local globalTextConfig = getGlobalTextConfig(textKey)
        local globalColor = type(globalTextConfig.color) == "table" and globalTextConfig.color or {}
        if globalColor[channel] ~= nil then
            return globalColor[channel]
        end

        return 1
    end

    local function setTextValue(field, value, fallbackDefault)
        local groupIndex = internal.GetSelectedGroupIndex()
        local globalTextConfig = getGlobalTextConfig(textKey)
        local globalValue = globalTextConfig[field]
        if globalValue == nil then
            globalValue = fallbackDefault
        end

        if KCDM.DB and KCDM.DB.Config.SetValue then
            if KCDM.DB.Config.SetValue(groupIndex, "text", value, textKey, field, globalValue) then
                internal.RequestRefresh()
            end
            return
        end

        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
        if not group then
            return
        end

        group.text = type(group.text) == "table" and group.text or {}
        group.text[textKey] = type(group.text[textKey]) == "table" and group.text[textKey] or {}

        if value == globalValue then
            group.text[textKey][field] = nil
        else
            group.text[textKey][field] = value
        end

        if next(group.text[textKey]) == nil then
            group.text[textKey] = nil
        end
        if next(group.text) == nil then
            group.text = nil
        end

        internal.RequestRefresh()
    end

    local function setTextColor(r, g, b, a)
        local groupIndex = internal.GetSelectedGroupIndex()
        local globalTextConfig = getGlobalTextConfig(textKey)
        local globalColor = type(globalTextConfig.color) == "table"
            and globalTextConfig.color
            or { r = 1, g = 1, b = 1, a = 1 }

        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
        if not group then
            return
        end

        group.text = type(group.text) == "table" and group.text or {}
        group.text[textKey] = type(group.text[textKey]) == "table" and group.text[textKey] or {}
        local textConfig = group.text[textKey]
        textConfig.color = type(textConfig.color) == "table" and textConfig.color or {}

        textConfig.color.r = (r == (globalColor.r or 1)) and nil or r
        textConfig.color.g = (g == (globalColor.g or 1)) and nil or g
        textConfig.color.b = (b == (globalColor.b or 1)) and nil or b
        textConfig.color.a = (a == (globalColor.a or 1)) and nil or a

        if next(textConfig.color) == nil then
            textConfig.color = nil
        end
        if next(textConfig) == nil then
            group.text[textKey] = nil
        end
        if next(group.text) == nil then
            group.text = nil
        end

        internal.RequestRefresh()
    end

    return buildTextOptionDefs(
        getEffectiveTextValue,
        setTextValue,
        getEffectiveTextColorChannel,
        setTextColor,
        positionDefaults
    )
end

getGlobalTextConfig = function(textKey)
    local config = internal.GetDB().config or {}
    config.text = type(config.text) == "table" and config.text or {}
    config.text[textKey] = type(config.text[textKey]) == "table" and config.text[textKey] or {}

    local textConfig = config.text[textKey]
    local defaults = textKey == "altText"
        and { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", offsetX = 0, offsetY = 0 }
        or { point = "CENTER", relativePoint = "CENTER", offsetX = 0, offsetY = 0 }

    textConfig.fontFace = textConfig.fontFace or "Fonts\\FRIZQT__.TTF"
    textConfig.fontSize = textConfig.fontSize or 14
    textConfig.fontFlags = textConfig.fontFlags or "OUTLINE"
    if textConfig.scaleWithIcon == nil then
        textConfig.scaleWithIcon = true
    end
    textConfig.color = type(textConfig.color) == "table" and textConfig.color or {}
    textConfig.color.r = textConfig.color.r ~= nil and textConfig.color.r or 1
    textConfig.color.g = textConfig.color.g ~= nil and textConfig.color.g or 1
    textConfig.color.b = textConfig.color.b ~= nil and textConfig.color.b or 1
    textConfig.color.a = textConfig.color.a ~= nil and textConfig.color.a or 1
    textConfig.point = textConfig.point or defaults.point
    textConfig.relativePoint = textConfig.relativePoint or defaults.relativePoint
    textConfig.offsetX = textConfig.offsetX or defaults.offsetX
    textConfig.offsetY = textConfig.offsetY or defaults.offsetY

    return textConfig
end

function internal.GetGeneralTextOptionDefs(textKey)
    local positionDefaults = textKey == "altText"
        and { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", offsetX = 0, offsetY = 0 }
        or { point = "CENTER", relativePoint = "CENTER", offsetX = 0, offsetY = 0 }

    local function getValue(field, fallbackDefault)
        local value = getGlobalTextConfig(textKey)[field]
        if value ~= nil then
            return value
        end
        return fallbackDefault
    end

    local function setValue(field, value)
        local textConfig = getGlobalTextConfig(textKey)
        textConfig[field] = value
        internal.RequestRefresh()
    end

    local function getColorChannel(channel)
        local color = getGlobalTextConfig(textKey).color or {}
        return color[channel] or 1
    end

    local function setColor(r, g, b, a)
        local textConfig = getGlobalTextConfig(textKey)
        textConfig.color = { r = r, g = g, b = b, a = a }
        internal.RequestRefresh()
    end

    return buildTextOptionDefs(getValue, setValue, getColorChannel, setColor, positionDefaults)
end

Config._internal = internal
KCDM.Config = Config
