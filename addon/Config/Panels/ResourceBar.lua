local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local DB_KEY_PRIMARY = "primaryResourceBar"
local DB_KEY_SECONDARY = "secondaryResourceBar"
local DB_KEY_HEALTH = "healthBar"

local DB_KEY_TO_BAR_TYPE = {
    [DB_KEY_PRIMARY] = "primary",
    [DB_KEY_SECONDARY] = "secondary",
    [DB_KEY_HEALTH] = "health",
}


local function getBarConfig(dbKey)
    local db = KCDM.DB.Get()
    if not db then return {} end
    db[dbKey] = db[dbKey] or {}
    db[dbKey].text = type(db[dbKey].text) == "table" and db[dbKey].text or {}
    db[dbKey].text.main = type(db[dbKey].text.main) == "table" and db[dbKey].text.main or {}
    db[dbKey].text.additional = type(db[dbKey].text.additional) == "table" and db[dbKey].text.additional or {}
    return db[dbKey]
end

local function setBarValue(dbKey, key, value)
    local db = KCDM.DB.Get()
    if not db then return end
    db[dbKey] = db[dbKey] or {}
    db[dbKey][key] = value
    if KCDM.UI.ResourceBar then
        KCDM.UI.ResourceBar.Refresh()
    end
end

local function getBarType(dbKey)
    return DB_KEY_TO_BAR_TYPE[dbKey] or "secondary"
end

local function getResolvedLabelFormatForConfig(dbKey, textSubKey, defaultLabelFormat)
    local barType = getBarType(dbKey)
    local resourceBar = KCDM.UI and KCDM.UI.ResourceBar or nil
    if resourceBar and resourceBar.GetResolvedLabelFormat and resourceBar.DetectPowerForBar then
        return resourceBar.GetResolvedLabelFormat(barType, textSubKey, resourceBar.DetectPowerForBar(barType))
    end
    return defaultLabelFormat
end

local function applyBarAnchor(dbKey, anchor)
    if not KCDM.UI.ResourceBar then return end
    local barType = getBarType(dbKey)
    if KCDM.UI.ResourceBar.SetConfigAnchor then
        KCDM.UI.ResourceBar.SetConfigAnchor(anchor, barType)
    end
    if KCDM.UI.ResourceBar.SetFrameAnchorForBar then
        KCDM.UI.ResourceBar.SetFrameAnchorForBar(barType, anchor)
    end
end

local function getAnchorParentWidth(dbKey)
    local config = getBarConfig(dbKey)
    local anchor = config.anchor or {}
    local parentKey = anchor.parentKey or "SCREEN_CENTER"

    if parentKey == "SCREEN_CENTER" then
        return UIParent and UIParent:GetWidth() or 200
    end

    local frameName = parentKey:match("^FRAME:(.+)$")
    if frameName then
        local frame = _G[frameName]
        if frame and type(frame.GetWidth) == "function" then
            local width = frame:GetWidth()
            if width and width > 0 then
                return math.floor(width + 0.5)
            end
        end
    end

    return config.width or 200
end

local function getLabelFormatValues()
    return {
        current = internal.t("CONFIG_LABEL_CURRENT"),
        currentMax = internal.t("CONFIG_LABEL_CURRENT_MAX"),
        missing = internal.t("CONFIG_LABEL_MISSING"),
        percentage = internal.t("CONFIG_LABEL_PERCENTAGE"),
        none = internal.t("CONFIG_EFFECT_NONE"),
    }
end

local function getLayoutOptionDefs(dbKey, _sizeRowRegistryKey)
    return {
        {
            key = "anchorFrom",
            name = internal.t("CONFIG_ANCHOR_FROM"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = internal.GetAnchorPointValues,
            get = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                return anchor.point or "CENTER"
            end,
            set = function(_, value)
                local config = getBarConfig(dbKey)
                config.anchor = config.anchor or {}
                config.anchor.point = value
                applyBarAnchor(dbKey, config.anchor)
                internal.RequestRefresh()
            end,
        },
        {
            key = "anchorParent",
            name = internal.t("CONFIG_ANCHOR_PARENT"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                local vals, _ = internal.BuildAnchorParentValues(anchor.parentKey, nil)
                return vals
            end,
            sorting = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                local _, sortKeys = internal.BuildAnchorParentValues(anchor.parentKey, nil)
                return sortKeys
            end,
            get = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                return anchor.parentKey or "SCREEN_CENTER"
            end,
            set = function(_, value)
                local config = getBarConfig(dbKey)
                config.anchor = config.anchor or {}
                config.anchor.parentKey = value
                config.anchor.offsetX = 0
                config.anchor.offsetY = 0
                if value == "SCREEN_CENTER" then
                    config.anchor.relativeTo = "UIParent"
                else
                    config.anchor.relativeTo = value:gsub("^FRAME:", "")
                end
                applyBarAnchor(dbKey, config.anchor)
                internal.RequestRefresh()
            end,
        },
        {
            key = "anchorTo",
            name = internal.t("CONFIG_ANCHOR_TO"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = internal.GetAnchorPointValues,
            get = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                return anchor.relativePoint or "CENTER"
            end,
            set = function(_, value)
                local config = getBarConfig(dbKey)
                config.anchor = config.anchor or {}
                config.anchor.relativePoint = value
                applyBarAnchor(dbKey, config.anchor)
                internal.RequestRefresh()
            end,
        },
        {
            key = "offsetX",
            name = internal.t("CONFIG_OFFSET_X"),
            type = "range",
            width = "relative",
            relWidth = 0.5,
            min = -2000,
            max = 2000,
            step = 1,
            get = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                return anchor.offsetX or 0
            end,
            set = function(_, value)
                local config = getBarConfig(dbKey)
                config.anchor = config.anchor or {}
                config.anchor.offsetX = value
                applyBarAnchor(dbKey, config.anchor)
                internal.RequestRefresh()
            end,
        },
        {
            key = "offsetY",
            name = internal.t("CONFIG_OFFSET_Y"),
            type = "range",
            width = "relative",
            relWidth = 0.5,
            min = -2000,
            max = 2000,
            step = 1,
            get = function()
                local config = getBarConfig(dbKey)
                local anchor = config.anchor or {}
                return anchor.offsetY or 0
            end,
            set = function(_, value)
                local config = getBarConfig(dbKey)
                config.anchor = config.anchor or {}
                config.anchor.offsetY = value
                applyBarAnchor(dbKey, config.anchor)
                internal.RequestRefresh()
            end,
        },
        {
            key = "strataAndResetRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_FRAME_STRATA"),
                    values = {
                        BACKGROUND = internal.t("CONFIG_FRAME_STRATA_BACKGROUND"),
                        LOW = internal.t("CONFIG_FRAME_STRATA_LOW"),
                        MEDIUM = internal.t("CONFIG_FRAME_STRATA_MEDIUM"),
                        HIGH = internal.t("CONFIG_FRAME_STRATA_HIGH"),
                        DIALOG = internal.t("CONFIG_FRAME_STRATA_DIALOG"),
                        FULLSCREEN = internal.t("CONFIG_FRAME_STRATA_FULLSCREEN"),
                        FULLSCREEN_DIALOG = internal.t("CONFIG_FRAME_STRATA_FULLSCREEN_DIALOG"),
                        TOOLTIP = internal.t("CONFIG_FRAME_STRATA_TOOLTIP"),
                    },
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.frameStrata or "MEDIUM"
                    end,
                    set = function(value)
                        setBarValue(dbKey, "frameStrata", value)
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Button",
                    width = 0.50,
                    alignY = "bottom",
                    alignX = "right",
                    text = internal.t("CONFIG_RESET_POSITION"),
                    confirm = true,
                    confirmText = internal.t("CONFIG_RESET_POSITION_CONFIRM"),
                    onClick = function()
                        local config = getBarConfig(dbKey)
                        config.anchor = {
                            point = "CENTER",
                            parentKey = "SCREEN_CENTER",
                            relativeTo = "UIParent",
                            relativePoint = "CENTER",
                            offsetX = 0,
                            offsetY = -50,
                        }
                        applyBarAnchor(dbKey, config.anchor)
                        internal.RequestRefresh()
                        internal.ShowFeedback(internal.t("CONFIG_POSITION_RESET"))
                    end,
                },
            },
        },
    }
end

local function getDisplayOptionDefs(dbKey, sizeRowRegistryKey)
    return {
        {
            key = "visibilityRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_VISIBILITY_MODE"),
                    values = {
                        always = internal.t("CONFIG_VIS_ALWAYS"),
                        active = internal.t("CONFIG_VIS_ACTIVE"),
                        withTarget = internal.t("CONFIG_VIS_WITH_TARGET"),
                        inCombat = internal.t("CONFIG_VIS_IN_COMBAT"),
                        never = internal.t("CONFIG_VIS_NEVER"),
                    },
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.visibilityMode or "always"
                    end,
                    set = function(value)
                        setBarValue(dbKey, "visibilityMode", value)
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXTURE"),
                    values = function()
                        return internal.GetStatusBarTextureValues(getBarConfig(dbKey).texture)
                    end,
                    get = function()
                        local config = getBarConfig(dbKey)
                        return internal.GetStatusBarTextureChoice(config.texture)
                    end,
                    set = function(value)
                        setBarValue(dbKey, "texture", value)
                        internal.RequestRefresh()
                    end,
                },
            },
        },
        {
            key = "matchWidthRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    alignY = "center",
                    label = internal.t("CONFIG_MATCH_ANCHOR_WIDTH"),
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.matchAnchorWidth == true
                    end,
                    set = function(value)
                        setBarValue(dbKey, "matchAnchorWidth", value)
                        internal.RefreshRowWidget(sizeRowRegistryKey)
                    end,
                },
            },
        },
        {
            key = "sizeRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                _registryKey = sizeRowRegistryKey,
                {
                    type = "Slider",
                    width = 0.5,
                    label = internal.t("CONFIG_WIDTH"),
                    min = 50,
                    max = 400,
                    step = 10,
                    disabled = function()
                        local config = getBarConfig(dbKey)
                        return config.matchAnchorWidth == true
                    end,
                    get = function()
                        local config = getBarConfig(dbKey)
                        if config.matchAnchorWidth then
                            return getAnchorParentWidth(dbKey)
                        end
                        return config.width or 200
                    end,
                    set = function(value)
                        setBarValue(dbKey, "width", value)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.5,
                    label = internal.t("CONFIG_HEIGHT"),
                    min = 10,
                    max = 50,
                    step = 2,
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.height or 20
                    end,
                    set = function(value)
                        setBarValue(dbKey, "height", value)
                    end,
                },
            },
        },
        {
            key = "borderAndColorsRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Slider",
                    width = 0.5,
                    label = internal.t("CONFIG_BORDER_WIDTH"),
                    min = 0,
                    max = 10,
                    step = 1,
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.borderWidth or 1
                    end,
                    set = function(value)
                        setBarValue(dbKey, "borderWidth", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.25,
                    label = internal.t("CONFIG_BORDER_COLOR"),
                    hasAlpha = true,
                    disabled = function()
                        local config = getBarConfig(dbKey)
                        return (config.borderWidth or 1) == 0
                    end,
                    get = function()
                        local config = getBarConfig(dbKey)
                        local color = config.borderColor or { 0, 0, 0, 1 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setBarValue(dbKey, "borderColor", { r, g, b, a })
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.25,
                    label = internal.t("CONFIG_BACKGROUND_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local config = getBarConfig(dbKey)
                        local color = config.backgroundColor or { 0.1, 0.1, 0.1, 0.8 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setBarValue(dbKey, "backgroundColor", { r, g, b, a })
                    end,
                },
            },
        },
        {
            key = "barColorRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    width = 0.5,
                    alignY = "center",
                    label = internal.t("CONFIG_USE_CLASS_COLOR"),
                    get = function()
                        local config = getBarConfig(dbKey)
                        return config.useClassColor == true
                    end,
                    set = function(value)
                        setBarValue(dbKey, "useClassColor", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.5,
                    label = internal.t("CONFIG_FOREGROUND_COLOR"),
                    hasAlpha = true,
                    disabled = function()
                        local config = getBarConfig(dbKey)
                        return config.useClassColor == true
                    end,
                    get = function()
                        local config = getBarConfig(dbKey)
                        local color = config.foregroundColor or { 0.6, 0.2, 0.9, 1.0 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setBarValue(dbKey, "foregroundColor", { r, g, b, a })
                    end,
                },
            },
        },
    }
end

local function getTextOptionDefs(dbKey, textSubKey, defaultLabelFormat)
    local function getTextConfig()
        local config = getBarConfig(dbKey)
        config.text = config.text or {}
        config.text[textSubKey] = config.text[textSubKey] or {}
        return config.text[textSubKey]
    end

    local function setTextValue(key, value)
        local tc = getTextConfig()
        tc[key] = value
        if KCDM.UI.ResourceBar then
            KCDM.UI.ResourceBar.Refresh()
        end
    end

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
                        local tc = getTextConfig()
                        return internal.GetFontValues(tc.fontFace or "Fonts\\FRIZQT__.TTF")
                    end,
                    get = function()
                        local tc = getTextConfig()
                        return internal.GetFontChoice(tc.fontFace or "Fonts\\FRIZQT__.TTF")
                    end,
                    set = function(value)
                        setTextValue("fontFace", value)
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_STYLE"),
                    values = internal.GetFontStyleValues,
                    get = function()
                        local tc = getTextConfig()
                        return tc.fontFlags or "OUTLINE"
                    end,
                    set = function(value)
                        setTextValue("fontFlags", value)
                    end,
                },
            },
        },
        {
            key = "settingsRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_LABEL_FORMAT"),
                    values = getLabelFormatValues,
                    get = function()
                        local tc = getTextConfig()
                        return tc.labelFormat or getResolvedLabelFormatForConfig(dbKey, textSubKey, defaultLabelFormat)
                    end,
                    set = function(value)
                        setTextValue("labelFormat", value)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.33,
                    alignY = "center",
                    label = internal.t("CONFIG_TEXT_SIZE"),
                    min = 8,
                    max = 32,
                    step = 1,
                    get = function()
                        local tc = getTextConfig()
                        return tc.fontSize or 12
                    end,
                    set = function(value)
                        setTextValue("fontSize", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.17,
                    alignX = "right",
                    label = internal.t("CONFIG_TEXT_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local tc = getTextConfig()
                        local color = tc.color or { r = 1, g = 1, b = 1, a = 1 }
                        return color.r or 1, color.g or 1, color.b or 1, color.a or 1
                    end,
                    set = function(r, g, b, a)
                        local tc = getTextConfig()
                        tc.color = { r = r, g = g, b = b, a = a }
                        setTextValue("color", tc.color)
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
                        local tc = getTextConfig()
                        return tc.point or "CENTER"
                    end,
                    set = function(value)
                        setTextValue("point", value)
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_RELATIVE_POINT"),
                    values = internal.GetAnchorPointValues,
                    get = function()
                        local tc = getTextConfig()
                        return tc.relativePoint or "CENTER"
                    end,
                    set = function(value)
                        setTextValue("relativePoint", value)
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
                        local tc = getTextConfig()
                        return tc.offsetX or 0
                    end,
                    set = function(value)
                        setTextValue("offsetX", value)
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
                        local tc = getTextConfig()
                        return tc.offsetY or 0
                    end,
                    set = function(value)
                        setTextValue("offsetY", value)
                    end,
                },
            },
        },
    }
end

local function getHealthAbsorbOptionDefs(dbKey)
    local function getAbsorbConfig()
        local config = getBarConfig(dbKey)
        config.absorb = type(config.absorb) == "table" and config.absorb or {}
        return config.absorb
    end

    return {
        {
            key = "directionRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_HEALTH_ABSORB_DIRECTION"),
                    values = function()
                        return {
                            disabled = internal.t("CONFIG_EFFECT_NONE"),
                            left = internal.t("CONFIG_LEFT"),
                            right = internal.t("CONFIG_RIGHT"),
                        }
                    end,
                    get = function()
                        return getAbsorbConfig().mode or "disabled"
                    end,
                    set = function(value)
                        local barType = getBarType(dbKey)
                        if KCDM.UI.ResourceBar and KCDM.UI.ResourceBar.SetAbsorbConfigValue then
                            KCDM.UI.ResourceBar.SetAbsorbConfigValue(barType, "mode", value)
                        else
                            getAbsorbConfig().mode = value
                        end
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_HEALTH_ABSORB_TEXTURE"),
                    values = function()
                        return internal.GetStatusBarTextureValues(getAbsorbConfig().texture)
                    end,
                    get = function()
                        return internal.GetStatusBarTextureChoice(getAbsorbConfig().texture)
                    end,
                    set = function(value)
                        local barType = getBarType(dbKey)
                        if KCDM.UI.ResourceBar and KCDM.UI.ResourceBar.SetAbsorbConfigValue then
                            KCDM.UI.ResourceBar.SetAbsorbConfigValue(barType, "texture", value)
                        else
                            getAbsorbConfig().texture = value
                        end
                        internal.RequestRefresh()
                    end,
                },
            },
        },
        {
            key = "colorRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "ColorPicker",
                    width = 0.50,
                    label = internal.t("CONFIG_HEALTH_ABSORB_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local color = getAbsorbConfig().color or {}
                        return color.r ~= nil and color.r or 1,
                            color.g ~= nil and color.g or 1,
                            color.b ~= nil and color.b or 1,
                            color.a ~= nil and color.a or 0.7
                    end,
                    set = function(r, g, b, a)
                        local barType = getBarType(dbKey)
                        local color = { r = r, g = g, b = b, a = a }
                        if KCDM.UI.ResourceBar and KCDM.UI.ResourceBar.SetAbsorbConfigValue then
                            KCDM.UI.ResourceBar.SetAbsorbConfigValue(barType, "color", color)
                        else
                            getAbsorbConfig().color = color
                        end
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "CheckBox",
                    width = 0.50,
                    alignY = "center",
                    label = internal.t("CONFIG_HEALTH_ABSORB_SHOW_AMOUNT"),
                    get = function()
                        return getAbsorbConfig().showAmount == true
                    end,
                    set = function(value)
                        local barType = getBarType(dbKey)
                        if KCDM.UI.ResourceBar and KCDM.UI.ResourceBar.SetAbsorbConfigValue then
                            KCDM.UI.ResourceBar.SetAbsorbConfigValue(barType, "showAmount", value == true)
                        else
                            getAbsorbConfig().showAmount = value == true
                        end
                        internal.RequestRefresh()
                    end,
                },
            },
        },
    }
end

local function buildSubBarArgs(dbKey, enabledLocaleKey, sizeRowRegistryKey)
    local args = {}
    local isHidden = function()
        return not getBarConfig(dbKey).enabled
    end

    args.enabled = {
        type = "toggle",
        name = internal.t(enabledLocaleKey),
        order = 1,
        width = "full",
        get = function()
            local config = getBarConfig(dbKey)
            return config.enabled == true
        end,
        set = function(_, value)
            setBarValue(dbKey, "enabled", value)
            internal.RequestRefresh()
        end,
    }

    local layoutSection = internal.BuildSection(
        "layout",
        10,
        internal.t("CONFIG_LAYOUT"),
        getLayoutOptionDefs(dbKey, sizeRowRegistryKey),
        false
    )
    for k, v in pairs(layoutSection) do
        v.hidden = isHidden
        args[k] = v
    end

    local appearanceSection = internal.BuildSection(
        "appearance",
        20,
        internal.t("CONFIG_DISPLAY"),
        getDisplayOptionDefs(dbKey, sizeRowRegistryKey),
        true
    )
    for k, v in pairs(appearanceSection) do
        v.hidden = isHidden
        args[k] = v
    end

    local mainTextSection = internal.BuildSection(
        "mainText",
        30,
        internal.t("CONFIG_MAIN_TEXT"),
        getTextOptionDefs(dbKey, "main", "currentMax"),
        true
    )
    for k, v in pairs(mainTextSection) do
        v.hidden = isHidden
        args[k] = v
    end

    local additionalTextSection = internal.BuildSection(
        "additionalText",
        40,
        internal.t("CONFIG_ADDITIONAL_TEXT"),
        getTextOptionDefs(dbKey, "additional", "none"),
        true
    )
    for k, v in pairs(additionalTextSection) do
        v.hidden = isHidden
        args[k] = v
    end

    if dbKey == DB_KEY_HEALTH then
        local absorbSection = internal.BuildSection(
            "healthAbsorb",
            50,
            internal.t("CONFIG_HEALTH_ABSORB"),
            getHealthAbsorbOptionDefs(dbKey),
            true
        )
        for k, v in pairs(absorbSection) do
            v.hidden = isHidden
            args[k] = v
        end
    end

    return args
end

function internal.BuildResourceBarArgs()
    return {
        health = {
            name = internal.t("CONFIG_TAB_RESOURCE_HEALTH"),
            type = "group",
            order = 1,
            args = buildSubBarArgs(DB_KEY_HEALTH, "CONFIG_RESOURCE_HEALTH_ENABLED", "healthBarSizeRow"),
        },
        primary = {
            name = internal.t("CONFIG_TAB_RESOURCE_PRIMARY"),
            type = "group",
            order = 2,
            args = buildSubBarArgs(DB_KEY_PRIMARY, "CONFIG_RESOURCE_PRIMARY_ENABLED", "primaryResourceBarSizeRow"),
        },
        secondary = {
            name = internal.t("CONFIG_TAB_RESOURCE_SECONDARY"),
            type = "group",
            order = 3,
            args = buildSubBarArgs(
                DB_KEY_SECONDARY,
                "CONFIG_RESOURCE_SECONDARY_ENABLED",
                "secondaryResourceBarSizeRow"
            ),
        },
    }
end

Config._internal = internal
KCDM.Config = Config
