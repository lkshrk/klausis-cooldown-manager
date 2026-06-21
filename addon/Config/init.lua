local Config = KCDM.Module("Config")
local internal = Config._internal or {}
local Utils = KCDM.Utils

local LibStub = _G.LibStub
internal.AceGUI = LibStub and LibStub("AceGUI-3.0", true)
internal.AceConfig = LibStub and LibStub("AceConfig-3.0")
internal.AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0")
internal.AceConfigRegistry = LibStub and LibStub("AceConfigRegistry-3.0")
internal.AceDBOptions = LibStub and LibStub("AceDBOptions-3.0")
internal.LibSharedMedia = LibStub and LibStub("LibSharedMedia-3.0")

internal.selectedGroupIndex = internal.selectedGroupIndex or 1
internal.AUTOCOMPLETE_GROUP_CONTROL_TYPE = "KCDMAutocompleteGroup"
internal.AUTOCOMPLETE_CHARGE_SOURCE_CONTROL_TYPE = "KCDMAutocompleteChargeSource"
internal.AUTOCOMPLETE_CHARGE_TARGET_CONTROL_TYPE = "KCDMAutocompleteChargeTarget"
internal.AUTOCOMPLETE_CONTROL_TYPE = internal.AUTOCOMPLETE_GROUP_CONTROL_TYPE
internal.AUTOCOMPLETE_CONTROL_VERSION = 1

function internal.t(key, ...)
    local _ = select("#", ...)
    return Utils.t(key)
end

function internal.GetDB()
    return KCDM.DB.Get()
end

function internal.RequestRefresh()
    KCDM.Events.RequestRefresh()
end

function internal.RefreshConfigUI()
    if not internal.AceConfigRegistry then
        return
    end

    if internal._configRefreshPending then
        return
    end

    local function runRefresh()
        internal._configRefreshPending = nil
        internal._allowRebuild = true
        internal._cachedGroupsArgs = nil
        internal.AceConfigRegistry:NotifyChange("KCDM")
    end

    internal._configRefreshPending = true
    if _G.C_Timer and type(_G.C_Timer.After) == "function" then
        _G.C_Timer.After(0.03, runRefresh)
    else
        runRefresh()
    end
end

-- Refresh only the entry list portion of the groups tab, without a full panel rebuild.
-- Mutates the cached entriesList.args in-place and updates KCDMRow widgets directly.
-- Falls back to RefreshConfigUI if the entry count changes (structural change).
function internal.RefreshEntriesList()
    local cached = internal._cachedGroupsArgs
    if not cached or not cached.entriesList then
        internal.RefreshConfigUI()
        return
    end

    local entriesArgs = cached.entriesList.args
    if type(entriesArgs) ~= "table" then
        internal.RefreshConfigUI()
        return
    end

    -- Count existing entry rows before rebuild
    local oldCount = 0
    for k in pairs(entriesArgs) do
        if type(k) == "string" and k:match("^entry%d+Row$") then
            oldCount = oldCount + 1
        end
    end

    -- Wipe and rebuild entries in-place
    for k in pairs(entriesArgs) do
        entriesArgs[k] = nil
    end

    if internal.BuildTrackedCooldownArgs then
        internal.BuildTrackedCooldownArgs(entriesArgs)
    end

    -- Count new rows
    local newCount = 0
    for k in pairs(entriesArgs) do
        if type(k) == "string" and k:match("^entry%d+Row$") then
            newCount = newCount + 1
        end
    end

    -- If count changed, the AceConfig UI structure changed — need a full rebuild
    if newCount ~= oldCount then
        internal.RefreshConfigUI()
        return
    end

    -- Same count: update KCDMRow widgets in-place (no NotifyChange)
    internal.RefreshTrackedEntries()
end

internal._rowWidgetRegistry = {}

function internal.RefreshTrackedEntries()
    local entries = KCDM.DB.Groups.GetEntries and KCDM.DB.Groups.GetEntries(internal.GetSelectedGroupIndex()) or {}
    for i, entry in ipairs(entries) do
        local key = "trackedEntry" .. i
        local widget = internal._rowWidgetRegistry[key]
        if widget and widget.SetCustomData then
            if internal.BuildEntryRowData then
                widget:SetCustomData(internal.BuildEntryRowData(entry, i))
            end
        end
    end
end

function internal.RefreshRowWidget(key)
    local widget = internal._rowWidgetRegistry[key]
    if widget and widget.SetCustomData and widget._customData then
        widget:SetCustomData(widget._customData)
    end
end

function internal.ShowFeedback(message, isError)
    Utils.ShowFeedback(message, isError)
end

function internal.GetGroupNames()
    local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
    local sorted = {}
    for i, group in ipairs(groups) do
        sorted[#sorted + 1] = {
            index = i,
            name = group.name or string.format(internal.t("GROUP_DEFAULT_NAME"), i),
        }
    end
    table.sort(sorted, function(a, b) return a.name:lower() < b.name:lower() end)
    local names = {}
    for _, entry in ipairs(sorted) do
        names[entry.index] = entry.name
    end
    return names
end

function internal.GetGroupSorting()
    local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
    local sorted = {}
    for i, group in ipairs(groups) do
        sorted[#sorted + 1] = {
            index = i,
            name = (group.name or string.format(internal.t("GROUP_DEFAULT_NAME"), i)):lower(),
        }
    end
    table.sort(sorted, function(a, b) return a.name < b.name end)
    local order = {}
    for _, entry in ipairs(sorted) do
        order[#order + 1] = entry.index
    end
    return order
end

function internal.GetSelectedGroupIndex()
    return internal.selectedGroupIndex
end

function internal.SetSelectedGroupIndex(index)
    internal.selectedGroupIndex = index
end

local function isValidAutocompleteResult(result)
    return type(result) == "table" and type(result.id) == "number"
end

function internal.OnGroupAutocompleteSelection(result)
    if not isValidAutocompleteResult(result) then
        return
    end

    internal._selectedGroupCooldown = result
end

function internal.OnChargeSourceAutocompleteSelection(result)
    if not isValidAutocompleteResult(result) then
        return
    end

    internal._selectedChargeSource = result
    -- Clear stale target selection so the target autocomplete re-filters
    -- against the new source and can't carry a now-invalid choice.
    internal._selectedChargeTarget = nil
end

function internal.OnChargeTargetAutocompleteSelection(result)
    if not isValidAutocompleteResult(result) then
        return
    end

    internal._selectedChargeTarget = result
end

local function registerAutocompleteControl(controlType, onSelection, searchFn)
    if not controlType or type(onSelection) ~= "function" or type(searchFn) ~= "function" then
        return
    end

    if (internal.AceGUI:GetWidgetVersion(controlType) or 0) >= internal.AUTOCOMPLETE_CONTROL_VERSION then
        return
    end

    local methods = {
        ["OnAcquire"] = function(self)
            self:SetHeight(26)
            self:SetWidth(300)
            if self.autocomplete then
                self.autocomplete:Clear()
                self.autocomplete:Show()
            end
        end,
        ["OnRelease"] = function(self)
            if self.autocomplete then
                self.autocomplete:Hide()
                self.autocomplete:Clear()
                if self.autocomplete.ClearFocus then
                    self.autocomplete:ClearFocus()
                end
            end
        end,
        ["SetText"] = function(self, text)
            if self.autocomplete and type(text) == "string" and text ~= "" then
                self.autocomplete:SetText(text)
            end
        end,
        ["SetFontObject"] = function() end,
    }

    local function constructor()
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetHeight(26)
        frame:SetWidth(300)

        local autocomplete = KCDM.Autocomplete.Create(
            frame,
            onSelection,
            internal.t("CONFIG_ADD_COOLDOWN"),
            searchFn
        )

        if autocomplete then
            autocomplete:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            autocomplete:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        end

        local widget = {
            frame = frame,
            type = controlType,
            autocomplete = autocomplete,
        }

        for method, func in pairs(methods) do
            rawset(widget, method, func)
        end

        return internal.AceGUI:RegisterAsWidget(widget)
    end

    internal.AceGUI:RegisterWidgetType(controlType, constructor, internal.AUTOCOMPLETE_CONTROL_VERSION)
end

function internal.RegisterAutocompleteControl()
    if not internal.AceGUI or type(KCDM.Autocomplete) ~= "table" or type(KCDM.Autocomplete.Create) ~= "function" then
        return
    end

    registerAutocompleteControl(
        internal.AUTOCOMPLETE_GROUP_CONTROL_TYPE,
        internal.OnGroupAutocompleteSelection,
        KCDM.Autocomplete.searchCooldowns
    )

    registerAutocompleteControl(
        internal.AUTOCOMPLETE_CHARGE_SOURCE_CONTROL_TYPE,
        internal.OnChargeSourceAutocompleteSelection,
        KCDM.Autocomplete.searchCooldowns
    )

    -- Target autocomplete uses a filtered search: hides the current source
    -- selection and any entry that would form a charge-tracking cycle.
    registerAutocompleteControl(
        internal.AUTOCOMPLETE_CHARGE_TARGET_CONTROL_TYPE,
        internal.OnChargeTargetAutocompleteSelection,
        function(searchText, limit)
            if type(internal.SearchChargeTargetCooldowns) == "function" then
                return internal.SearchChargeTargetCooldowns(searchText, limit)
            end
            return KCDM.Autocomplete.searchCooldowns(searchText, limit)
        end
    )
end

local function getOrBuildGroupsArgs()
    if not internal._cachedGroupsArgs then
        internal._cachedGroupsArgs = internal.BuildGroupsArgs and internal.BuildGroupsArgs() or {}
    end
    return internal._cachedGroupsArgs
end

local function buildOptions()
    local options = {
        name = internal.t("APP_NAME"),
        type = "group",
        childGroups = "tab",
        args = {
            general = {
                name = internal.t("CONFIG_TAB_GENERAL"),
                type = "group",
                order = 1,
                args = internal.BuildGeneralArgs and internal.BuildGeneralArgs() or {},
            },
            groups = {
                name = internal.t("CONFIG_TAB_GROUPS"),
                type = "group",
                order = 2,
                args = getOrBuildGroupsArgs(),
            },
            resourceBar = {
                name = internal.t("CONFIG_TAB_RESOURCES"),
                type = "group",
                childGroups = "tab",
                order = 3,
                args = internal.BuildResourceBarArgs and internal.BuildResourceBarArgs() or {},
            },
            castBar = {
                name = internal.t("CONFIG_TAB_CAST_BAR"),
                type = "group",
                order = 4,
                args = internal.BuildCastBarArgs and internal.BuildCastBarArgs() or {},
            },
            advanced = {
                name = internal.t("CONFIG_TAB_ADVANCED"),
                type = "group",
                order = 5,
                args = internal.BuildAdvancedArgs and internal.BuildAdvancedArgs() or {},
            },
            importExport = {
                name = internal.t("CONFIG_TAB_IMPORT_EXPORT"),
                type = "group",
                order = 7,
                args = internal.BuildImportExportArgs and internal.BuildImportExportArgs() or {},
            },
        },
    }

    if internal.BuildProfilesTab then
        local profilesTab = internal.BuildProfilesTab()
        if profilesTab then
            options.args.profiles = profilesTab
        end
    end

    return options
end

function Config.Init()
    if not internal.AceConfig or not internal.AceConfigDialog then
        internal.ShowFeedback("AceConfig-3.0 not loaded", true)
        return
    end

    if internal._initialized then
        return
    end

    internal.RegisterAutocompleteControl()
    internal.AceConfig:RegisterOptionsTable("KCDM", buildOptions)
    internal.AceConfigDialog:AddToBlizOptions("KCDM", "KCDM")

    local ACD = internal.AceConfigDialog
    local originalOpen = type(ACD) == "table" and rawget(ACD, "Open") or nil
    if type(originalOpen) ~= "function" then
        internal._initialized = true
        return
    end
    local kcdmDialogOpen = false

    ACD.Open = function(_, appName, ...)
        local dialog = ACD
        if appName == "KCDM" then
            if kcdmDialogOpen then
                return
            end
            kcdmDialogOpen = true
            local result = originalOpen(dialog, appName, ...)
            kcdmDialogOpen = false
            return result
        end
        return originalOpen(dialog, appName, ...)
    end

    internal._initialized = true
end

function Config.Open()
    if internal.AceConfigDialog then
        internal.AceConfigDialog:Open("KCDM")
    end
end

function Config.RefreshEntryList()
    internal.RefreshConfigUI()
end

Config._internal = internal
KCDM.Config = Config
