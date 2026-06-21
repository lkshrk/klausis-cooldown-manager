describe("SpellIndex.GetSpellsByType #unit #petcache", function()
    local SpellIndex, mock, loader
    local spellIndex

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()

        local addon = loader.load_addon()
        addon.DB.Init()
        SpellIndex = addon.SpellIndex
        spellIndex = SpellIndex.GetInstance()
        spellIndex:Reset()
    end)

    describe("GetSpellsByType - retrieving spells by type", function()
        it("returns pet spells when filtering by type 'spell' and unit 'pet'", function()
            mock.numPetSpells = 2
            mock.spellBookItems = {
                [1] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    spellID = 11111,
                    isPassive = false,
                    name = "Pet Attack",
                },
                [2] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    spellID = 22222,
                    isPassive = false,
                    name = "Pet Bash",
                },
            }

            spellIndex:ScanPetSpellbook()
            local entries = spellIndex:GetSpellsByType("spell", "pet")

            assert.are.equal(2, #entries)
            local has11111, has22222 = false, false
            for _, entry in ipairs(entries) do
                if entry.id == 11111 then has11111 = true end
                if entry.id == 22222 then has22222 = true end
            end
            assert.is_true(has11111, "Expected entry with id 11111")
            assert.is_true(has22222, "Expected entry with id 22222")
        end)

        it("returns empty table when searchType is invalid", function()
            local entries = spellIndex:GetSpellsByType(nil)
            assert.are.same({}, entries)

            entries = spellIndex:GetSpellsByType(123)
            assert.are.same({}, entries)
        end)

        it("deduplicates spells with same ID", function()
            mock.numPetSpells = 2
            mock.spellBookItems = {
                [1] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    spellID = 33333,
                    isPassive = false,
                    name = "Duplicate Spell",
                },
                [2] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    spellID = 33333,
                    isPassive = false,
                    name = "Duplicate Spell",
                },
            }

            spellIndex:ScanPetSpellbook()
            local entries = spellIndex:GetSpellsByType("spell", "pet")

            assert.are.equal(1, #entries)
            assert.are.same(33333, entries[1].id)
        end)

        it("resolves pet spells from actionID when spellID is absent", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    actionID = 44444,
                    spellID = nil,
                    isPassive = false,
                    name = "Pet Action Spell",
                },
            }

            spellIndex:ScanPetSpellbook()
            local entries = spellIndex:GetSpellsByType("spell", "pet")

            assert.are.equal(1, #entries)
            assert.are.same(44444, entries[1].id)
        end)

        it("keeps present pet spellIDs from spellbook info", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    actionID = 44444,
                    spellID = 44444,
                    isPassive = false,
                    name = "Pet Base Spell",
                },
            }

            spellIndex:ScanPetSpellbook()
            local entries = spellIndex:GetSpellsByType("spell", "pet")

            assert.are.equal(1, #entries)
            assert.are.same(44444, entries[1].id)
        end)
    end)

    describe("GetSpellsByType - unit filtering", function()
        it("filters by unit when provided", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    spellID = 44444,
                    isPassive = false,
                    name = "Pet Skill",
                },
            }

            spellIndex:ScanPetSpellbook()
            local petEntries = spellIndex:GetSpellsByType("spell", "pet")
            local playerEntries = spellIndex:GetSpellsByType("spell", "player")

            assert.are.equal(1, #petEntries)
            assert.are.equal(0, #playerEntries)
        end)
    end)
end)
