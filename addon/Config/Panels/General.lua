local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local function resetGroupConfigToDefaults(groupIndex)
    local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
    if not group then return false end

    group.visibilityMode = nil
    group.display = nil
    group.layout = nil
    group.text = nil
    group.hideOnMount = nil
    group.hideInVehicle = nil
    group.anchor = {
        point = "CENTER",
        parentKey = "SCREEN_CENTER",
        relativeTo = "UIParent",
        relativePoint = "CENTER",
        offsetX = 0,
        offsetY = 0,
        frameStrata = "MEDIUM",
    }

    return true
end

function internal.BuildGeneralArgs()
    local args = {}

    args.locked = {
        name = internal.t("CONFIG_LOCK_FRAME"),
        type = "toggle",
        order = 1,
        width = "full",
        get = function()
            return internal.GetDB().locked or false
        end,
        set = function(_, value)
            internal.GetDB().locked = value

            local uiInternal = KCDM.UI and KCDM.UI._internal
            if type(uiInternal) == "table" and type(uiInternal.SyncGroupContainerMouseState) == "function" then
                uiInternal.SyncGroupContainerMouseState()
            end

            if type(uiInternal) == "table" and type(uiInternal.SyncResourceBarMouseState) == "function" then
                uiInternal.SyncResourceBarMouseState()
            end

            if type(uiInternal) == "table" and type(uiInternal.SyncCastBarMouseState) == "function" then
                uiInternal.SyncCastBarMouseState()
            end
        end,
    }

    local displaySection = internal.BuildSection(
        "display",
        10,
        internal.t("CONFIG_DISPLAY"),
        internal.GetGeneralDisplayOptionDefs(),
        false
    )
    for k, v in pairs(displaySection) do args[k] = v end

    local cooldownTextSection = internal.BuildSection(
        "cooldownText",
        60,
        internal.t("CONFIG_COOLDOWN_TEXT_GROUP"),
        internal.GetGeneralTextOptionDefs("primaryText"),
        true
    )
    for k, v in pairs(cooldownTextSection) do args[k] = v end

    local chargesTextSection = internal.BuildSection(
        "chargesText",
        130,
        internal.t("CONFIG_CHARGES_TEXT_GROUP"),
        internal.GetGeneralTextOptionDefs("altText"),
        true
    )
    for k, v in pairs(chargesTextSection) do args[k] = v end

    local buffTextSection = internal.BuildSection(
        "buffText",
        140,
        internal.t("CONFIG_BUFF_TEXT_GROUP"),
        internal.GetGeneralTextOptionDefs("buff"),
        true
    )
    for k, v in pairs(buffTextSection) do args[k] = v end

    local effectsSection = internal.BuildSection(
        "effects",
        200,
        internal.t("CONFIG_EFFECTS"),
        internal.GetGeneralEffectsOptionDefs(),
        true
    )
    for k, v in pairs(effectsSection) do args[k] = v end

    local miscSection = internal.BuildSection(
        "misc",
        260,
        internal.t("CONFIG_MISCELLANEOUS"),
        internal.GetGeneralMiscOptionDefs(),
        true
    )
    for k, v in pairs(miscSection) do args[k] = v end

    local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
    if #groups > 0 then
        args.applyToGroupSpacer = {
            type = "description",
            name = "\n",
            order = 269,
            fontSize = "small",
        }
        args.applyToGroupGroup = {
            type = "group",
            name = internal.t("CONFIG_RESET_TO_DEFAULTS"),
            order = 270,
            inline = true,
            args = {
                applyToGroup = {
                    type = "select",
                    name = internal.t("CONFIG_GROUP"),
                    desc = internal.t("CONFIG_GROUP_SELECT_DESC"),
                    order = 1,
                    width = "full",
                    values = function()
                        local values = { ["all"] = internal.t("CONFIG_ALL_GROUPS") }
                        for i, group in ipairs(groups) do
                            values[i] = group.name or string.format(internal.t("GROUP_DEFAULT_NAME"), i)
                        end
                        return values
                    end,
                    get = function() return "" end,
                    set = function(_, value)
                        local selectedGroupIndex = tonumber(value)
                        if value == "all" then
                            for i = 1, #groups do
                                resetGroupConfigToDefaults(i)
                            end
                            internal.ShowFeedback(
                                internal.t("CONFIG_ALL_GROUPS_RESET"),
                                false
                            )
                        elseif selectedGroupIndex and selectedGroupIndex >= 1 and selectedGroupIndex <= #groups then
                            local group = groups[selectedGroupIndex]
                            local groupName = group and group.name
                                or string.format(internal.t("GROUP_DEFAULT_NAME"), selectedGroupIndex)
                            if resetGroupConfigToDefaults(selectedGroupIndex) then
                                internal.ShowFeedback(
                                    string.format(
                                        internal.t("CONFIG_GROUP_RESET"),
                                        groupName
                                    ),
                                    false
                                )
                            end
                        end
                        internal.RequestRefresh()
                        internal.RefreshConfigUI()
                    end,
                    confirm = true,
                    confirmText = internal.t("CONFIG_RESET_TO_DEFAULTS_CONFIRM"),
                },
            },
        }
    end

    return args
end

Config._internal = internal
KCDM.Config = Config
