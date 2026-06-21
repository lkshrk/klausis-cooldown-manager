---@diagnostic disable: undefined-global, undefined-field
describe("ResourceBar drain direction #unit #resourcebar #tracker", function()
    local mock, loader

    local function setupMocks()
        _G.Enum = _G.Enum or {}
        _G.Enum.PowerType = {
            Mana = 0,
            HolyPower = 9,
            SoulShards = 7,
            ComboPoints = 4,
            Chi = 12,
            ArcaneCharges = 16,
            Essence = 19,
            Runes = 5,
            Maelstrom = 11,
        }

        rawset(_G, "GetSpecialization", function() return 1 end)
        rawset(_G, "GetSpecializationInfo", function() return 123 end)
        rawset(_G, "UnitAffectingCombat", function() return false end)
        rawset(_G, "InCombatLockdown", function() return false end)
        rawset(_G, "UnitPowerType", function() return 0 end)
        rawset(_G, "UnitPower", function(_, powerType)
            if powerType == 9 then return 3 end
            return 75
        end)
        rawset(_G, "UnitPowerMax", function(_, powerType)
            if powerType == 9 then return 5 end
            return 100
        end)
        rawset(_G, "UnitHealth", function() return 250000 end)
        rawset(_G, "UnitHealthMax", function() return 400000 end)
        rawset(_G, "UnitHealthPercent", function() return 62.5 end)
        rawset(_G, "UnitGetTotalAbsorbs", function() return nil end)
        rawset(_G, "AbbreviateLargeNumbers", function(value)
            return type(value) == "number" and tostring(value) or tostring(value)
        end)
    end

    local function loadAddon()
        loader.reset_addon()
        mock.reset()
        local KCDM = loader.load_addon()
        setupMocks()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("applies SetReverseFill(true) on StatusBar when reverseFill=true", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.primaryResourceBar.reverseFill = true

        KCDM.UI.ResourceBar.Refresh()

        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.is_true(primary.StatusBar:GetReverseFill())
    end)

    it("applies SetReverseFill(false) on StatusBar when reverseFill=false", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.secondaryResourceBar.enabled = true
        db.secondaryResourceBar.reverseFill = false

        KCDM.UI.ResourceBar.Refresh()

        local secondary = KCDM.UI.ResourceBar.GetFrameForBar("secondary")
        assert.is_false(secondary.StatusBar:GetReverseFill())
    end)

    it("propagates reverseFill flag to PredictionBar and AbsorbBar", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.healthBar.enabled = true
        db.healthBar.reverseFill = true

        KCDM.UI.ResourceBar.Refresh()

        local health = KCDM.UI.ResourceBar.GetFrameForBar("health")
        assert.is_true(health.StatusBar:GetReverseFill())
        assert.is_true(health.PredictionBar:GetReverseFill())
        assert.is_true(health.AbsorbBar:GetReverseFill())
    end)

    it("toggling reverseFill via config refresh flips reverseFill", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.primaryResourceBar.reverseFill = false
        KCDM.UI.ResourceBar.Refresh()

        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.is_false(primary.StatusBar:GetReverseFill())

        db.primaryResourceBar.reverseFill = true
        KCDM.UI.ResourceBar.Refresh()
        assert.is_true(primary.StatusBar:GetReverseFill())
    end)
end)
