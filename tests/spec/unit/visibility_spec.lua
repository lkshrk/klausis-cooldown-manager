describe("Visibility service #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("returns false from IsMounted when IsMounted is nil", function()
        local KCDM = loader.load_addon()
        rawset(_G, "IsMounted", nil)

        assert(KCDM.Visibility.IsMounted() == false)
    end)

    it("returns false from IsMounted when IsMounted returns false", function()
        local KCDM = loader.load_addon()
        rawset(_G, "IsMounted", function()
            return false
        end)

        assert(KCDM.Visibility.IsMounted() == false)
    end)

    it("returns true from IsMounted when IsMounted returns true", function()
        local KCDM = loader.load_addon()
        rawset(_G, "IsMounted", function()
            return true
        end)

        assert(KCDM.Visibility.IsMounted() == true)
    end)

    it("returns false from IsInVehicle when both vehicle APIs are missing", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitInVehicle", nil)
        rawset(_G, "HasVehicleUI", nil)

        assert(KCDM.Visibility.IsInVehicle() == false)
    end)

    it("returns true from IsInVehicle when UnitInVehicle returns true", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitInVehicle", function(unit)
            return unit == "player"
        end)
        rawset(_G, "HasVehicleUI", function()
            return false
        end)

        assert(KCDM.Visibility.IsInVehicle() == true)
    end)

    it("returns true from IsInVehicle when HasVehicleUI returns true", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitInVehicle", function()
            return false
        end)
        rawset(_G, "HasVehicleUI", function()
            return true
        end)

        assert(KCDM.Visibility.IsInVehicle() == true)
    end)

    it("returns false from HasTarget when UnitExists is nil", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitExists", nil)

        assert(KCDM.Visibility.HasTarget() == false)
    end)

    it("returns true from HasTarget when UnitExists returns true for target", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitExists", function(unit)
            return unit == "target"
        end)

        assert(KCDM.Visibility.HasTarget() == true)
    end)

    it("returns false from InCombat when UnitAffectingCombat is nil", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitAffectingCombat", nil)

        assert(KCDM.Visibility.InCombat() == false)
    end)

    it("returns true from InCombat when UnitAffectingCombat returns true for player", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitAffectingCombat", function(unit)
            return unit == "player"
        end)

        assert(KCDM.Visibility.InCombat() == true)
    end)

    it("returns false from InCombatLockdown when InCombatLockdown is nil", function()
        local KCDM = loader.load_addon()
        rawset(_G, "InCombatLockdown", nil)

        assert(KCDM.Visibility.InCombatLockdown() == false)
    end)

    it("returns false from CheckMode for never", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Visibility.CheckMode("never") == false)
    end)

    it("returns true from CheckMode for always", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Visibility.CheckMode("always") == true)
    end)

    it("returns false from CheckMode withTarget when there is no target and no combat", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitExists", function()
            return false
        end)
        rawset(_G, "UnitAffectingCombat", function()
            return false
        end)

        assert(KCDM.Visibility.CheckMode("withTarget") == false)
    end)

    it("returns true from CheckMode withTarget when a target exists", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitExists", function(unit)
            return unit == "target"
        end)
        rawset(_G, "UnitAffectingCombat", function()
            return false
        end)

        assert(KCDM.Visibility.CheckMode("withTarget") == true)
    end)

    it("returns true from CheckMode withTarget when the player is in combat", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitExists", function()
            return false
        end)
        rawset(_G, "UnitAffectingCombat", function(unit)
            return unit == "player"
        end)

        assert(KCDM.Visibility.CheckMode("withTarget") == true)
    end)

    it("returns false from CheckMode inCombat when the player is not in combat", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitAffectingCombat", function()
            return false
        end)

        assert(KCDM.Visibility.CheckMode("inCombat") == false)
    end)

    it("returns true from CheckMode inCombat when the player is in combat", function()
        local KCDM = loader.load_addon()
        rawset(_G, "UnitAffectingCombat", function(unit)
            return unit == "player"
        end)

        assert(KCDM.Visibility.CheckMode("inCombat") == true)
    end)

    it("falls through to true from CheckMode for unknown values", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Visibility.CheckMode("unknown") == true)
    end)
end)
