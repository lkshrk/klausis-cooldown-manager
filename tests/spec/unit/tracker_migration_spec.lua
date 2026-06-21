---@diagnostic disable: undefined-global, undefined-field
describe("ResourceBar tracker v22 migration #unit #profile #tracker", function()
    local mock, loader, Profile, KCDM
    local addonPath = "addon"

    local function bootstrap()
        loader.reset_addon()
        mock.reset()

        _G.KCDM = _G.KCDM or {}
        _G.KCDM.ProfileInternal = {
            Validation = { Bind = function() end },
            ProfileStore = { Bind = function() end },
            Codec = { Bind = function() end },
            SpecMapping = { Bind = function() end },
        }

        dofile(addonPath .. "/Libs/LibDeflate.lua")
        dofile(addonPath .. "/Libs/LibSerialize.lua")
        dofile(addonPath .. "/Core/Loader.lua")
        dofile(addonPath .. "/Core/Data/Entry.lua")
        dofile(addonPath .. "/Profile/Shared.lua")
        dofile(addonPath .. "/Profile/Defaults.lua")
        dofile(addonPath .. "/Profile/Validation.lua")
        dofile(addonPath .. "/Profile.lua")

        KCDM = _G.KCDM
        Profile = KCDM.Profile
        KCDM.ProfileInternal.Validation.Bind()
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        bootstrap()
    end)

    it("bumps profile version to 22", function()
        local default = Profile.GetDefaultProfile()
        assert.are.equal(23, default.version)
    end)

    it("seeds reverseFill + separators on a v21 profile during migration", function()
        local legacy = {
            version = 21,
            locked = true,
            activeGroupIndex = 1,
            config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
            groups = { { name = "Main", classEntries = {} } },
            primaryResourceBar = {
                enabled = true,
                text = { main = { labelFormat = "currentMax" }, additional = { labelFormat = "none" } },
            },
            secondaryResourceBar = {
                enabled = true,
                text = { main = { labelFormat = "current" }, additional = { labelFormat = "none" } },
            },
            healthBar = {
                enabled = false,
                text = { main = { labelFormat = "percentage" }, additional = { labelFormat = "none" } },
            },
        }

        local migrated = Profile.ValidateProfile(legacy)

        assert.are.equal(23, migrated.version)
        -- All bars default to normal fill direction (Blizzard convention).
        -- Reverse fill is opt-in per bar via config.
        assert.is_true(migrated.primaryResourceBar.reverseFill == false)
        assert.is_true(migrated.healthBar.reverseFill == false)
        assert.is_true(migrated.secondaryResourceBar.reverseFill == false)
        -- Legacy `drains` field scrubbed.
        assert.is_nil(migrated.primaryResourceBar.drains)
        assert.is_nil(migrated.healthBar.drains)
        assert.is_nil(migrated.secondaryResourceBar.drains)

        -- Secondary retains legacy 20% percent separators; others none.
        assert.are.equal("percent", migrated.secondaryResourceBar.separators.mode)
        assert.are.equal(20, migrated.secondaryResourceBar.separators.step)
        assert.are.equal("none", migrated.primaryResourceBar.separators.mode)
        assert.are.equal("none", migrated.healthBar.separators.mode)
    end)

    it("translates labelFormat enum to text.template during migration", function()
        local legacy = {
            version = 21,
            locked = true,
            activeGroupIndex = 1,
            config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
            groups = { { name = "Main", classEntries = {} } },
            primaryResourceBar = {
                enabled = true,
                text = { main = { labelFormat = "currentMax" }, additional = { labelFormat = "none" } },
            },
            secondaryResourceBar = {
                enabled = true,
                text = { main = { labelFormat = "current" }, additional = { labelFormat = "percentage" } },
            },
            healthBar = {
                enabled = false,
                text = { main = { labelFormat = "missing" }, additional = { labelFormat = "none" } },
            },
        }

        local migrated = Profile.ValidateProfile(legacy)

        assert.are.equal("{cur} / {max}", migrated.primaryResourceBar.text.main.template)
        assert.are.equal("", migrated.primaryResourceBar.text.additional.template)
        assert.are.equal("{cur}", migrated.secondaryResourceBar.text.main.template)
        assert.are.equal("{pct}%", migrated.secondaryResourceBar.text.additional.template)
        assert.are.equal("-{deficit}", migrated.healthBar.text.main.template)
    end)

    it("does not overwrite an existing template on re-migration", function()
        local legacy = {
            version = 21,
            locked = true,
            activeGroupIndex = 1,
            config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
            groups = { { name = "Main", classEntries = {} } },
            primaryResourceBar = {
                enabled = true,
                text = {
                    main = { labelFormat = "currentMax", template = "custom: {cur}" },
                    additional = { labelFormat = "none" },
                },
            },
            secondaryResourceBar = { enabled = false, text = { main = {}, additional = {} } },
            healthBar = { enabled = false, text = { main = {}, additional = {} } },
        }

        local migrated = Profile.ValidateProfile(legacy)
        assert.are.equal("custom: {cur}", migrated.primaryResourceBar.text.main.template)
    end)

    it("is idempotent — second validate pass preserves tracker fields", function()
        local legacy = {
            version = 21,
            locked = true,
            activeGroupIndex = 1,
            config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
            groups = { { name = "Main", classEntries = {} } },
            primaryResourceBar = { enabled = true, text = { main = {}, additional = {} } },
            secondaryResourceBar = { enabled = true, text = { main = {}, additional = {} } },
            healthBar = { enabled = true, text = { main = {}, additional = {} } },
        }

        local first = Profile.ValidateProfile(legacy)
        local firstSecondarySepMode = first.secondaryResourceBar.separators.mode
        local second = Profile.ValidateProfile(first)
        assert.are.equal(23, second.version)
        assert.are.equal(firstSecondarySepMode, second.secondaryResourceBar.separators.mode)
        assert.is_true(second.primaryResourceBar.reverseFill == false)
    end)
end)
