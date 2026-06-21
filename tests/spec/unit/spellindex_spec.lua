describe("SpellIndex module #unit", function()
    local SpellIndex, mock, loader
    local spellIndex

    local function containsItemID(results, itemID)
        for _, result in ipairs(results) do
            if result.id == itemID then
                return true
            end
        end
        return false
    end

    local function containsTypedID(results, entryType, entryID)
        for _, result in ipairs(results) do
            if result.type == entryType and result.id == entryID then
                return true
            end
        end
        return false
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()

        local addon = loader.load_addon()
        SpellIndex = addon.SpellIndex
        spellIndex = SpellIndex.GetInstance()
        spellIndex:Reset()
    end)

    it("searches both bag and equipped items", function()
        mock.itemSpells[5512] = "Use: Restores health"
        mock.containerBags[0] = {
            [1] = {
                itemID = 5512,
                itemName = "Healthstone",
                iconFileID = 134400,
            },
        }
        mock.itemSpells[224464] = "Use: Charge"
        mock.inventoryItems[13] = 224464
        mock.itemNames[224464] = "Big Charge Item"
        mock.itemIcons[224464] = 134400

        spellIndex:BuildItemCache()

        local bagMatches = spellIndex:SearchItems("Health", 20)
        local equippedMatches = spellIndex:SearchItems("Big", 20)
        local allMatches = spellIndex:SearchAll("Big", 20)

        assert(containsItemID(bagMatches, 5512) == true)
        assert(containsItemID(equippedMatches, 224464) == true)
        assert(containsTypedID(allMatches, "item", 224464) == true)
    end)

    it("skips equipped items when C_Item cannot provide a name", function()
        mock.itemSpells[224464] = "Use: Charge"
        mock.inventoryItems[13] = 224464
        mock.itemNames[224464] = nil
        mock.itemIcons[224464] = 134400

        spellIndex:BuildItemCache()

        local matches = spellIndex:SearchItems("Item", 20)
        assert(containsItemID(matches, 224464) == false)
    end)

    it("searches items case-insensitively and honors result limits", function()
        mock.itemSpells[5512] = "Use: Restores health"
        mock.itemSpells[171267] = "Use: Restores health"
        mock.itemSpells[224464] = "Use: Charge"
        mock.containerBags[0] = {
            [1] = {
                itemID = 5512,
                itemName = "Healthstone",
                iconFileID = 134400,
            },
            [2] = {
                itemID = 171267,
                itemName = "Spiritual Healing Potion",
                iconFileID = 3566855,
            },
        }
        mock.inventoryItems[13] = 224464
        mock.itemNames[224464] = "Big Stone Trinket"
        mock.itemIcons[224464] = 134400

        spellIndex:BuildItemCache()

        local matches = spellIndex:SearchItems("STONE", 1)
        assert(#matches == 1)
        assert(matches[1].type == "item")
    end)

    it("returns no results for search strings shorter than two characters", function()
        spellIndex:BuildItemCache()

        local itemMatches = spellIndex:SearchItems("h", 20)
        local allMatches = spellIndex:SearchAll("", 20)

        assert(#itemMatches == 0)
        assert(#allMatches == 0)
    end)

    it("indexes player spellbook spellIDs as provided by spellbook info", function()
        local banks = _G.Enum and _G.Enum.SpellBookSpellBank
        local playerBank = banks and banks.Player or 0

        _G.C_SpellBook.GetNumSpellBookSkillLines = function()
            return 1
        end
        _G.C_SpellBook.GetSpellBookSkillLineInfo = function()
            return {
                itemIndexOffset = 0,
                numSpellBookItems = 1,
                shouldHide = false,
            }
        end
        _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
            if index == 1 and bank == playerBank then
                return {
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    actionID = 12345,
                    spellID = 12345,
                    isPassive = false,
                    name = "Player Base Spell",
                    iconID = 136243,
                }
            end
            return nil
        end
        spellIndex:ScanPlayerSpellbook()
        local results = spellIndex:SearchAll("Player Base", 20)

        assert(containsTypedID(results, "spell", 12345) == true)
    end)

    describe("IsKnown cache", function()
        it("caches known and unknown player spells on lookup", function()
            mock.spellKnown[12345] = true
            mock.spellKnown[67890] = false
            spellIndex:ClearKnownCache()

            assert.is_true(spellIndex:IsKnown("spell:12345:player"))
            assert.is_false(spellIndex:IsKnown("spell:67890:player"))
            assert.are.equal(2, spellIndex:GetKnownCount())
        end)

        it("checks pet spell knowledge with pet bank", function()
            mock.spellKnown[55555] = true
            spellIndex:ClearKnownCache()

            assert.is_true(spellIndex:IsKnown("spell:55555:pet"))
            assert.are.equal(1, spellIndex:GetKnownCount())
        end)

        it("ignores non-spell entries", function()
            spellIndex:ClearKnownCache()

            assert.is_false(spellIndex:IsKnown("item:5512:player"))
            assert.are.equal(0, spellIndex:GetKnownCount())
        end)

        it("clears previous cache with ClearKnownCache", function()
            mock.spellKnown[12345] = true
            assert.is_true(spellIndex:IsKnown("spell:12345:player"))
            assert.are.equal(1, spellIndex:GetKnownCount())

            spellIndex:ClearKnownCache()
            assert.are.equal(0, spellIndex:GetKnownCount())
        end)

        it("does not clear known cache during combat", function()
            mock.spellKnown[12345] = true
            assert.is_true(spellIndex:IsKnown("spell:12345:player"))
            assert.are.equal(1, spellIndex:GetKnownCount())

            _G.InCombatLockdown = function()
                return true
            end

            spellIndex:ClearKnownCache()

            assert.are.equal(1, spellIndex:GetKnownCount())
            assert.is_true(spellIndex.knownSpells["spell:12345:player"])
        end)

        it("does not invalidate known cache from spellbook updates during combat", function()
            mock.spellKnown[12345] = true
            assert.is_true(spellIndex:IsKnown("spell:12345:player"))
            assert.are.equal(1, spellIndex:GetKnownCount())

            _G.InCombatLockdown = function()
                return true
            end

            spellIndex:OnSpellbookChanged()
            spellIndex:OnPetChanged()
            spellIndex:OnSpellLearned(12345)

            assert.are.equal(1, spellIndex:GetKnownCount())
            assert.is_true(spellIndex.knownSpells["spell:12345:player"])
        end)

        it("does not build or clear caches with ScanAll during combat", function()
            spellIndex.searchStore = {
                ["fireball (12345)"] = {
                    { id = 12345, name = "Fireball", iconID = 136243, type = "spell", unit = "player" },
                },
            }
            spellIndex.cacheBuilt = false

            mock.spellKnown[12345] = true
            assert.is_true(spellIndex:IsKnown("spell:12345:player"))

            _G.InCombatLockdown = function()
                return true
            end

            spellIndex:ScanAll()

            assert.is_false(spellIndex.cacheBuilt)
            assert.is_true(spellIndex.searchStore["fireball (12345)"] ~= nil)
            assert.are.equal(1, spellIndex:GetKnownCount())
        end)
    end)

    describe("IsKnown spell overrides", function()
        local IMMOLATE, WITHER = 100, 200
        local HOG_BASE, HOG_SPELL, OTHER_OVERRIDE = 400, 300, 500

        before_each(function()
            spellIndex:ClearKnownCache()
            spellIndex.cdmAuraKeys = {}
            for k in pairs(mock.baseSpellOverrides) do mock.baseSpellOverrides[k] = nil end
            for k in pairs(mock.activeOverrides) do mock.activeOverrides[k] = nil end
        end)

        it("hides base spell when it has a permanent override", function()
            mock.spellKnown[IMMOLATE] = true
            mock.baseSpellOverrides[IMMOLATE] = WITHER
            mock.activeOverrides[IMMOLATE] = WITHER

            assert.is_false(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":player"))
        end)

        it("hides base spell when overridden", function()
            mock.spellKnown[IMMOLATE] = true
            mock.activeOverrides[IMMOLATE] = WITHER

            assert.is_false(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":player"))
        end)

        it("shows override spell when it is the active one", function()
            mock.spellKnown[IMMOLATE] = true
            mock.baseSpellOverrides[IMMOLATE] = WITHER
            mock.activeOverrides[IMMOLATE] = WITHER

            assert.is_true(spellIndex:IsKnown("spell:" .. WITHER .. ":player"))
        end)

        it("shows override spell even when it is not the active one", function()
            mock.spellKnown[HOG_BASE] = true
            mock.spellKnown[HOG_SPELL] = true
            mock.baseSpellOverrides[HOG_BASE] = HOG_SPELL
            mock.activeOverrides[HOG_BASE] = OTHER_OVERRIDE

            assert.is_true(spellIndex:IsKnown("spell:" .. HOG_SPELL .. ":player"))
        end)

        it("hides base spell when it has a permanent override (Drain Soul case)", function()
            local SHADOW_BOLT = 686
            local DRAIN_SOUL = 198590
            mock.spellKnown[SHADOW_BOLT] = true
            mock.spellKnown[DRAIN_SOUL] = true
            mock.baseSpellOverrides[SHADOW_BOLT] = DRAIN_SOUL
            mock.activeOverrides[SHADOW_BOLT] = DRAIN_SOUL

            assert.is_false(spellIndex:IsKnown("spell:" .. SHADOW_BOLT .. ":player"))
        end)

        it("shows normal spell with no base or override relationship", function()
            mock.spellKnown[999] = true

            assert.is_true(spellIndex:IsKnown("spell:999:player"))
        end)

        it("hides override even when base is unknown", function()
            mock.baseSpellOverrides[IMMOLATE] = WITHER
            mock.activeOverrides[IMMOLATE] = WITHER

            assert.is_false(spellIndex:IsKnown("spell:" .. WITHER .. ":player"))
        end)

        it("skips override checks for pet spells", function()
            mock.spellKnown[IMMOLATE] = true
            mock.baseSpellOverrides[IMMOLATE] = WITHER
            mock.activeOverrides[IMMOLATE] = WITHER

            assert.is_true(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":pet"))
        end)

        it("hides CDM-sourced spell entry when it has an active override", function()
            mock.baseSpellOverrides[IMMOLATE] = WITHER
            spellIndex.cdmAuraKeys["spell:" .. IMMOLATE .. ":target"] = true

            assert.is_false(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":target"))
        end)

        it("shows CDM-sourced spell entry when it has no override", function()
            spellIndex.cdmAuraKeys["spell:" .. IMMOLATE .. ":target"] = true

            assert.is_true(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":target"))
        end)

        it("returns false for spell not in CDM aura keys and not in spellbook", function()
            assert.is_false(spellIndex:IsKnown("spell:" .. IMMOLATE .. ":target"))
        end)

        it("shows override spell when it temporarily replaces base spell (Malefic Grasp case)", function()
            local MALEFIC_GRASP = 138
            local SHADOW_BOLT = 686

            mock.spellKnown[SHADOW_BOLT] = true
            mock.baseSpellOverrides[SHADOW_BOLT] = MALEFIC_GRASP
            mock.activeOverrides[SHADOW_BOLT] = MALEFIC_GRASP

            assert.is_true(spellIndex:IsKnown("spell:" .. MALEFIC_GRASP .. ":player"))
        end)

        it("caches IsKnown result and updates when override changes", function()
            local MALEFIC_GRASP = 138
            local SHADOW_BOLT = 686
            local INCINERATE = 29722

            mock.spellKnown[SHADOW_BOLT] = true
            mock.baseSpellOverrides[SHADOW_BOLT] = MALEFIC_GRASP

            mock.activeOverrides[SHADOW_BOLT] = MALEFIC_GRASP
            assert.is_true(spellIndex:IsKnown("spell:" .. MALEFIC_GRASP .. ":player"))

            assert.is_true(spellIndex:IsKnown("spell:" .. MALEFIC_GRASP .. ":player"))

            spellIndex:ClearKnownCache()
            mock.activeOverrides[SHADOW_BOLT] = INCINERATE

            assert.is_false(spellIndex:IsKnown("spell:" .. MALEFIC_GRASP .. ":player"))
        end)
    end)

    describe("search cache", function()
        local playerBank

        before_each(function()
            local banks = _G.Enum and _G.Enum.SpellBookSpellBank
            playerBank = banks and banks.Player or 0

            mock.spellNames[11111] = "Fireball"
            mock.spellTextures[11111] = "Interface\\Icons\\Spell_Fire_Fireball"
            mock.spellKnown[11111] = true

            _G.C_SpellBook.GetNumSpellBookSkillLines = function()
                return 1
            end
            _G.C_SpellBook.GetSpellBookSkillLineInfo = function()
                return {
                    itemIndexOffset = 0,
                    numSpellBookItems = 1,
                    shouldHide = false,
                }
            end
            _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
                if index == 1 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 11111,
                        isPassive = false,
                        name = "Fireball",
                        iconID = 136243,
                    }
                end
                return nil
            end

            spellIndex:ScanPlayerSpellbook()
        end)

        it("returns cached results for identical queries within TTL", function()
            mock.setTime(0)
            local results1 = spellIndex:SearchAll("fire", 20)

            mock.setTime(1)
            local results2 = spellIndex:SearchAll("fire", 20)

            assert.are.equal(#results1, #results2)
            for i, r in ipairs(results1) do
                assert.are.equal(r.id, results2[i].id)
            end
        end)

        it("invalidates cache when ClearKnownCache is called", function()
            mock.setTime(0)
            spellIndex:SearchAll("fire", 20)

            spellIndex:ClearKnownCache()

            mock.spellNames[22222] = "Frostbolt"
            mock.spellTextures[22222] = "Interface\\Icons\\Spell_Frost_FrostBolt02"
            mock.spellKnown[22222] = true

            _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
                if index == 1 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 22222,
                        isPassive = false,
                        name = "Frostbolt",
                        iconID = 136243,
                    }
                end
                return nil
            end

            spellIndex:ScanPlayerSpellbook()

            local results = spellIndex:SearchAll("frost", 20)
            assert.is_true(#results > 0)
            assert.are.equal(22222, results[1].id)
        end)

        it("returns fresh results after cache TTL expires", function()
            mock.setTime(0)
            local results1 = spellIndex:SearchAll("fire", 20)

            mock.setTime(3)
            local results2 = spellIndex:SearchAll("fire", 20)

            assert.are.equal(#results1, #results2)
        end)
    end)

    describe("SHOW_ON_OVERRIDE", function()
        local BASE, OVERRIDE = 100, 200

        before_each(function()
            spellIndex:ClearKnownCache()
            spellIndex.cdmAuraKeys = {}
            for k in pairs(mock.baseSpellOverrides) do mock.baseSpellOverrides[k] = nil end
            for k in pairs(mock.activeOverrides) do mock.activeOverrides[k] = nil end
        end)

        it("keeps spell visible when in SHOW_ON_OVERRIDE despite override", function()
            local KCDM = loader.load_addon()
            spellIndex = KCDM.SpellIndex.GetInstance()
            spellIndex:ClearKnownCache()

            KCDM.MagicValues.SHOW_ON_OVERRIDE[BASE] = true
            mock.spellKnown[BASE] = true
            mock.activeOverrides[BASE] = OVERRIDE

            assert.is_true(spellIndex:IsKnown("spell:" .. BASE .. ":player"))

            KCDM.MagicValues.SHOW_ON_OVERRIDE[BASE] = nil
        end)

        it("keeps CDM-sourced spell entry visible when in SHOW_ON_OVERRIDE despite override", function()
            local KCDM = loader.load_addon()
            spellIndex = KCDM.SpellIndex.GetInstance()
            spellIndex:ClearKnownCache()
            spellIndex.cdmAuraKeys["spell:" .. BASE .. ":target"] = true

            KCDM.MagicValues.SHOW_ON_OVERRIDE[BASE] = true
            mock.baseSpellOverrides[BASE] = OVERRIDE

            assert.is_true(spellIndex:IsKnown("spell:" .. BASE .. ":target"))

            KCDM.MagicValues.SHOW_ON_OVERRIDE[BASE] = nil
        end)

        it("still hides spell when NOT in SHOW_ON_OVERRIDE", function()
            mock.spellKnown[BASE] = true
            mock.activeOverrides[BASE] = OVERRIDE

            assert.is_false(spellIndex:IsKnown("spell:" .. BASE .. ":player"))
        end)
    end)

    describe("base spell indexing", function()
        local playerBank

        before_each(function()
            local banks = _G.Enum and _G.Enum.SpellBookSpellBank
            playerBank = banks and banks.Player or 0
        end)

        it("indexes base spell alongside override spell from spellbook", function()
            _G.C_Spell.GetBaseSpell = function(spellID)
                if spellID == 200 then return 100 end
                return spellID
            end

            _G.C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
            _G.C_SpellBook.GetSpellBookSkillLineInfo = function()
                return { itemIndexOffset = 0, numSpellBookItems = 1, shouldHide = false }
            end
            _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
                if index == 1 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 200,
                        isPassive = false,
                        name = "Override Spell",
                        iconID = 136243,
                    }
                end
            end

            spellIndex:ScanPlayerSpellbook()

            local store = spellIndex:GetStore()
            assert.is_not_nil(store[200])
            assert.is_not_nil(store[100])
            assert.are.equal("Override Spell", store[100].n)
        end)

        it("skips base spell if it already exists in store", function()
            _G.C_Spell.GetBaseSpell = function(spellID)
                if spellID == 200 then return 100 end
                return spellID
            end

            _G.C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
            _G.C_SpellBook.GetSpellBookSkillLineInfo = function()
                return { itemIndexOffset = 0, numSpellBookItems = 2, shouldHide = false }
            end
            _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
                if bank ~= playerBank then return end
                if index == 1 then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 100,
                        isPassive = false,
                        name = "Base Spell",
                        iconID = 111,
                    }
                elseif index == 2 then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 200,
                        isPassive = false,
                        name = "Override Spell",
                        iconID = 222,
                    }
                end
            end

            spellIndex:ScanPlayerSpellbook()

            local store = spellIndex:GetStore()
            assert.is_not_nil(store[100])
            assert.are.equal("Base Spell", store[100].n)
            assert.are.equal(111, store[100].i)
        end)

        it("does not add base spell when GetBaseSpell returns same ID", function()
            _G.C_Spell.GetBaseSpell = function(spellID)
                return spellID
            end

            _G.C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
            _G.C_SpellBook.GetSpellBookSkillLineInfo = function()
                return { itemIndexOffset = 0, numSpellBookItems = 1, shouldHide = false }
            end
            _G.C_SpellBook.GetSpellBookItemInfo = function(index, bank)
                if index == 1 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 300,
                        isPassive = false,
                        name = "Normal Spell",
                        iconID = 136243,
                    }
                end
            end

            spellIndex:ScanPlayerSpellbook()

            local store = spellIndex:GetStore()
            assert.is_not_nil(store[300])
        end)
    end)
end)
