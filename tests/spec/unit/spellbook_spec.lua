describe("Spellbook API module #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    describe("ResolveSpellBookSpellID", function()
        it("returns nil for non-table info", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spellbook.ResolveSpellBookSpellID(nil, "invalid") == nil)
        end)

        it("returns nil when spellID is 0 or negative", function()
            local KCDM = loader.load_addon()

            assert(KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = 0 }) == nil)
            assert(KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = -1 }) == nil)
        end)

        it("returns nil when the actionID fallback is also invalid", function()
            local KCDM = loader.load_addon()
            local result = KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = 0, actionID = -5 })

            assert(result == nil)
        end)

        it("returns spellID from info.spellID", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = 12345, actionID = 99999 }) == 12345)
        end)

        it("falls back to info.actionID when spellID is invalid", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = 0, actionID = 67890 }) == 67890)
        end)

        it("returns nil for secret spellID values", function()
            local KCDM = loader.load_addon()

            local result = KCDM.Spellbook.ResolveSpellBookSpellID(nil, { spellID = mock.makeSecretNumber(12345) })

            assert(result == nil)
        end)
    end)

    describe("spellbook wrappers", function()
        it("returns the number of skill lines", function()
            local KCDM = loader.load_addon()

            rawset(_G.C_SpellBook, "GetNumSpellBookSkillLines", function()
                return 4
            end)

            assert(KCDM.Spellbook.GetNumSkillLines() == 4)
        end)

        it("returns nil for non-numeric skill line index", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spellbook.GetSkillLineInfo("invalid") == nil)
        end)

        it("returns nil for non-numeric spellbook item index", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spellbook.GetItemInfo("invalid") == nil)
        end)

        it("returns the HasPetSpells value from the mock", function()
            local KCDM = loader.load_addon()

            mock.numPetSpells = 3

            assert(KCDM.Spellbook.HasPetSpells() == 3)
        end)

        it("uses the pet bank enum for GetPetSpellBookItemInfo", function()
            local KCDM = loader.load_addon()
            local petBank = _G.Enum.SpellBookSpellBank.Pet

            mock.spellBookItemsByBank[petBank] = {
                [1] = {
                    spellID = 12345,
                    actionID = 54321,
                    name = "Bite",
                    itemType = _G.Enum.SpellBookItemType.PetAction,
                },
            }

            local info = KCDM.Spellbook.GetPetSpellBookItemInfo(1)

            assert(info ~= nil)
            assert(info.spellID == 12345)
            assert(info.actionID == 54321)
            assert(info.name == "Bite")
            assert(info.itemType == _G.Enum.SpellBookItemType.PetAction)
        end)

        it("returns nil for non-numeric pet autocast spellID", function()
            local KCDM = loader.load_addon()

            local allowed, enabled = KCDM.Spellbook.GetPetSpellAutoCastBySpellID("invalid")

            assert(allowed == nil)
            assert(enabled == nil)
        end)
    end)
end)
