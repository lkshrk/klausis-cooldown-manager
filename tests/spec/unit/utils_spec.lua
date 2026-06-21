---@diagnostic disable: undefined-global, undefined-field, duplicate-set-field
describe("Utils module #unit #utils", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    describe("getSpellInfo", function()
        it("returns spell name for valid spellID", function()
            local KCDM = loader.load_addon()
            mock.spellNames[12345] = "Arcane Blast"

            assert.equals("Arcane Blast", KCDM.Utils.GetSpellInfo(12345))
        end)

        it("returns nil when API is unavailable", function()
            local KCDM = loader.load_addon()
            local saved = _G.C_Spell
            _G.C_Spell = nil

            assert.is_nil(KCDM.Utils.GetSpellInfo(12345))

            _G.C_Spell = saved
        end)

        it("returns nil when API errors", function()
            local KCDM = loader.load_addon()
            _G.C_Spell.GetSpellName = function()
                error("api failed")
            end

            assert.is_nil(KCDM.Utils.GetSpellInfo(12345))
        end)
    end)

    describe("getItemInfo", function()
        it("returns item name for valid itemID", function()
            local KCDM = loader.load_addon()
            mock.itemNames[5512] = "Healthstone"

            local itemName = KCDM.Utils.GetItemInfo(5512)
            assert.is_string(itemName)
            assert.equals("Healthstone", itemName)
        end)

        it("returns nil when API is unavailable", function()
            local KCDM = loader.load_addon()
            local saved = _G.C_Item
            _G.C_Item = nil

            assert.is_nil(KCDM.Utils.GetItemInfo(5512))

            _G.C_Item = saved
        end)
    end)

    describe("isPositiveInteger", function()
        it("returns true for positive integers", function()
            local KCDM = loader.load_addon()

            assert.is_true(KCDM.Utils.IsPositiveInteger(1))
            assert.is_true(KCDM.Utils.IsPositiveInteger(42))
        end)

        it("returns false for zero, negatives, floats, and non-numbers", function()
            local KCDM = loader.load_addon()

            assert.is_false(KCDM.Utils.IsPositiveInteger(0))
            assert.is_false(KCDM.Utils.IsPositiveInteger(-1))
            assert.is_false(KCDM.Utils.IsPositiveInteger(3.14))
            assert.is_false(KCDM.Utils.IsPositiveInteger(nil))
            assert.is_false(KCDM.Utils.IsPositiveInteger("7"))
            assert.is_false(KCDM.Utils.IsPositiveInteger({}))
        end)
    end)

    describe("normalizeUnit", function()
        it("returns pet when input is pet", function()
            local KCDM = loader.load_addon()
            assert.equals("pet", KCDM.Utils.NormalizeUnit("pet"))
        end)

        it("returns player for non-pet inputs", function()
            local KCDM = loader.load_addon()
            assert.equals("player", KCDM.Utils.NormalizeUnit("player"))
            assert.equals("player", KCDM.Utils.NormalizeUnit("target"))
            assert.equals("player", KCDM.Utils.NormalizeUnit(nil))
        end)
    end)

    describe("t", function()
        it("returns localized value when present and non-empty", function()
            local KCDM = loader.load_addon()
            KCDM.L = {
                HELLO = "Bonjour",
            }

            assert.equals("Bonjour", KCDM.Utils.t("HELLO", "fallback"))
        end)

        it("returns fallback when key is missing", function()
            local KCDM = loader.load_addon()
            KCDM.L = {}

            assert.equals("fallback", KCDM.Utils.t("MISSING_KEY", "fallback"))
        end)

        it("returns fallback when locale table is missing", function()
            local KCDM = loader.load_addon()
            KCDM.L = nil

            assert.equals("fallback", KCDM.Utils.t("KEY", "fallback"))
            assert.equals("KEY", KCDM.Utils.t("KEY"))
        end)
    end)
end)
