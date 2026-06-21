---@diagnostic disable: need-check-nil
describe("Config module options #unit", function()
    local mock, loader

    local function hasEntryKey(entryKeys, expectedKey)
        if type(entryKeys) ~= "table" then
            return false
        end

        for _, key in ipairs(entryKeys) do
            if key == expectedKey then
                return true
            end
        end

        return false
    end

    local function loadOptions()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.Config.Init()

        local registry = _G.LibStub("AceConfigRegistry-3.0")
        assert(registry ~= nil)
        local options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")
        return KCDM, options
    end

    local function loadOptionsWithUI()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        KCDM.Config.Init()

        local registry = _G.LibStub("AceConfigRegistry-3.0")
        assert(registry ~= nil)
        local options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")
        return KCDM, options
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("removes deprecated group options", function()
        local _, options = loadOptions()
        local groupArgs = options.args.groups.args

        assert(groupArgs.alignment == nil)
        assert(groupArgs.showCharges == nil)
        assert(groupArgs.showSeconds == nil)
    end)

    it("filters missing anchor parent frames", function()
        local _, options = loadOptions()
        local values = options.args.groups.args.layoutGroup.args.anchorParent.values()

        assert(values["FRAME:PlayerFrame"] == nil)
        assert(values.SCREEN_CENTER == "Screen Center")
    end)

    it("keeps init idempotent across repeated calls", function()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.Config.Init()

        local aceConfigDialog = KCDM.Config._internal.AceConfigDialog
        local firstOpen = aceConfigDialog and aceConfigDialog.Open

        KCDM.Config.Init()

        assert.are.equal(firstOpen, aceConfigDialog and aceConfigDialog.Open)

        local registry = _G.LibStub("AceConfigRegistry-3.0")
        assert(registry:GetOptionsTable("KCDM", "dialog", "KCDMTest") ~= nil)
    end)

    it("writes display icon size and visibility mode to group config", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args
        groupArgs.displayGroup.args.iconSize.set(nil, 42)
        -- visibilityMode is inside visibilityTextureRow row widget
        groupArgs.displayGroup.args.visibilityTextureRow.arg[1].set("inCombat")

        local group = KCDM.DB.Groups.Get(1)
        assert(group.display.iconSize == 42)
        assert(group.visibilityMode == "inCombat")
    end)

    it("writes layout offsets and frame strata to group anchor", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args
        groupArgs.layoutGroup.args.offsetX.set(nil, 123)
        groupArgs.layoutGroup.args.offsetY.set(nil, -45)
        groupArgs.layoutGroup.args.frameStrata.set(nil, "HIGH")

        local group = KCDM.DB.Groups.Get(1)
        assert(group.anchor.offsetX == 123)
        assert(group.anchor.offsetY == -45)
        assert(group.anchor.frameStrata == "HIGH")
    end)

    it("writes cooldown text font size to group text config", function()
        local KCDM, options = loadOptions()
        options.args.groups.args.cooldownTextGroup.args.fontSize.set(nil, 18)

        local group = KCDM.DB.Groups.Get(1)
        assert(group.text.primaryText.fontSize == 18)
    end)

    it("does not expose deprecated stock CDM general toggle", function()
        local _, options = loadOptions()
        local miscGroup = options.args.general.args.miscGroup
        if not miscGroup then
            assert.is_true(true)
            return
        end
        local miscArgs = miscGroup.args

        assert.is_nil(miscArgs.disableStockCDM)
    end)

    it("adds selected cooldown using full selection payload with pet unit", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args
        local internal = KCDM.Config._internal

        internal._selectedGroupCooldown = {
            type = "spell",
            id = 987654,
            unit = "pet",
            name = "Test Pet Spell",
        }

        groupArgs.addCooldownBtn.func()

        local group = KCDM.DB.Groups.Get(1)
        assert.is_true(hasEntryKey(group.classEntries and group.classEntries["WARRIOR"] or {}, "spell:987654:pet"))
        assert.is_nil(internal._selectedGroupCooldown)
    end)

    it("adds selected item as item entry from selection payload", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args
        local internal = KCDM.Config._internal

        internal._selectedGroupCooldown = {
            type = "item",
            id = 876543,
            name = "Test Item",
            unit = "player",
        }

        groupArgs.addCooldownBtn.func()

        local group = KCDM.DB.Groups.Get(1)
        assert.is_true(hasEntryKey(group.classEntries and group.classEntries["WARRIOR"] or {}, "item:876543:player"))
        assert.is_false(hasEntryKey(group.classEntries and group.classEntries["WARRIOR"] or {}, "spell:876543:player"))
        assert.is_nil(internal._selectedGroupCooldown)
    end)

    it("routes autocomplete selections via explicit handlers", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        internal._selectedGroupCooldown = nil
        internal._selectedChargeSource = nil
        internal._selectedChargeTarget = nil

        internal.OnGroupAutocompleteSelection({ type = "item", id = 100, unit = "player" })
        internal.OnChargeSourceAutocompleteSelection({ type = "spell", id = 200, unit = "pet" })
        internal.OnChargeTargetAutocompleteSelection({ type = "spell", id = 300, unit = "player" })

        assert.are.same(100, internal._selectedGroupCooldown.id)
        assert.are.same(200, internal._selectedChargeSource.id)
        assert.are.same(300, internal._selectedChargeTarget.id)
    end)

    it("ignores invalid autocomplete selection payloads", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        internal._selectedGroupCooldown = nil
        internal._selectedChargeSource = nil
        internal._selectedChargeTarget = nil

        internal.OnGroupAutocompleteSelection({ type = "spell" })
        internal.OnChargeSourceAutocompleteSelection(nil)
        internal.OnChargeTargetAutocompleteSelection("bad")

        assert.is_nil(internal._selectedGroupCooldown)
        assert.is_nil(internal._selectedChargeSource)
        assert.is_nil(internal._selectedChargeTarget)
    end)

    it("clears pending group cooldown selection when group changes", function()
        local KCDM, options = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.Create("Group 2")
        internal._selectedGroupCooldown = { type = "spell", id = 12345, unit = "player" }

        options.args.groups.args.groupSelector.set(nil, 2)

        assert.is_nil(internal._selectedGroupCooldown)
    end)

    it("stores charge tracking as source/target entry keys", function()
        local KCDM, options = loadOptions()
        local internal = KCDM.Config._internal
        local advancedArgs = options.args.advanced.args.chargeTrackingGroup.args

        internal._selectedChargeSource = {
            type = "spell",
            id = 196277,
            unit = "player",
        }
        internal._selectedChargeTarget = {
            type = "spell",
            id = 296553,
            unit = "player",
        }

        advancedArgs.addProcBtn.func()

        local chargeTracking = KCDM.DB.Get().config.chargeTracking
        assert.are.same("spell:296553:player", chargeTracking["spell:196277:player"])
    end)

    describe("charge tracking guardrails", function()
        local function selectAndClickAdd(internal, advancedArgs, source, target)
            internal._selectedChargeSource = source
            internal._selectedChargeTarget = target
            advancedArgs.addChargeRow.arg[3].onClick()
        end

        it("rejects self-mapping (source == target) from addChargeRow", function()
            local KCDM, options = loadOptions()
            local internal = KCDM.Config._internal
            local advancedArgs = options.args.advanced.args.chargeTrackingGroup.args

            local same = { type = "spell", id = 196277, unit = "player" }
            selectAndClickAdd(internal, advancedArgs, same, same)

            local chargeTracking = KCDM.DB.Get().config.chargeTracking
            assert.is_nil(chargeTracking["spell:196277:player"])
        end)

        it("rejects cycle creation (A→B then B→A) from addChargeRow", function()
            local KCDM, options = loadOptions()
            local internal = KCDM.Config._internal
            local advancedArgs = options.args.advanced.args.chargeTrackingGroup.args

            local A = { type = "spell", id = 100, unit = "player" }
            local B = { type = "spell", id = 200, unit = "player" }

            selectAndClickAdd(internal, advancedArgs, A, B)
            selectAndClickAdd(internal, advancedArgs, B, A)

            local chargeTracking = KCDM.DB.Get().config.chargeTracking
            assert.are.same("spell:200:player", chargeTracking["spell:100:player"])
            assert.is_nil(chargeTracking["spell:200:player"])
        end)

        it("rejects transitive cycle (A→B→C then C→A) from addChargeRow", function()
            local KCDM, options = loadOptions()
            local internal = KCDM.Config._internal
            local advancedArgs = options.args.advanced.args.chargeTrackingGroup.args

            local A = { type = "spell", id = 100, unit = "player" }
            local B = { type = "spell", id = 200, unit = "player" }
            local C = { type = "spell", id = 300, unit = "player" }

            selectAndClickAdd(internal, advancedArgs, A, B)
            selectAndClickAdd(internal, advancedArgs, B, C)
            selectAndClickAdd(internal, advancedArgs, C, A)

            local chargeTracking = KCDM.DB.Get().config.chargeTracking
            assert.are.same("spell:200:player", chargeTracking["spell:100:player"])
            assert.are.same("spell:300:player", chargeTracking["spell:200:player"])
            assert.is_nil(chargeTracking["spell:300:player"])
        end)

        it("FilterChargeTargetResults hides source from target dropdown", function()
            local KCDM = loadOptions()
            local internal = KCDM.Config._internal

            internal._selectedChargeSource = { type = "spell", id = 100, unit = "player" }

            local results = {
                { type = "spell", id = 100, unit = "player" },
                { type = "spell", id = 200, unit = "player" },
                { type = "spell", id = 300, unit = "player" },
            }

            local filtered = internal.FilterChargeTargetResults(results)

            assert.are.equal(2, #filtered)
            for _, r in ipairs(filtered) do
                assert.is_true(r.id ~= 100)
            end
        end)

        it("FilterChargeTargetResults hides cycle creators from target dropdown", function()
            local KCDM, options = loadOptions()
            local internal = KCDM.Config._internal
            local advancedArgs = options.args.advanced.args.chargeTrackingGroup.args

            -- Seed A→B mapping
            selectAndClickAdd(internal, advancedArgs,
                { type = "spell", id = 100, unit = "player" },
                { type = "spell", id = 200, unit = "player" })

            -- Now picking source=B, target dropdown must hide A (would form B→A→B cycle)
            internal._selectedChargeSource = { type = "spell", id = 200, unit = "player" }

            local results = {
                { type = "spell", id = 100, unit = "player" }, -- A: cycle creator
                { type = "spell", id = 200, unit = "player" }, -- B: self
                { type = "spell", id = 300, unit = "player" }, -- C: safe
            }

            local filtered = internal.FilterChargeTargetResults(results)

            assert.are.equal(1, #filtered)
            assert.are.equal(300, filtered[1].id)
        end)

        it("FilterChargeTargetResults passes through when no source selected", function()
            local KCDM = loadOptions()
            local internal = KCDM.Config._internal

            internal._selectedChargeSource = nil

            local results = {
                { type = "spell", id = 100, unit = "player" },
                { type = "spell", id = 200, unit = "player" },
            }

            local filtered = internal.FilterChargeTargetResults(results)
            assert.are.equal(2, #filtered)
        end)

        it("ResolveChargeTrackingKey short-circuits self-maps written directly to DB", function()
            local KCDM = loadOptions()
            local db = KCDM.DB.Get()
            db.config.chargeTracking = {
                ["spell:100:player"] = "spell:100:player",
            }

            local resolved = KCDM.Entry.ResolveChargeTrackingKey("spell:100:player")
            assert.is_nil(resolved)
        end)

        it("GetCharges terminates on cyclic mapping without infinite recursion", function()
            local KCDM = loadOptions()
            local db = KCDM.DB.Get()
            -- Hand-edited SavedVariables cycle: A→B→A
            db.config.chargeTracking = {
                ["spell:100:player"] = "spell:200:player",
                ["spell:200:player"] = "spell:100:player",
            }

            local a = KCDM.DataStore.GetOrCreate("spell", 100, "player")
            KCDM.DataStore.GetOrCreate("spell", 200, "player")

            -- Must not infinite-loop. Value is "don't care" — just must return.
            local ok = pcall(function() a:GetCharges() end)
            assert.is_true(ok)
        end)
    end)

    -- EntrySettings gear icon + popup removed: hasAura auto-detected via CDMBridge.

    it("refreshes frames without rebuilding config UI when lock frame is toggled", function()
        local KCDM, options = loadOptionsWithUI()
        local internal = KCDM.Config._internal
        local requestRefreshCalls = 0
        local refreshConfigUICalls = 0
        local originalRequestRefresh = internal.RequestRefresh
        local originalRefreshConfigUI = internal.RefreshConfigUI

        internal.RequestRefresh = function()
            requestRefreshCalls = requestRefreshCalls + 1
        end
        internal.RefreshConfigUI = function()
            refreshConfigUICalls = refreshConfigUICalls + 1
        end

        local db = KCDM.DB.Get()
        db.locked = false
        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }

        KCDM.UI.Refresh()

        local container
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameName == "KCDMContainer" then
                container = frame
                break
            end
        end

        assert.is_truthy(container)
        assert.is_false(container._mouseEnabled)
        assert.is_true(require("tests.mocks.c_timer").runNext())
        assert.is_true(container._mouseEnabled)

        options.args.general.args.locked.set(nil, true)

        assert.is_true(KCDM.DB.Get().locked)
        assert.is_false(container._mouseEnabled)
        assert.are.equal(0, requestRefreshCalls)
        assert.are.equal(0, refreshConfigUICalls)

        options.args.general.args.locked.set(nil, false)

        assert.is_false(KCDM.DB.Get().locked)
        assert.is_false(container._mouseEnabled)
        assert.is_true(require("tests.mocks.c_timer").runNext())
        assert.is_true(container._mouseEnabled)
        assert.are.equal(0, requestRefreshCalls)
        assert.are.equal(0, refreshConfigUICalls)

        internal.RequestRefresh = originalRequestRefresh
        internal.RefreshConfigUI = originalRefreshConfigUI
    end)

    it("re-evaluates same-row disabled dependencies without rebuilding the config UI", function()
        local KCDM, options = loadOptions()

        KCDM.DB.Get().castBar = KCDM.DB.Get().castBar or {}
        KCDM.DB.Get().castBar.enabled = true
        KCDM.DB.Get().castBar.useClassColor = false
        KCDM.DB.Get().secondaryResourceBar = KCDM.DB.Get().secondaryResourceBar or {}
        KCDM.DB.Get().secondaryResourceBar.enabled = true
        KCDM.DB.Get().secondaryResourceBar.useClassColor = false
        local registry = _G.LibStub("AceConfigRegistry-3.0")
        options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")

        local internal = KCDM.Config._internal
        local refreshConfigUICalls = 0
        local originalRefreshConfigUI = internal.RefreshConfigUI
        local originalRequestRefresh = internal.RequestRefresh
        local originalCastBarUI = KCDM.UI.CastBar
        local originalResourceBarUI = KCDM.UI.ResourceBar

        internal.RefreshConfigUI = function()
            refreshConfigUICalls = refreshConfigUICalls + 1
        end
        internal.RequestRefresh = function() end
        KCDM.UI.CastBar = { Refresh = function() end }
        KCDM.UI.ResourceBar = { Refresh = function() end }

        local cases = {
            {
                name = "general cooldown text scale",
                row = function()
                    return options.args.general.args.cooldownTextGroup.args.scaleRow
                end,
                toggle = function(row)
                    row.arg[2].set(false)
                end,
                disabled = function(row)
                    return row.arg[3].disabled()
                end,
                expected = false,
            },
            {
                name = "group cooldown text scale",
                row = function()
                    return options.args.groups.args.cooldownTextGroup.args.scaleRow
                end,
                toggle = function(row)
                    row.arg[2].set(true)
                end,
                disabled = function(row)
                    return row.arg[3].disabled()
                end,
                expected = true,
            },
            {
                name = "cast bar border width",
                row = function()
                    return options.args.castBar.args.displayGroup.args.borderAndColorsRow
                end,
                toggle = function(row)
                    row.arg[1].set(0)
                end,
                disabled = function(row)
                    return row.arg[2].disabled()
                end,
                expected = true,
            },
            {
                name = "cast bar class color",
                row = function()
                    return options.args.castBar.args.displayGroup.args.barColorRow
                end,
                toggle = function(row)
                    row.arg[1].set(true)
                end,
                disabled = function(row)
                    return row.arg[2].disabled()
                end,
                expected = true,
            },
            {
                name = "resource bar border width",
                row = function()
                    return options.args.resourceBar.args.secondary.args.appearanceGroup.args.borderAndColorsRow
                end,
                toggle = function(row)
                    row.arg[1].set(0)
                end,
                disabled = function(row)
                    return row.arg[2].disabled()
                end,
                expected = true,
            },
            {
                name = "resource bar class color",
                row = function()
                    return options.args.resourceBar.args.secondary.args.appearanceGroup.args.barColorRow
                end,
                toggle = function(row)
                    row.arg[1].set(true)
                end,
                disabled = function(row)
                    return row.arg[2].disabled()
                end,
                expected = true,
            },
        }

        for _, case in ipairs(cases) do
            local row = case.row()
            assert.are.equal(not case.expected, case.disabled(row), case.name .. " before toggle")

            case.toggle(row)

            assert.are.equal(case.expected, case.disabled(row), case.name .. " after toggle")
        end

        assert.are.equal(0, refreshConfigUICalls)

        internal.RefreshConfigUI = originalRefreshConfigUI
        internal.RequestRefresh = originalRequestRefresh
        KCDM.UI.CastBar = originalCastBarUI
        KCDM.UI.ResourceBar = originalResourceBarUI
    end)

    it("refreshes only the affected size rows when match anchor width changes", function()
        local KCDM, options = loadOptions()

        KCDM.DB.Get().castBar = KCDM.DB.Get().castBar or {}
        KCDM.DB.Get().castBar.enabled = true
        KCDM.DB.Get().secondaryResourceBar = KCDM.DB.Get().secondaryResourceBar or {}
        KCDM.DB.Get().secondaryResourceBar.enabled = true
        local registry = _G.LibStub("AceConfigRegistry-3.0")
        options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")

        local internal = KCDM.Config._internal
        local refreshRowCalls = {}
        local refreshConfigUICalls = 0
        local originalRefreshRowWidget = internal.RefreshRowWidget
        local originalRefreshConfigUI = internal.RefreshConfigUI
        local originalCastBarUI = KCDM.UI.CastBar
        local originalResourceBarUI = KCDM.UI.ResourceBar

        internal.RefreshRowWidget = function(key)
            refreshRowCalls[#refreshRowCalls + 1] = key
        end
        internal.RefreshConfigUI = function()
            refreshConfigUICalls = refreshConfigUICalls + 1
        end
        KCDM.UI.CastBar = nil
        KCDM.UI.ResourceBar = nil

        options.args.resourceBar.args.secondary.args.appearanceGroup.args.matchWidthRow.arg[1].set(true)
        options.args.castBar.args.displayGroup.args.matchWidthRow.arg[1].set(true)

        assert.is_true(options.args.resourceBar.args.secondary.args.appearanceGroup.args.sizeRow.arg[1].disabled())
        assert.is_true(options.args.castBar.args.displayGroup.args.sizeRow.arg[1].disabled())

        assert.are.same({ "secondaryResourceBarSizeRow", "castBarSizeRow" }, refreshRowCalls)
        assert.is_true(KCDM.DB.Get().secondaryResourceBar.matchAnchorWidth)
        assert.is_true(KCDM.DB.Get().castBar.matchAnchorWidth)
        assert.are.equal(0, refreshConfigUICalls)

        internal.RefreshRowWidget = originalRefreshRowWidget
        internal.RefreshConfigUI = originalRefreshConfigUI
        KCDM.UI.CastBar = originalCastBarUI
        KCDM.UI.ResourceBar = originalResourceBarUI
    end)

    it("hideOffspecEntries toggle is present in groups args and defaults to false", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args

        assert.is_not_nil(groupArgs.hideOffspecEntries)
        assert.equals("toggle", groupArgs.hideOffspecEntries.type)
        assert.is_false(groupArgs.hideOffspecEntries.get())
    end)

    it("when hideOffspecEntries=true, BuildTrackedCooldownArgs skips entries filtered by SpecFilter", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "spell", 11111, "player")
        KCDM.DB.Groups.AddEntry(1, "spell", 22222, "player")

        -- Stub SpecFilter: only 11111 is visible
        KCDM.SpecFilter = {
            IsVisibleForCurrentSpec = function(entry)
                return entry.id == 11111
            end,
        }

        -- Ensure filter is enabled
        KCDM.DB.Get().hideOffspecEntries = true

        local args = {}
        internal.BuildTrackedCooldownArgs(args)

        -- Only entry1Row should exist (for spellID 11111)
        assert.is_not_nil(args.entry1Row)
        assert.is_nil(args.entry2Row)
    end)

    it("when hideOffspecEntries=false, BuildTrackedCooldownArgs shows all entries", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "spell", 11111, "player")
        KCDM.DB.Groups.AddEntry(1, "spell", 22222, "player")

        -- Stub SpecFilter that would hide 22222
        KCDM.SpecFilter = {
            IsVisibleForCurrentSpec = function(entry)
                return entry.id == 11111
            end,
        }

        -- Disable filter
        KCDM.DB.Get().hideOffspecEntries = false

        local args = {}
        internal.BuildTrackedCooldownArgs(args)

        -- Both entries should appear
        assert.is_not_nil(args.entry1Row)
        assert.is_not_nil(args.entry2Row)
    end)

    it("item entries always shown when hideOffspecEntries=true", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "item", 99999, "player")

        -- SpecFilter returns true for items (as per module contract)
        KCDM.SpecFilter = {
            IsVisibleForCurrentSpec = function(entry)
                return entry.type == "item"
            end,
        }
        KCDM.DB.Get().hideOffspecEntries = true

        local args = {}
        internal.BuildTrackedCooldownArgs(args)

        assert.is_not_nil(args.entry1Row)
    end)

    it("hideOffspecEntries toggle can be checked and value persists", function()
        local KCDM, options = loadOptions()
        local groupArgs = options.args.groups.args
        local toggle = groupArgs.hideOffspecEntries

        -- Default: false (unchecked)
        assert.is_false(toggle.get())

        -- Check
        toggle.set(nil, true)
        assert.is_true(toggle.get())
        assert.is_true(KCDM.DB.Get().hideOffspecEntries)

        -- Uncheck
        toggle.set(nil, false)
        assert.is_false(toggle.get(),
            "setting false must persist — toggle should now be unchecked")
        assert.is_false(KCDM.DB.Get().hideOffspecEntries)

        -- Re-check
        toggle.set(nil, true)
        assert.is_true(toggle.get())
        assert.is_true(KCDM.DB.Get().hideOffspecEntries)
    end)

    it("renaming a group calls RefreshConfigUI to update dropdown", function()
        local KCDM, options = loadOptions()
        local internal = KCDM.Config._internal
        local groupArgs = options.args.groups.args

        local refreshConfigUICalls = 0
        local origRefreshConfigUI = internal.RefreshConfigUI

        internal.RefreshConfigUI = function()
            refreshConfigUICalls = refreshConfigUICalls + 1
        end

        -- Use the hidden groupName input set handler (AceConfig path)
        groupArgs.groupName.set(nil, "NewName")

        assert.equals(1, refreshConfigUICalls)

        internal.RefreshConfigUI = origRefreshConfigUI
    end)

    it("renaming a group schedules config refresh to update dropdown", function()
        local KCDM, options = loadOptions()
        local internal = KCDM.Config._internal
        local groupArgs = options.args.groups.args

        internal._configRefreshPending = nil

        groupArgs.groupName.set(nil, "AnotherName")

        -- RefreshConfigUI schedules an async cache clear + NotifyChange
        assert.is_true(internal._configRefreshPending == true)
    end)

    it("entry row label onEnter calls SetSpellByID for spell entries", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "spell", 12345, "player")
        local entries = KCDM.DB.Groups.GetEntries(1)
        local rowData = internal.BuildEntryRowData(entries[1], 1)

        local labelSpec = rowData[1]
        assert.is_function(labelSpec.onEnter)

        local tooltipCalls = {}
        _G.GameTooltip = {
            SetOwner  = function(_, owner, anchor) tooltipCalls[#tooltipCalls+1] = {fn="SetOwner", anchor=anchor} end,
            SetSpellByID = function(_, id) tooltipCalls[#tooltipCalls+1] = {fn="SetSpellByID", id=id} end,
            Show     = function(_) tooltipCalls[#tooltipCalls+1] = {fn="Show"} end,
        }

        labelSpec.onEnter()

        assert.equals("SetOwner",    tooltipCalls[1].fn)
        assert.equals("SetSpellByID", tooltipCalls[2].fn)
        assert.equals(12345,          tooltipCalls[2].id)
        assert.equals("Show",         tooltipCalls[3].fn)
        _G.GameTooltip = nil
    end)

    it("entry row label onEnter calls SetItemByID for item entries", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "item", 99999, "player")
        local entries = KCDM.DB.Groups.GetEntries(1)
        local rowData = internal.BuildEntryRowData(entries[1], 1)

        local labelSpec = rowData[1]

        local tooltipCalls = {}
        _G.GameTooltip = {
            SetOwner    = function(_, owner, anchor) tooltipCalls[#tooltipCalls+1] = {fn="SetOwner"} end,
            SetItemByID = function(_, id) tooltipCalls[#tooltipCalls+1] = {fn="SetItemByID", id=id} end,
            Show        = function(_) tooltipCalls[#tooltipCalls+1] = {fn="Show"} end,
        }

        labelSpec.onEnter()

        assert.equals("SetItemByID", tooltipCalls[2].fn)
        assert.equals(99999,         tooltipCalls[2].id)
        _G.GameTooltip = nil
    end)

    it("entry row label onEnter calls SetSpellByID for spell entries on target", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "spell", 55555, "target")
        local entries = KCDM.DB.Groups.GetEntries(1)
        local rowData = internal.BuildEntryRowData(entries[1], 1)

        local labelSpec = rowData[1]

        local spellID
        _G.GameTooltip = {
            SetOwner     = function() end,
            SetSpellByID = function(_, id) spellID = id end,
            Show         = function() end,
        }

        labelSpec.onEnter()
        assert.equals(55555, spellID)
        _G.GameTooltip = nil
    end)

    it("entry row label onLeave hides GameTooltip", function()
        local KCDM = loadOptions()
        local internal = KCDM.Config._internal

        KCDM.DB.Groups.AddEntry(1, "spell", 12345, "player")
        local entries = KCDM.DB.Groups.GetEntries(1)
        local rowData = internal.BuildEntryRowData(entries[1], 1)

        local labelSpec = rowData[1]
        assert.is_function(labelSpec.onLeave)

        local hidden = false
        _G.GameTooltip = {
            Hide = function() hidden = true end,
        }

        labelSpec.onLeave()
        assert.is_true(hidden)
        _G.GameTooltip = nil
    end)

end)
