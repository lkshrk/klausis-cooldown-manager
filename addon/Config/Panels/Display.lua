-- luacheck: globals StaticPopupDialogs StaticPopup_Show
local Config = KCDM.Module("Config")
local internal = Config._internal or {}


local function getEffectiveGroupValue(key, subKey, fallbackDefault)
    local groupIndex = internal.GetSelectedGroupIndex()
    local dbModule = KCDM.DB
    if type(dbModule) == "table"
        and type(dbModule.Config) == "table"
        and type(dbModule.Config.GetEffective) == "function" then
        return dbModule.Config.GetEffective(groupIndex, key, subKey, nil, fallbackDefault)
    end

    local group = dbModule
        and type(dbModule.Groups) == "table"
        and type(dbModule.Groups.Get) == "function"
        and dbModule.Groups.Get(groupIndex) or nil
    if not group then
        return fallbackDefault
    end

    local db = internal.GetDB and internal.GetDB() or {}
    local globalConfig = type(db.config) == "table" and db.config or {}

    if subKey == nil then
        if group[key] ~= nil then
            return group[key]
        end
        if globalConfig[key] ~= nil then
            return globalConfig[key]
        end
        return fallbackDefault
    end

    local groupBranch = type(group[key]) == "table" and group[key] or nil
    if groupBranch and groupBranch[subKey] ~= nil then
        return groupBranch[subKey]
    end

    local globalBranch = type(globalConfig[key]) == "table" and globalConfig[key] or nil
    if globalBranch and globalBranch[subKey] ~= nil then
        return globalBranch[subKey]
    end

    return fallbackDefault
end

local function setGroupValueWithFallback(key, subKey, value, fallbackDefault)
    local groupIndex = internal.GetSelectedGroupIndex()
    local dbModule = KCDM.DB

    if type(dbModule) == "table"
        and type(dbModule.Config) == "table"
        and type(dbModule.Config.SetValue) == "function" then
        if dbModule.Config.SetValue(groupIndex, key, value, subKey, nil, fallbackDefault) then
            internal.RequestRefresh()
        end
        return
    end

    local group = dbModule
        and type(dbModule.Groups) == "table"
        and type(dbModule.Groups.Get) == "function"
        and dbModule.Groups.Get(groupIndex) or nil
    if not group then
        return
    end

    local db = internal.GetDB and internal.GetDB() or {}
    local globalConfig = type(db.config) == "table" and db.config or {}

    local globalValue = fallbackDefault
    if subKey == nil then
        if globalConfig[key] ~= nil then
            globalValue = globalConfig[key]
        end
        if value == globalValue then
            group[key] = nil
        else
            group[key] = value
        end
        internal.RequestRefresh()
        return
    end

    local globalBranch = type(globalConfig[key]) == "table" and globalConfig[key] or nil
    if globalBranch and globalBranch[subKey] ~= nil then
        globalValue = globalBranch[subKey]
    end

    group[key] = type(group[key]) == "table" and group[key] or {}
    if value == globalValue then
        group[key][subKey] = nil
    else
        group[key][subKey] = value
    end
    if next(group[key]) == nil then
        group[key] = nil
    end
    internal.RequestRefresh()
end

local function getGroupContainerFrame(groupIndex)
    local UI = KCDM.UI
    if not UI then return nil end
    local containers = UI.Containers or UI._internal or {}
    local getFrame = containers.GetGroupFrame or UI.GetGroupFrame
    if type(getFrame) ~= "function" then return nil end
    local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
    if not group then return nil end
    return getFrame(groupIndex, group)
end

local ANCHOR_POINT_OFFSETS = {
    TOPLEFT     = { x = -1, y =  1 },
    TOP         = { x =  0, y =  1 },
    TOPRIGHT    = { x =  1, y =  1 },
    LEFT        = { x = -1, y =  0 },
    CENTER      = { x =  0, y =  0 },
    RIGHT       = { x =  1, y =  0 },
    BOTTOMLEFT  = { x = -1, y = -1 },
    BOTTOM      = { x =  0, y = -1 },
    BOTTOMRIGHT = { x =  1, y = -1 },
}

local function recalcOffsetsForAnchor(groupIndex, anchor)
    local container = getGroupContainerFrame(groupIndex)
    if not container then return end

    local centerX, centerY = container:GetCenter()
    if not centerX or not centerY then return end

    local parentFrame = UIParent
    local parentKey = anchor.parentKey
    if type(parentKey) == "string" and parentKey ~= "SCREEN_CENTER" then
        local targetGroupName = parentKey:match("^GROUP:(.+)$")
        if targetGroupName then
            local groups = KCDM.DB.Groups.GetAll()
            for i, grp in ipairs(groups) do
                if grp.name == targetGroupName then
                    local UI = KCDM.UI
                    local containers = UI.Containers or UI._internal or {}
                    local getFrame = containers.GetGroupFrame or UI.GetGroupFrame
                    if type(getFrame) == "function" then
                        parentFrame = getFrame(i, grp) or UIParent
                    end
                    break
                end
            end
        else
            local frameName = parentKey:match("^FRAME:(.+)$")
            if frameName and type(rawget(_G, frameName)) == "table" then
                parentFrame = _G[frameName]
            end
        end
    end

    local parentCX, parentCY = parentFrame:GetCenter()
    if not parentCX or not parentCY then return end

    local parentW, parentH = parentFrame:GetSize()
    if not parentW or not parentH then
        parentW, parentH = parentFrame:GetWidth(), parentFrame:GetHeight()
    end
    parentW = parentW or UIParent:GetWidth()
    parentH = parentH or UIParent:GetHeight()

    local relPoint = anchor.relativePoint or anchor.point or "CENTER"
    local relOffsets = ANCHOR_POINT_OFFSETS[relPoint] or ANCHOR_POINT_OFFSETS.CENTER
    local relX = parentCX + relOffsets.x * parentW / 2
    local relY = parentCY + relOffsets.y * parentH / 2

    anchor.offsetX = math.floor(centerX - relX + 0.5)
    anchor.offsetY = math.floor(centerY - relY + 0.5)
end

function internal.GetLayoutOptionDefs()
    return {
        {
            key = "anchorFrom",
            name = internal.t("CONFIG_ANCHOR_FROM"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = internal.GetAnchorPointValues,
            get = function()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.point or "CENTER"
            end,
            set = function(_, value)
                local groupIndex = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.point = value
                    anchor.relativePoint = anchor.relativePoint or value
                    recalcOffsetsForAnchor(groupIndex, anchor)
                    internal.RequestRefresh()
                end
            end,
        },
        {
            key = "anchorParent",
            name = internal.t("CONFIG_ANCHOR_PARENT"),
            type = "select",
            width = "relative",
            relWidth = 0.333,
            values = function()
                local groupIdx = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIdx)
                local anchor = group and internal.EnsureGroupAnchor(group)
                local parentKey = anchor and anchor.parentKey
                local vals, _ = internal.BuildAnchorParentValues(parentKey, groupIdx)
                return vals
            end,
            sorting = function()
                local groupIdx = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIdx)
                local anchor = group and internal.EnsureGroupAnchor(group)
                local parentKey = anchor and anchor.parentKey
                local _, sortKeys = internal.BuildAnchorParentValues(parentKey, groupIdx)
                return sortKeys
            end,
            get = function()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.parentKey or "SCREEN_CENTER"
            end,
            set = function(_, value)
                local groupIndex = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.parentKey = value
                    if value == "SCREEN_CENTER" then
                        anchor.relativeTo = "UIParent"
                    else
                        anchor.relativeTo = value:gsub("^FRAME:", "")
                    end
                    recalcOffsetsForAnchor(groupIndex, anchor)
                    internal.RequestRefresh()
                end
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
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.relativePoint or "CENTER"
            end,
            set = function(_, value)
                local groupIndex = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.relativePoint = value
                    recalcOffsetsForAnchor(groupIndex, anchor)
                    internal.RequestRefresh()
                end
            end,
        },
        {
            key = "growthDirection",
            name = internal.t("CONFIG_GROWTH_DIRECTION"),
            type = "select",
            width = "relative",
            relWidth = 0.5,
            values = {
                DOWN = internal.t("CONFIG_GROWTH_DOWN"),
                UP = internal.t("CONFIG_GROWTH_UP"),
                RIGHT = internal.t("CONFIG_GROWTH_RIGHT"),
                LEFT = internal.t("CONFIG_GROWTH_LEFT"),
            },
            get = function()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                return group and group.layout and group.layout.growthDirection or "DOWN"
            end,
            set = function(_, value)
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                if group then
                    group.layout = group.layout or {}
                    group.layout.growthDirection = value
                    internal.RequestRefresh()
                end
            end,
        },
        {
            key = "frameStrata",
            name = internal.t("CONFIG_FRAME_STRATA"),
            type = "select",
            width = "relative",
            relWidth = 0.5,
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
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.frameStrata or "MEDIUM"
            end,
            set = function(_, value)
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.frameStrata = value
                    internal.RequestRefresh()
                end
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
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.offsetX or 0
            end,
            set = function(_, value)
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.offsetX = value
                    internal.RequestRefresh()
                end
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
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                local anchor = group and internal.EnsureGroupAnchor(group)
                return anchor and anchor.offsetY or 0
            end,
            set = function(_, value)
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                if group then
                    local anchor = internal.EnsureGroupAnchor(group)
                    anchor.offsetY = value
                    internal.RequestRefresh()
                end
            end,
        },
        {
            key = "resetPositionRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Label",
                    width = 0.66,
                    text = "",
                },
                {
                    type = "Button",
                    width = 0.34,
                    text = internal.t("CONFIG_RESET_POSITION"),
                    confirm = true,
                    confirmText = internal.t("CONFIG_RESET_POSITION_CONFIRM"),
                    onClick = function()
                        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                        if group then
                            group.anchor = {
                                point = "CENTER",
                                parentKey = "SCREEN_CENTER",
                                relativeTo = "UIParent",
                                relativePoint = "CENTER",
                                offsetX = 0,
                                offsetY = 0,
                                frameStrata = "MEDIUM",
                            }
                            internal.RequestRefresh()
                            internal.ShowFeedback(internal.t("CONFIG_POSITION_RESET"))
                        end
                    end,
                },
            },
        },
    }
end

function internal.GetDisplayOptionDefs()
    return {
        {
            key = "displayRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Slider",
                    width = 0.50,
                    label = internal.t("CONFIG_ICON_SIZE"),
                    min = 16,
                    max = 64,
                    step = 2,
                    get = function()
                        return getEffectiveGroupValue("display", "iconSize", 40)
                    end,
                    set = function(value)
                        setGroupValueWithFallback("display", "iconSize", value, 40)
                    end,
                },
                {
                    type = "Slider",
                    width = 0.50,
                    label = internal.t("CONFIG_PADDING"),
                    min = 0,
                    max = 20,
                    step = 1,
                    get = function()
                        return getEffectiveGroupValue("display", "padding", 0)
                    end,
                    set = function(value)
                        setGroupValueWithFallback("display", "padding", value, 0)
                    end,
                },
            },
        },
        {
            key = "swipeColorRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    width = 0.50,
                    alignX = "left",
                    itemWidth = 0.95,
                    label = internal.t("CONFIG_ZOOMED_ICONS"),
                    get = function()
                        return getEffectiveGroupValue("display", "zoomedIcons", true) == true
                    end,
                    set = function(value)
                        setGroupValueWithFallback("display", "zoomedIcons", value, true)
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.50,
                    alignY = "center",
                    label = internal.t("CONFIG_COOLDOWN_SWIPE_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local color = getEffectiveGroupValue("display", "swipeColor", nil)
                        if color then
                            return color.r, color.g, color.b, color.a
                        end
                        return 0, 0, 0, 0.8
                    end,
                    set = function(r, g, b, a)
                        local defaultColor = { r = 0, g = 0, b = 0, a = 0.8 }
                        setGroupValueWithFallback(
                            "display", "swipeColor",
                            { r = r, g = g, b = b, a = a },
                            defaultColor
                        )
                    end,
                },
            },
        },
        {
            key = "iconSize",
            name = internal.t("CONFIG_ICON_SIZE"),
            type = "range",
            hidden = true,
            min = 16,
            max = 64,
            step = 2,
            get = function()
                return getEffectiveGroupValue("display", "iconSize", 40)
            end,
            set = function(_, value)
                setGroupValueWithFallback("display", "iconSize", value, 40)
            end,
        },
        {
            key = "visibilityTextureRow",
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
                        return getEffectiveGroupValue("visibilityMode", nil, "always")
                    end,
                    set = function(value)
                        if KCDM.DB and KCDM.DB.Groups.SetVisibilityMode then
                            KCDM.DB.Groups.SetVisibilityMode(internal.GetSelectedGroupIndex(), value)
                            internal.RequestRefresh()
                        else
                            setGroupValueWithFallback("visibilityMode", nil, value, "always")
                        end
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_TEXTURE"),
                    values = function()
                        local textureName = getEffectiveGroupValue("display", "barTexture", "Solid")
                        return internal.GetStatusBarTextureValues(textureName)
                    end,
                    get = function()
                        local textureName = getEffectiveGroupValue("display", "barTexture", "Solid")
                        return internal.GetStatusBarTextureChoice(textureName)
                    end,
                    set = function(value)
                        setGroupValueWithFallback("display", "barTexture", value, "Solid")
                    end,
                },
            },
        },
    }
end

-- General (global) display option definitions
function internal.GetGeneralDisplayOptionDefs()
    return {
        {
            key = "displayRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Slider",
                    width = 0.50,
                    label = internal.t("CONFIG_ICON_SIZE"),
                    min = 16,
                    max = 64,
                    step = 2,
                    get = function()
                        local config = internal.GetDB().config or {}
                        return config.iconSize or 40
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.iconSize = value
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Slider",
                    width = 0.50,
                    label = internal.t("CONFIG_PADDING"),
                    min = 0,
                    max = 20,
                    step = 1,
                    get = function()
                        local config = internal.GetDB().config or {}
                        return config.padding or 0
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.padding = value
                        internal.RequestRefresh()
                    end,
                },
            },
        },
        {
            key = "swipeColorRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    width = 0.50,
                    alignX = "left",
                    itemWidth = 0.95,
                    label = internal.t("CONFIG_ZOOMED_ICONS"),
                    get = function()
                        local config = internal.GetDB().config or {}
                        return config.zoomedIcons ~= false
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.zoomedIcons = value
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "ColorPicker",
                    width = 0.50,
                    alignY = "center",
                    label = internal.t("CONFIG_COOLDOWN_SWIPE_COLOR"),
                    hasAlpha = true,
                    get = function()
                        local config = internal.GetDB().config or {}
                        local color = config.swipeColor
                        if color then
                            return color.r, color.g, color.b, color.a
                        end
                        return 0, 0, 0, 0.8
                    end,
                    set = function(r, g, b, a)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.swipeColor = { r = r, g = g, b = b, a = a }
                        internal.RequestRefresh()
                    end,
                },
            },
        },
        internal.BuildGlobalConfigOption(
            "outOfRangeAlpha",
            internal.t("CONFIG_OOR_OPACITY"),
            0.5,
            {
            type = "range", width = "full", min = 0, max = 1, step = 0.1,
            }
        ),
    }
end

function internal.GetProcEffectValues()
    return {
        ["none"] = internal.t("CONFIG_EFFECT_NONE"),
        ["pixel_default"] = internal.t("CONFIG_EFFECT_PIXEL_DEFAULT"),
        ["pixel_blue"] = internal.t("CONFIG_EFFECT_PIXEL_BLUE"),
        ["pixel_red"] = internal.t("CONFIG_EFFECT_PIXEL_RED"),
        ["solid_border"] = internal.t("CONFIG_EFFECT_SOLID_BORDER"),
    }
end

function internal.GetAutocastEffectValues()
    return {
        ["none"] = internal.t("CONFIG_EFFECT_NONE"),
        ["autocast_default"] = internal.t("CONFIG_EFFECT_AUTOCAST_DEFAULT"),
        ["autocast_blue"] = internal.t("CONFIG_EFFECT_AUTOCAST_BLUE"),
        ["autocast_green"] = internal.t("CONFIG_EFFECT_AUTOCAST_GREEN"),
    }
end

function internal.GetGeneralEffectsOptionDefs()
    return {
        {
            key = "effectsRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Dropdown",
                    width = 0.50,
                    label = internal.t("CONFIG_PROC_EFFECT"),
                    values = internal.GetProcEffectValues,
                    get = function()
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.misc = db.config.misc or {}
                        return db.config.misc.procEffect or "pixel_default"
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.misc = db.config.misc or {}
                        db.config.misc.procEffect = value
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    label = internal.t("CONFIG_AUTOCAST_EFFECT"),
                    values = internal.GetAutocastEffectValues,
                    get = function()
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.misc = db.config.misc or {}
                        return db.config.misc.autocastEffect or "autocast_default"
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.misc = db.config.misc or {}
                        db.config.misc.autocastEffect = value
                        internal.RequestRefresh()
                    end,
                },
            },
        },
    }
end

function internal.GetGeneralMiscOptionDefs()
    return {
        {
            key = "miscCheckboxesRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "CheckBox",
                    width = 0.5,
                    label = internal.t("CONFIG_HIDE_ON_MOUNT"),
                    get = function()
                        local db = internal.GetDB()
                        return db.config and db.config.hideOnMount == true
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.hideOnMount = value
                        internal.RequestRefresh()
                    end,
                },
                {
                    type = "CheckBox",
                    width = 0.5,
                    label = internal.t("CONFIG_HIDE_IN_VEHICLE"),
                    get = function()
                        local db = internal.GetDB()
                        return db.config and db.config.hideInVehicle == true
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.hideInVehicle = value
                        internal.RequestRefresh()
                    end,
                },
            },
        },
        {
            key = "auraHelperRow",
            type = "description",
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Button",
                    itemWidth = 0.5,
                    text = internal.t("CONFIG_IMPORT_AURA_HELPER"),
                    onClick = function()
                        if KCDM.StockCDM and KCDM.StockCDM.PromptCreateLayout then
                            KCDM.StockCDM.PromptCreateLayout()
                        end
                    end,
                },
                {
                    type = "CheckBox",
                    label = internal.t("CONFIG_AURA_HELPER_VALIDATION"),
                    get = function()
                        local db = internal.GetDB()
                        if db.config and db.config.auraHelperValidation ~= nil then
                            return db.config.auraHelperValidation
                        end
                        return true
                    end,
                    set = function(value)
                        local db = internal.GetDB()
                        db.config = db.config or {}
                        db.config.auraHelperValidation = value
                    end,
                },
            },
        },
    }
end

Config._internal = internal
KCDM.Config = Config
