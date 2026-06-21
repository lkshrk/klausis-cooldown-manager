local Config = KCDM.Module("Config")
local internal = Config._internal or {}


local function getCastBarConfig()
    if KCDM.UI and KCDM.UI.CastBar and type(KCDM.UI.CastBar.GetConfig) == "function" then
        return KCDM.UI.CastBar.GetConfig() or {}
    end

    local db = KCDM.DB.Get()
    if not db then return {} end
    db.castBar = db.castBar or {}
    if db.castBar.useClassColor == nil then
        db.castBar.useClassColor = true
    end
    return db.castBar
end

local function setCastBarValue(key, value)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar[key] = value
    if KCDM.UI.CastBar then
        KCDM.UI.CastBar.Refresh()
    end
end

local function setCastBarTextValue(key, value)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.text = db.castBar.text or {}
    db.castBar.text[key] = value
    if KCDM.UI.CastBar then
        KCDM.UI.CastBar.Refresh()
    end
end

local function setCastBarSubTextValue(subKey, key, value)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.text = db.castBar.text or {}
    db.castBar.text[subKey] = db.castBar.text[subKey] or {}
    db.castBar.text[subKey][key] = value
    if KCDM.UI.CastBar then
        KCDM.UI.CastBar.Refresh()
    end
end

local function getCastBarAnchorParentWidth()
    local config = getCastBarConfig()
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

local function getLayoutOptionDefs()
    return {
        {
            key = "anchorFrom",
            name = internal.t("CONFIG_ANCHOR_FROM"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = internal.GetAnchorPointValues,
            get = function()
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                return anchor.point or "CENTER"
            end,
            set = function(_, value)
                local config = getCastBarConfig()
                config.anchor = config.anchor or {}
                config.anchor.point = value
                if KCDM.UI.CastBar then
                    KCDM.UI.CastBar.SetAnchor(config.anchor)
                end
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
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                local vals, _ = internal.BuildAnchorParentValues(anchor.parentKey, nil)
                return vals
            end,
            sorting = function()
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                local _, sortKeys = internal.BuildAnchorParentValues(anchor.parentKey, nil)
                return sortKeys
            end,
            get = function()
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                return anchor.parentKey or "SCREEN_CENTER"
            end,
            set = function(_, value)
                local config = getCastBarConfig()
                config.anchor = config.anchor or {}
                config.anchor.parentKey = value
                config.anchor.offsetX = 0
                config.anchor.offsetY = 0
                if value == "SCREEN_CENTER" then
                    config.anchor.relativeTo = "UIParent"
                else
                    config.anchor.relativeTo = value:gsub("^FRAME:", "")
                end
                if KCDM.UI.CastBar then
                    KCDM.UI.CastBar.SetAnchor(config.anchor)
                end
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
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                return anchor.relativePoint or "CENTER"
            end,
            set = function(_, value)
                local config = getCastBarConfig()
                config.anchor = config.anchor or {}
                config.anchor.relativePoint = value
                if KCDM.UI.CastBar then
                    KCDM.UI.CastBar.SetAnchor(config.anchor)
                end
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
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                return anchor.offsetX or 0
            end,
            set = function(_, value)
                local config = getCastBarConfig()
                config.anchor = config.anchor or {}
                config.anchor.offsetX = value
                if KCDM.UI.CastBar then
                    KCDM.UI.CastBar.SetAnchor(config.anchor)
                end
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
                local config = getCastBarConfig()
                local anchor = config.anchor or {}
                return anchor.offsetY or 0
            end,
            set = function(_, value)
                local config = getCastBarConfig()
                config.anchor = config.anchor or {}
                config.anchor.offsetY = value
                if KCDM.UI.CastBar then
                    KCDM.UI.CastBar.SetAnchor(config.anchor)
                end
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
                        local config = getCastBarConfig()
                        return config.frameStrata or "MEDIUM"
                    end,
                    set = function(value)
                        setCastBarValue("frameStrata", value)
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
                        local config = getCastBarConfig()
                        config.anchor = {
                            point = "CENTER",
                            parentKey = "SCREEN_CENTER",
                            relativeTo = "UIParent",
                            relativePoint = "CENTER",
                            offsetX = 0,
                            offsetY = -100,
                        }
                        if KCDM.UI.CastBar then
                            KCDM.UI.CastBar.SetAnchor(config.anchor)
                        end
                        internal.RequestRefresh()
                        internal.ShowFeedback(internal.t("CONFIG_POSITION_RESET"))
                    end,
                },
            },
        },
    }
end

local function getDisplayOptionDefs()
    return {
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
                        local config = getCastBarConfig()
                        return config.matchAnchorWidth == true
                    end,
                    set = function(value)
                        setCastBarValue("matchAnchorWidth", value)
                        internal.RefreshRowWidget("castBarSizeRow")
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
                _registryKey = "castBarSizeRow",
                {
                    type = "Slider",
                    width = 0.5,
                    label = internal.t("CONFIG_WIDTH"),
                    min = 50,
                    max = 400,
                    step = 10,
                    disabled = function()
                        local config = getCastBarConfig()
                        return config.matchAnchorWidth == true
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        if config.matchAnchorWidth then
                            return getCastBarAnchorParentWidth()
                        end
                        return config.width or 200
                    end,
                    set = function(value)
                        setCastBarValue("width", value)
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
                        local config = getCastBarConfig()
                        return config.height or 30
                    end,
                    set = function(value)
                        setCastBarValue("height", value)
                    end,
                },
            },
        },
        {
            key = "displayOptionsRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    width = 0.333,
                    alignY = "center",
                    label = internal.t("CONFIG_CAST_BAR_SHOW_ICON"),
                    get = function()
                        local config = getCastBarConfig()
                        return config.showIcon ~= false
                    end,
                    set = function(value)
                        setCastBarValue("showIcon", value)
                    end,
                },
                {
                    type = "CheckBox",
                    width = 0.333,
                    alignY = "center",
                    alignX = "center",
                    label = internal.t("CONFIG_CAST_BAR_SHOW_SPELL_NAME"),
                    get = function()
                        local config = getCastBarConfig()
                        return config.showSpellName ~= false
                    end,
                    set = function(value)
                        setCastBarValue("showSpellName", value)
                    end,
                },
                {
                    type = "CheckBox",
                    width = 0.334,
                    alignY = "center",
                    alignX = "right",
                    label = internal.t("CONFIG_CAST_BAR_SHOW_CAST_TIME"),
                    get = function()
                        local config = getCastBarConfig()
                        return config.showCastTime ~= false
                    end,
                    set = function(value)
                        setCastBarValue("showCastTime", value)
                    end,
                },
            },
        },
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
                        onCast = internal.t("CONFIG_VIS_ON_CAST"),
                    },
                    get = function()
                        local config = getCastBarConfig()
                        return config.visibilityMode or "always"
                    end,
                    set = function(value)
                        setCastBarValue("visibilityMode", value)
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXTURE"),
                    values = function()
                        return internal.GetStatusBarTextureValues(getCastBarConfig().texture)
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        return internal.GetStatusBarTextureChoice(config.texture)
                    end,
                    set = function(value)
                        setCastBarValue("texture", value)
                        internal.RequestRefresh()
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
                        local config = getCastBarConfig()
                        return config.borderWidth or 1
                    end,
                    set = function(value)
                        setCastBarValue("borderWidth", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.25,
                    label = internal.t("CONFIG_BORDER_COLOR"),
                    hasAlpha = true,
                    disabled = function()
                        local config = getCastBarConfig()
                        return (config.borderWidth or 1) == 0
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        local color = config.borderColor or { 0, 0, 0, 1 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setCastBarValue("borderColor", { r, g, b, a })
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.25,
                    label = internal.t("CONFIG_BACKGROUND_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local config = getCastBarConfig()
                        local color = config.backgroundColor or { 0.1, 0.1, 0.1, 0.8 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setCastBarValue("backgroundColor", { r, g, b, a })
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
                        local config = getCastBarConfig()
                        return config.useClassColor == true
                    end,
                    set = function(value)
                        setCastBarValue("useClassColor", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.5,
                    label = internal.t("CONFIG_FOREGROUND_COLOR"),
                    hasAlpha = true,
                    disabled = function()
                        local config = getCastBarConfig()
                        return config.useClassColor == true
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        local color = config.barColor or { 0.6, 0.2, 0.9, 1.0 }
                        return unpack(color)
                    end,
                    set = function(r, g, b, a)
                        setCastBarValue("barColor", { r, g, b, a })
                    end,
                },
            },
        },
    }
end

local function buildSubTextPositionDefs(subKey, defaults)
    return {
        {
            key = subKey .. "AnchorRow",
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
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        local sub = textConfig[subKey] or {}
                        return sub.point or defaults.point
                    end,
                    set = function(value)
                        setCastBarSubTextValue(subKey, "point", value)
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_RELATIVE_POINT"),
                    values = internal.GetAnchorPointValues,
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        local sub = textConfig[subKey] or {}
                        return sub.relativePoint or defaults.relativePoint
                    end,
                    set = function(value)
                        setCastBarSubTextValue(subKey, "relativePoint", value)
                    end,
                },
            },
        },
        {
            key = subKey .. "OffsetRow",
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
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        local sub = textConfig[subKey] or {}
                        return sub.offsetX or defaults.offsetX
                    end,
                    set = function(value)
                        setCastBarSubTextValue(subKey, "offsetX", value)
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
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        local sub = textConfig[subKey] or {}
                        return sub.offsetY or defaults.offsetY
                    end,
                    set = function(value)
                        setCastBarSubTextValue(subKey, "offsetY", value)
                    end,
                },
            },
        },
    }
end

local function getTextOptionDefs()
    local spellNameDefs = buildSubTextPositionDefs("spellName", {
        point = "LEFT",
        relativePoint = "LEFT",
        offsetX = 5,
        offsetY = 0,
    })

    local castTimeDefs = buildSubTextPositionDefs("castTime", {
        point = "RIGHT",
        relativePoint = "RIGHT",
        offsetX = -5,
        offsetY = 0,
    })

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
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return internal.GetFontValues(textConfig.fontFace or "Fonts\\FRIZQT__.TTF")
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return internal.GetFontChoice(textConfig.fontFace or "Fonts\\FRIZQT__.TTF")
                    end,
                    set = function(value)
                        setCastBarTextValue("fontFace", value)
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXT_STYLE"),
                    values = internal.GetFontStyleValues,
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return textConfig.fontFlags or "OUTLINE"
                    end,
                    set = function(value)
                        setCastBarTextValue("fontFlags", value)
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
                    type = "CheckBox",
                    width = 0.50,
                    alignY = "center",
                    alignX = "center",
                    label = internal.t("CONFIG_SCALE_WITH_ICON"),
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return textConfig.scaleWithIcon == true
                    end,
                    set = function(value)
                        setCastBarTextValue("scaleWithIcon", value)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.33,
                    alignY = "center",
                    alignX = "center",
                    label = internal.t("CONFIG_TEXT_SIZE"),
                    min = 8,
                    max = 32,
                    step = 1,
                    disabled = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return textConfig.scaleWithIcon == true
                    end,
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        return textConfig.fontSize or 12
                    end,
                    set = function(value)
                        setCastBarTextValue("fontSize", value)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.17,
                    alignX = "right",
                    label = internal.t("CONFIG_TEXT_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local config = getCastBarConfig()
                        local textConfig = config.text or {}
                        local color = textConfig.color or { r = 1, g = 1, b = 1, a = 1 }
                        return color.r or 1, color.g or 1, color.b or 1, color.a or 1
                    end,
                    set = function(r, g, b, a)
                        local config = getCastBarConfig()
                        config.text = config.text or {}
                        config.text.color = { r = r, g = g, b = b, a = a }
                        setCastBarTextValue("color", config.text.color)
                    end,
                },
            },
        },
        spellNameDefs[1],
        spellNameDefs[2],
        castTimeDefs[1],
        castTimeDefs[2],
    }
end

function internal.BuildCastBarArgs()
    local args = {}
    local isHidden = function()
        return not getCastBarConfig().enabled
    end

    args.enabled = {
        type = "toggle",
        name = internal.t("CONFIG_CAST_BAR_ENABLED"),
        order = 1,
        width = "full",
        get = function()
            local config = getCastBarConfig()
            return config.enabled == true
        end,
        set = function(_, value)
            setCastBarValue("enabled", value)
            internal.RequestRefresh()
        end,
    }

    local layoutSection = internal.BuildSection(
        "layout",
        10,
        internal.t("CONFIG_LAYOUT"),
        getLayoutOptionDefs(),
        false
    )
    for k, v in pairs(layoutSection) do
        v.hidden = isHidden
        args[k] = v
    end

    local displaySection = internal.BuildSection(
        "display",
        20,
        internal.t("CONFIG_DISPLAY"),
        getDisplayOptionDefs(),
        true
    )
    for k, v in pairs(displaySection) do
        v.hidden = isHidden
        args[k] = v
    end

    local textSection = internal.BuildSection(
        "text",
        30,
        internal.t("CONFIG_CAST_BAR_TEXT"),
        getTextOptionDefs(),
        true
    )
    for k, v in pairs(textSection) do
        v.hidden = isHidden
        args[k] = v
    end

    return args
end

Config._internal = internal
KCDM.Config = Config
