local Config = KCDM.Module("Config")
local internal = Config._internal or {}

function internal.BuildEntryRowData(entry, entryIndex)
    return {
        _registryKey = "trackedEntry" .. entryIndex,
        {
            type = "Label",
            width = 0.85,
            noWrap = true,
            text = internal.FormatEntryLabel(entry),
            onEnter = function()
                local gameTooltip = rawget(_G, "GameTooltip")
                if type(gameTooltip) ~= "table" then return end
                if type(gameTooltip.SetOwner) == "function" then
                    gameTooltip:SetOwner(_G.UIParent, "ANCHOR_CURSOR")
                end
                if entry.type == "spell" and type(gameTooltip.SetSpellByID) == "function" then
                    gameTooltip:SetSpellByID(entry.id)
                elseif entry.type == "item" and type(gameTooltip.SetItemByID) == "function" then
                    gameTooltip:SetItemByID(entry.id)
                end
                if type(gameTooltip.Show) == "function" then
                    gameTooltip:Show()
                end
            end,
            onLeave = function()
                local gameTooltip = rawget(_G, "GameTooltip")
                if type(gameTooltip) == "table" and type(gameTooltip.Hide) == "function" then
                    gameTooltip:Hide()
                end
            end,
        },
        {
            type = "IconButton",
            width = 0.05,
            icon = "Interface\\Buttons\\Arrow-Up-Up",
            iconSize = 22,
            onClick = function()
                if KCDM.DB.Groups.MoveEntry
                    and KCDM.DB.Groups.MoveEntry(internal.GetSelectedGroupIndex(), entryIndex, entryIndex - 1)
                then
                    internal.RefreshTrackedEntries()
                end
            end,
        },
        {
            type = "IconButton",
            width = 0.05,
            icon = "Interface\\Buttons\\Arrow-Down-Up",
            iconSize = 22,
            alignY = "bottom",
            offsetY = -7,
            onClick = function()
                if KCDM.DB.Groups.MoveEntry
                    and KCDM.DB.Groups.MoveEntry(internal.GetSelectedGroupIndex(), entryIndex, entryIndex + 1)
                then
                    internal.RefreshTrackedEntries()
                end
            end,
        },
        {
            type = "IconButton",
            width = 0.05,
            icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
            iconSize = 18,
            confirm = true,
            confirmText = internal.t("CONFIG_REMOVE_TRACKED_CONFIRM"),
            onClick = function()
                if KCDM.DB.Groups.RemoveEntry then
                    KCDM.DB.Groups.RemoveEntry(internal.GetSelectedGroupIndex(), entryIndex)
                    internal.RequestRefresh()
                    internal.RefreshConfigUI()
                end
            end,
        },
    }
end

function internal.BuildTrackedCooldownArgs(args)
    local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
    local entries = KCDM.DB.Groups.GetEntries
        and KCDM.DB.Groups.GetEntries(internal.GetSelectedGroupIndex())
        or (group and group.entries or {})

    if #entries == 0 then
        args.noEntries = {
            type = "description",
            name = "|cff808080" .. internal.t("CONFIG_NO_TRACKED") .. "|r",
            order = 64,
            fontSize = "small",
        }
        return
    end

    local db = KCDM.DB.Get()
    local filterOffspec = db.hideOffspecEntries ~= false and type(KCDM.SpecFilter) == "table"

    local baseOrder = 64
    local rowIndex = 0
    for _, entry in ipairs(entries) do
        if not filterOffspec or KCDM.SpecFilter.IsVisibleForCurrentSpec(entry) then
            rowIndex = rowIndex + 1
            local rowOrder = baseOrder + (rowIndex * 10)
            local key = "entry" .. rowIndex

            args[key .. "Row"] = {
                type = "description",
                name = "",
                order = rowOrder,
                width = "full",
                dialogControl = "KCDMRow",
                arg = internal.BuildEntryRowData(entry, rowIndex),
            }
        end
    end

    if rowIndex == 0 then
        args.noEntries = {
            type = "description",
            name = "|cff808080" .. internal.t("CONFIG_NO_TRACKED") .. "|r",
            order = 64,
            fontSize = "small",
        }
    end
end

function internal.BuildGroupsArgs()
    local args = {
        intro = {
            type = "description",
            name = internal.t("CONFIG_INTRO"),
            order = 0,
            fontSize = "medium",
            hidden = true,
        },
        groupTopRow = {
            type = "description",
            name = "",
            order = 1,
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "EditBox",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_GROUP_NAME"),
                    get = function()
                        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                        return group and group.name or ""
                    end,
                    set = function(value)
                        local groupIndex = internal.GetSelectedGroupIndex()
                        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
                        local oldName = group and group.name

                        if type(oldName) == "string" then
                            KCDM.DataStore.RenameGroup(oldName, value)
                        else
                            KCDM.DB.Groups.Rename(groupIndex, value)
                        end

                        internal.RefreshConfigUI()
                    end,
                },
                {
                    type = "Dropdown",
                    width = 0.50,
                    alignY = "bottom",
                    label = internal.t("CONFIG_SELECT_GROUP"),
                    values = internal.GetGroupNames,
                    sorting = internal.GetGroupSorting,
                    get = function()
                        return internal.GetSelectedGroupIndex()
                    end,
                    set = function(value)
                        internal.SetSelectedGroupIndex(value)
                        internal._selectedGroupCooldown = nil
                        C_Timer.After(0.1, internal.RefreshEntriesList)
                    end,
                },
            },
        },
        groupActionsRow = {
            type = "description",
            name = "",
            order = 2,
            width = "full",
            dialogControl = "KCDMRow",
            arg = {
                {
                    type = "Button",
                    width = 0.5,
                    text = internal.t("CONFIG_CREATE_GROUP"),
                    onClick = function()
                        local name = string.format(
                            internal.t("GROUP_DEFAULT_NAME"),
                            (#(KCDM.DB.Groups.GetAll() or {}) + 1)
                        )
                        local newIndex = KCDM.DataStore.CreateGroup(name)

                        if newIndex then
                            internal.SetSelectedGroupIndex(newIndex)
                            internal.ShowFeedback(
                                string.format(internal.t("CONFIG_GROUP_CREATED"), name)
                            )
                            internal.RefreshConfigUI()
                        end
                    end,
                },
                {
                    type = "Button",
                    width = 0.5,
                    text = internal.t("CONFIG_DELETE_GROUP"),
                    confirm = true,
                    confirmText = internal.t("CONFIG_DELETE_GROUP_CONFIRM"),
                    onClick = function()
                        local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
                        if #groups <= 1 then
                            internal.ShowFeedback(
                                internal.t("CONFIG_CANNOT_DELETE_LAST_GROUP"),
                                true
                            )
                            return
                        end
                        local selectedIndex = internal.GetSelectedGroupIndex()
                        local selectedGroup = KCDM.DB.Groups.Get(selectedIndex)
                        local selectedGroupName = selectedGroup and selectedGroup.name

                        local success, err
                        if type(selectedGroupName) == "string" then
                            success, err = KCDM.DataStore.RemoveGroup(selectedGroupName)
                        else
                            success, err = KCDM.DB.Groups.Delete(selectedIndex)
                        end

                        if success then
                            internal.SetSelectedGroupIndex(
                                math.min(internal.GetSelectedGroupIndex(), #KCDM.DB.Groups.GetAll())
                            )
                            internal.ShowFeedback(internal.t("CONFIG_GROUP_DELETED"))
                            internal.RefreshConfigUI()
                        else
                            internal.ShowFeedback(
                                err or internal.t("CONFIG_FAILED_DELETE_GROUP"),
                                true
                            )
                        end
                    end,
                },
            },
        },
        groupSelector = {
            name = internal.t("CONFIG_SELECT_GROUP"),
            type = "select",
            order = 1,
            values = internal.GetGroupNames,
            sorting = internal.GetGroupSorting,
            get = function() return internal.GetSelectedGroupIndex() end,
            set = function(_, value)
                internal.SetSelectedGroupIndex(value)
                internal._selectedGroupCooldown = nil
                C_Timer.After(0.1, internal.RefreshEntriesList)
            end,
            width = "full",
            hidden = true,
        },
        createGroup = {
            name = internal.t("CONFIG_CREATE_GROUP"),
            type = "execute",
            order = 2,
            hidden = true,
            func = function()
                local name = string.format(
                    internal.t("GROUP_DEFAULT_NAME"),
                    (#(KCDM.DB.Groups.GetAll() or {}) + 1)
                )
                local newIndex = KCDM.DataStore.CreateGroup(name)

                if newIndex then
                    internal.SetSelectedGroupIndex(newIndex)
                    internal.ShowFeedback(
                        string.format(internal.t("CONFIG_GROUP_CREATED"), name)
                    )
                    internal.RefreshConfigUI()
                end
            end,
        },
        deleteGroup = {
            name = internal.t("CONFIG_DELETE_GROUP"),
            type = "execute",
            order = 3,
            hidden = true,
            func = function()
                local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
                if #groups <= 1 then
                    internal.ShowFeedback(
                        internal.t("CONFIG_CANNOT_DELETE_LAST_GROUP"),
                        true
                    )
                    return
                end
                local selectedIndex = internal.GetSelectedGroupIndex()
                local selectedGroup = KCDM.DB.Groups.Get(selectedIndex)
                local selectedGroupName = selectedGroup and selectedGroup.name

                local success, err
                if type(selectedGroupName) == "string" then
                    success, err = KCDM.DataStore.RemoveGroup(selectedGroupName)
                else
                    success, err = KCDM.DB.Groups.Delete(selectedIndex)
                end

                if success then
                    internal.SetSelectedGroupIndex(
                        math.min(internal.GetSelectedGroupIndex(), #KCDM.DB.Groups.GetAll())
                    )
                    internal.ShowFeedback(internal.t("CONFIG_GROUP_DELETED"))
                    internal.RefreshConfigUI()
                else
                    internal.ShowFeedback(
                        err or internal.t("CONFIG_FAILED_DELETE_GROUP"),
                        true
                    )
                end
            end,
            confirm = true,
            confirmText = internal.t("CONFIG_DELETE_GROUP_CONFIRM"),
        },
        groupName = {
            name = internal.t("CONFIG_GROUP_NAME"),
            type = "input",
            order = 10,
            hidden = true,
            get = function()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(internal.GetSelectedGroupIndex())
                return group and group.name or ""
            end,
            set = function(_, value)
                local groupIndex = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIndex)
                local oldName = group and group.name

                if type(oldName) == "string" then
                    KCDM.DataStore.RenameGroup(oldName, value)
                else
                    KCDM.DB.Groups.Rename(groupIndex, value)
                end

                internal.RefreshConfigUI()
            end,
        },
        importSpacer = {
            type = "description",
            name = "",
            order = 11,
        },
        entriesHeader = {
            type = "header",
            name = internal.t("CONFIG_TRACKED_COOLDOWNS"),
            order = 20,
        },
        hideOffspecEntries = {
            name = internal.t("CONFIG_HIDE_OFFSPEC"),
            type = "toggle",
            order = 20.5,
            width = "full",
            get = function()
                local db = KCDM.DB.Get()
                return db.hideOffspecEntries ~= false
            end,
            set = function(_, value)
                local db = KCDM.DB.Get()
                -- Store raw bool so `false` persists and unchecking actually sticks.
                -- `value or nil` would coerce false → nil and the getter's `~= false`
                -- check would re-report it as true on next read.
                db.hideOffspecEntries = value and true or false
                internal.RefreshEntriesList()
            end,
        },
        addCooldownRow = {
            type = "description",
            name = "",
            dialogControl = "KCDMRow",
            order = 21,
            width = "full",
            arg = {
                {
                    type = "Widget",
                    widgetType = internal.AUTOCOMPLETE_GROUP_CONTROL_TYPE,
                    width = 0.78,
                },
                {
                    type = "Button",
                    width = 0.22,
                    text = internal.t("CONFIG_ADD_BTN"),
                    onClick = function()
                        local selected = internal._selectedGroupCooldown

                        if not selected then
                            return
                        end

                        if type(selected) ~= "table" or type(selected.id) ~= "number" then
                            return
                        end

                        local groupIdx = internal.GetSelectedGroupIndex()
                        local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIdx)
                        if not group then
                            return
                        end

                        local added = KCDM.DB.Groups.AddEntry(groupIdx, selected.type, selected.id, selected.unit)

                        if added then
                            internal._selectedGroupCooldown = nil
                            internal.RequestRefresh()
                            internal.RefreshConfigUI()
                        end
                    end,
                },
            },
        },
        addCooldownBtn = {
            type = "execute",
            name = internal.t("CONFIG_ADD_BTN"),
            hidden = true,
            func = function()
                local selected = internal._selectedGroupCooldown

                if not selected then
                    return
                end

                if type(selected) ~= "table" or type(selected.id) ~= "number" then
                    return
                end

                local groupIdx = internal.GetSelectedGroupIndex()
                local group = KCDM.DB.Groups.Get and KCDM.DB.Groups.Get(groupIdx)
                if not group then
                    return
                end

                local added = KCDM.DB.Groups.AddEntry(groupIdx, selected.type, selected.id, selected.unit)

                if added then
                    internal._selectedGroupCooldown = nil
                    internal.RequestRefresh()
                    internal.RefreshConfigUI()
                end
            end,
        },
        entriesHint = {
            type = "description",
            name = internal.t("CONFIG_TRACKED_HINT"),
            order = 22,
            fontSize = "small",
        },
        entriesList = {
            type = "group",
            name = internal.t("CONFIG_TRACKED_LIST"),
            order = 23,
            inline = true,
            args = (function()
                local listArgs = {}
                internal.BuildTrackedCooldownArgs(listArgs)
                return listArgs
            end)(),
        },
    }

    local layoutSection = internal.BuildSection(
        "layout",
        30,
        internal.t("CONFIG_LAYOUT"),
        internal.GetLayoutOptionDefs(),
        false
    )
    for k, v in pairs(layoutSection) do args[k] = v end

    local displaySection = internal.BuildSection(
        "display",
        50,
        internal.t("CONFIG_DISPLAY"),
        internal.GetDisplayOptionDefs(),
        true
    )
    for k, v in pairs(displaySection) do args[k] = v end

    local cooldownTextSection = internal.BuildSection(
        "cooldownText",
        60,
        internal.t("CONFIG_COOLDOWN_TEXT_GROUP"),
        internal.GetTextOptionDefs("primaryText"),
        true
    )
    for k, v in pairs(cooldownTextSection) do args[k] = v end

    local chargesTextSection = internal.BuildSection(
        "chargesText",
        70,
        internal.t("CONFIG_CHARGES_TEXT_GROUP"),
        internal.GetTextOptionDefs("altText"),
        true
    )
    for k, v in pairs(chargesTextSection) do args[k] = v end

    local buffTextSection = internal.BuildSection(
        "buffText",
        80,
        internal.t("CONFIG_BUFF_TEXT_GROUP"),
        internal.GetTextOptionDefs("buff"),
        true
    )
    for k, v in pairs(buffTextSection) do args[k] = v end

    return args
end

Config._internal = internal
KCDM.Config = Config
