describe("ResourceBar and CastBar configuration #unit #config #bars", function()
    local mock, loader

    local function loadConfig()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        return KCDM
    end

    local function loadOptionsWithBars(enabled)
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        if enabled then
            local db = KCDM.DB.Get()
            db.castBar = db.castBar or {}
            db.castBar.enabled = true
            db.secondaryResourceBar = db.secondaryResourceBar or {}
            db.secondaryResourceBar.enabled = true
            db.healthBar = db.healthBar or {}
            db.healthBar.enabled = true
        end

        KCDM.Config.Init()
        local registry = _G.LibStub("AceConfigRegistry-3.0")
        local options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")
        return KCDM, options
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    describe("ResourceBar", function()
        it("stores match anchor width setting", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.secondaryResourceBar = db.secondaryResourceBar or {}
            db.secondaryResourceBar.matchAnchorWidth = true

            assert.is_true(db.secondaryResourceBar.matchAnchorWidth)
        end)

        it("stores width value", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.secondaryResourceBar = db.secondaryResourceBar or {}
            db.secondaryResourceBar.width = 250

            assert.are.equal(250, db.secondaryResourceBar.width)
        end)

        it("stores label format", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.secondaryResourceBar = db.secondaryResourceBar or {}
            db.secondaryResourceBar.text = db.secondaryResourceBar.text or {}
            db.secondaryResourceBar.text.main = db.secondaryResourceBar.text.main or {}
            db.secondaryResourceBar.text.main.labelFormat = "percentage"

            assert.are.equal("percentage", db.secondaryResourceBar.text.main.labelFormat)
        end)

        it("stores additional label format", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.secondaryResourceBar = db.secondaryResourceBar or {}
            db.secondaryResourceBar.text = db.secondaryResourceBar.text or {}
            db.secondaryResourceBar.text.additional = db.secondaryResourceBar.text.additional or {}
            db.secondaryResourceBar.text.additional.labelFormat = "missing"

            assert.are.equal("missing", db.secondaryResourceBar.text.additional.labelFormat)
        end)
    end)

    describe("ResourceBar Primary", function()
        it("stores enabled state for primary resource bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.primaryResourceBar = db.primaryResourceBar or {}
            db.primaryResourceBar.enabled = true

            assert.is_true(db.primaryResourceBar.enabled)
        end)

        it("stores label format for primary resource bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.primaryResourceBar = db.primaryResourceBar or {}
            db.primaryResourceBar.text = db.primaryResourceBar.text or {}
            db.primaryResourceBar.text.main = db.primaryResourceBar.text.main or {}
            db.primaryResourceBar.text.main.labelFormat = "current"

            assert.are.equal("current", db.primaryResourceBar.text.main.labelFormat)
        end)
    end)

    describe("HealthBar", function()
        it("stores enabled state for health bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.healthBar = db.healthBar or {}
            db.healthBar.enabled = true

            assert.is_true(db.healthBar.enabled)
        end)

        it("stores label format for health bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.healthBar = db.healthBar or {}
            db.healthBar.text = db.healthBar.text or {}
            db.healthBar.text.main = db.healthBar.text.main or {}
            db.healthBar.text.main.labelFormat = "percentage"

            assert.are.equal("percentage", db.healthBar.text.main.labelFormat)
        end)

        it("stores absorb direction for health bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.healthBar = db.healthBar or {}
            db.healthBar.absorb = db.healthBar.absorb or {}
            db.healthBar.absorb.mode = "right"

            assert.are.equal("right", db.healthBar.absorb.mode)
        end)

        it("stores absorb texture and color for health bar", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.healthBar = db.healthBar or {}
            db.healthBar.absorb = db.healthBar.absorb or {}
            db.healthBar.absorb.texture = "Solid"
            db.healthBar.absorb.color = { r = 0.5, g = 0.8, b = 1, a = 0.7 }

            assert.are.equal("Solid", db.healthBar.absorb.texture)
            assert.are.same({ r = 0.5, g = 0.8, b = 1, a = 0.7 }, db.healthBar.absorb.color)
        end)
    end)

    describe("CastBar", function()
        it("stores visibility mode", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.castBar = db.castBar or {}
            db.castBar.visibilityMode = "onCast"

            assert.are.equal("onCast", db.castBar.visibilityMode)
        end)

        it("stores texture setting", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.castBar = db.castBar or {}
            db.castBar.texture = "Solid"

            assert.are.equal("Solid", db.castBar.texture)
        end)
    end)

    describe("enabled toggle hidden/show without RefreshConfigUI", function()
        it("hides Secondary ResourceBar sections when disabled", function()
            local _, options = loadOptionsWithBars(false)
            local rb = options.args.resourceBar.args.secondary.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_not_nil(rb.mainTextGroup)
            assert.is_not_nil(rb.additionalTextGroup)
            assert.is_true(rb.layoutGroup.hidden())
            assert.is_true(rb.appearanceGroup.hidden())
            assert.is_true(rb.mainTextGroup.hidden())
            assert.is_true(rb.additionalTextGroup.hidden())
        end)

        it("shows Secondary ResourceBar sections when enabled", function()
            local _, options = loadOptionsWithBars(true)
            local rb = options.args.resourceBar.args.secondary.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_not_nil(rb.mainTextGroup)
            assert.is_not_nil(rb.additionalTextGroup)
            assert.is_false(rb.layoutGroup.hidden())
            assert.is_false(rb.appearanceGroup.hidden())
            assert.is_false(rb.mainTextGroup.hidden())
            assert.is_false(rb.additionalTextGroup.hidden())
        end)

        it("hides Primary ResourceBar sections when disabled", function()
            local _, options = loadOptionsWithBars(false)
            local rb = options.args.resourceBar.args.primary.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_true(rb.layoutGroup.hidden())
            assert.is_true(rb.appearanceGroup.hidden())
        end)

        it("shows Primary ResourceBar sections when enabled", function()
            local KCDM = loadConfig()
            local db = KCDM.DB.Get()
            db.primaryResourceBar = db.primaryResourceBar or {}
            db.primaryResourceBar.enabled = true

            KCDM.Config.Init()
            local registry = _G.LibStub("AceConfigRegistry-3.0")
            local options = registry:GetOptionsTable("KCDM", "dialog", "KCDMTest")
            local rb = options.args.resourceBar.args.primary.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_false(rb.layoutGroup.hidden())
            assert.is_false(rb.appearanceGroup.hidden())
        end)

        it("hides HealthBar sections when disabled", function()
            local _, options = loadOptionsWithBars(false)
            local rb = options.args.resourceBar.args.health.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_true(rb.layoutGroup.hidden())
            assert.is_true(rb.appearanceGroup.hidden())
        end)

        it("shows HealthBar sections when enabled", function()
            local _, options = loadOptionsWithBars(true)
            local rb = options.args.resourceBar.args.health.args

            assert.is_not_nil(rb.enabled)
            assert.is_not_nil(rb.layoutGroup)
            assert.is_not_nil(rb.appearanceGroup)
            assert.is_false(rb.layoutGroup.hidden())
            assert.is_false(rb.appearanceGroup.hidden())
        end)

        it("hides CastBar sections when disabled", function()
            local _, options = loadOptionsWithBars(false)
            local cb = options.args.castBar.args

            assert.is_not_nil(cb.enabled)
            assert.is_not_nil(cb.layoutGroup)
            assert.is_not_nil(cb.displayGroup)
            assert.is_not_nil(cb.textGroup)
            assert.is_true(cb.layoutGroup.hidden())
            assert.is_true(cb.displayGroup.hidden())
            assert.is_true(cb.textGroup.hidden())
        end)

        it("shows CastBar sections when enabled", function()
            local _, options = loadOptionsWithBars(true)
            local cb = options.args.castBar.args

            assert.is_not_nil(cb.enabled)
            assert.is_not_nil(cb.layoutGroup)
            assert.is_not_nil(cb.displayGroup)
            assert.is_not_nil(cb.textGroup)
            assert.is_false(cb.layoutGroup.hidden())
            assert.is_false(cb.displayGroup.hidden())
            assert.is_false(cb.textGroup.hidden())
        end)

        it("Secondary ResourceBar enabled toggle does NOT trigger RefreshConfigUI", function()
            local KCDM, options = loadOptionsWithBars(false)
            local internal = KCDM.Config._internal
            local refreshConfigUICalls = 0
            local originalRefreshConfigUI = internal.RefreshConfigUI
            local originalResourceBarUI = KCDM.UI.ResourceBar

            internal.RefreshConfigUI = function()
                refreshConfigUICalls = refreshConfigUICalls + 1
            end
            KCDM.UI.ResourceBar = { Refresh = function() end }

            options.args.resourceBar.args.secondary.args.enabled.set(nil, true)

            assert.are.equal(0, refreshConfigUICalls)
            assert.is_true(KCDM.DB.Get().secondaryResourceBar.enabled)
            assert.is_false(options.args.resourceBar.args.secondary.args.layoutGroup.hidden())

            internal.RefreshConfigUI = originalRefreshConfigUI
            KCDM.UI.ResourceBar = originalResourceBarUI
        end)

        it("CastBar enabled toggle does NOT trigger RefreshConfigUI", function()
            local KCDM, options = loadOptionsWithBars(false)
            local internal = KCDM.Config._internal
            local refreshConfigUICalls = 0
            local originalRefreshConfigUI = internal.RefreshConfigUI
            local originalCastBarUI = KCDM.UI.CastBar

            internal.RefreshConfigUI = function()
                refreshConfigUICalls = refreshConfigUICalls + 1
            end
            KCDM.UI.CastBar = { Refresh = function() end }

            options.args.castBar.args.enabled.set(nil, true)

            assert.are.equal(0, refreshConfigUICalls)
            assert.is_true(KCDM.DB.Get().castBar.enabled)
            assert.is_false(options.args.castBar.args.layoutGroup.hidden())

            internal.RefreshConfigUI = originalRefreshConfigUI
            KCDM.UI.CastBar = originalCastBarUI
        end)

        it("toggling Secondary ResourceBar enabled updates hidden state", function()
            local KCDM, options = loadOptionsWithBars(false)
            local rb = options.args.resourceBar.args.secondary.args

            assert.is_true(rb.layoutGroup.hidden())
            assert.is_true(rb.appearanceGroup.hidden())

            KCDM.DB.Get().secondaryResourceBar = KCDM.DB.Get().secondaryResourceBar or {}
            KCDM.DB.Get().secondaryResourceBar.enabled = true

            assert.is_false(rb.layoutGroup.hidden())
            assert.is_false(rb.appearanceGroup.hidden())

            KCDM.DB.Get().secondaryResourceBar.enabled = false

            assert.is_true(rb.layoutGroup.hidden())
            assert.is_true(rb.appearanceGroup.hidden())
        end)

        it("toggling CastBar enabled updates hidden state", function()
            local KCDM, options = loadOptionsWithBars(false)
            local cb = options.args.castBar.args

            assert.is_true(cb.layoutGroup.hidden())
            assert.is_true(cb.displayGroup.hidden())
            assert.is_true(cb.textGroup.hidden())

            KCDM.DB.Get().castBar = KCDM.DB.Get().castBar or {}
            KCDM.DB.Get().castBar.enabled = true

            assert.is_false(cb.layoutGroup.hidden())
            assert.is_false(cb.displayGroup.hidden())
            assert.is_false(cb.textGroup.hidden())

            KCDM.DB.Get().castBar.enabled = false

            assert.is_true(cb.layoutGroup.hidden())
            assert.is_true(cb.displayGroup.hidden())
            assert.is_true(cb.textGroup.hidden())
        end)
    end)
end)
