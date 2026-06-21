describe("Autocomplete module #unit #autocomplete", function()
    local mock, loader, KCDM, Autocomplete

    local function setSpellBookField(field, value)
        if type(_G.C_SpellBook) == "table" then
            rawset(_G.C_SpellBook, field, value)
        end
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        Autocomplete = KCDM.Autocomplete
    end)

    describe("AddCooldownResult", function()
        it("returns false for invalid payload", function()
            assert.is_false(Autocomplete.AddCooldownResult(nil, 1))
            assert.is_false(Autocomplete.AddCooldownResult("not-a-table", 1))
        end)

        it("adds spell entries using selected type and unit", function()
            local called = {}
            KCDM.DB.Groups.AddEntry = function(groupIndex, entryType, entryID, unit)
                called.groupIndex = groupIndex
                called.entryType = entryType
                called.entryID = entryID
                called.unit = unit
                return true
            end

            local ok = Autocomplete.AddCooldownResult({
                type = "spell",
                id = 116,
                name = "Frostbolt",
                unit = "pet",
            }, 3)

            assert.is_true(ok)
            assert.equals(3, called.groupIndex)
            assert.equals("spell", called.entryType)
            assert.equals(116, called.entryID)
            assert.equals("pet", called.unit)
        end)

        it("adds item entries using selected type and unit", function()
            local called = {}
            KCDM.DB.Groups.AddEntry = function(groupIndex, entryType, entryID, unit)
                called.groupIndex = groupIndex
                called.entryType = entryType
                called.entryID = entryID
                called.unit = unit
                return true
            end

            local ok = Autocomplete.AddCooldownResult({
                type = "item",
                id = 5512,
                name = "Healthstone",
                unit = "player",
            }, 4)

            assert.is_true(ok)
            assert.equals(4, called.groupIndex)
            assert.equals("item", called.entryType)
            assert.equals(5512, called.entryID)
            assert.equals("player", called.unit)
        end)
    end)

    describe("searchCooldowns", function()
        it("returns item results with explicit player unit", function()
            mock.itemNames[5512] = "Healthstone"
            mock.itemIcons[5512] = 134400

            local spellIndex = KCDM.SpellIndex:Instance()
            if not spellIndex:IsSpellCacheBuilt() then
                spellIndex:ScanAll()
            end
            spellIndex:AddToSearchList("healthstone (5512)", {
                id = 5512,
                name = "Healthstone",
                iconID = 134400,
                type = "item",
                unit = "player",
            })

            local results = Autocomplete.searchCooldowns("5512", 10)
            assert.is_true(#results >= 1)

            local itemResult = nil
            for _, result in ipairs(results) do
                if result.type == "item" and result.id == 5512 then
                    itemResult = result
                    break
                end
            end

            assert.is_table(itemResult)
            if type(itemResult) ~= "table" then
                error("expected itemResult table")
            end
            assert.equals("player", itemResult.unit)
        end)

        it("normalizes pet spell search results to spell entries with pet unit", function()
            local spellIndex = KCDM.SpellIndex.GetInstance()
            spellIndex.SearchAll = function()
                return {
                    {
                        type = "spell",
                        id = 89751,
                        name = "Test Pet Spell",
                        iconID = 132199,
                        unit = "pet",
                    },
                }
            end

            local results = Autocomplete.searchCooldowns("test", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(89751, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns numeric pet spell lookups with pet unit", function()
            setSpellBookField("HasPetSpells", function()
                return 1, "PetName"
            end)
            setSpellBookField("GetSpellBookItemInfo", function(index)
                if index == 1 then
                    return {
                        spellID = 89751,
                        name = "Test Pet Spell",
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        isPassive = false,
                    }
                end
                return nil
            end)

            mock.spellNames[89751] = "Test Pet Spell"
            mock.spellTextures[89751] = 132199

            local results = Autocomplete.searchCooldowns("89751", 10)

            assert.is_true(#results >= 1)
            -- Find pet spell in results (may not be at index 1 due to player spell also being added)
            local petResult = nil
            for _, r in ipairs(results) do
                if r.unit == "pet" and r.id == 89751 then
                    petResult = r
                    break
                end
            end
            assert.is_not_nil(petResult, "Pet spell should be in results")
            if type(petResult) ~= "table" then
                error("expected petResult table")
            end
            assert.equals("spell", petResult.type)
            assert.equals(89751, petResult.id)
        end)

        it("returns numeric pet lookups from actionID-only spellbook items", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    actionID = 44444,
                    spellID = nil,
                    isPassive = false,
                    name = "Pet Action Spell",
                },
            }

            mock.spellNames[44444] = "Pet Action Spell"
            mock.spellTextures[44444] = 132199

            local results = KCDM.Autocomplete.searchCooldowns("44444", 10)

            assert.is_true(#results >= 1)
            -- Find pet spell in results (may not be at index 1 due to player spell also being added)
            local petResult = nil
            for _, r in ipairs(results) do
                if r.unit == "pet" and r.id == 44444 then
                    petResult = r
                    break
                end
            end
            assert.is_not_nil(petResult, "Pet spell should be in results")
            if type(petResult) ~= "table" then
                error("expected petResult table")
            end
            assert.equals("spell", petResult.type)
            assert.equals(44444, petResult.id)
        end)

        it("returns spell-prefixed pet lookups with pet unit", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    spellID = 89751,
                    name = "Test Pet Spell",
                    isPassive = false,
                },
            }

            mock.spellNames[89751] = "Test Pet Spell"
            mock.spellTextures[89751] = 132199

            local results = KCDM.Autocomplete.searchCooldowns("spell:89751", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(89751, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns spell-prefixed pet lookups from actionID-only spellbook items", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    actionID = 44444,
                    spellID = nil,
                    isPassive = false,
                    name = "Pet Action Spell",
                },
            }

            mock.spellNames[44444] = "Pet Action Spell"
            mock.spellTextures[44444] = 132199

            local results = KCDM.Autocomplete.searchCooldowns("spell:44444", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(44444, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns spell-prefixed pet lookups from actionID-only spellbook items", function()
            mock.numPetSpells = 1
            mock.spellBookItems = {
                [1] = {
                    actionID = 44444,
                    spellID = nil,
                    isPassive = false,
                    name = "Pet Action Spell",
                },
            }

            mock.spellNames[44444] = "Pet Action Spell"
            mock.spellTextures[44444] = 132199

            local results = KCDM.Autocomplete.searchCooldowns("spell:44444", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(44444, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns pet spells from actionID-only spellbook items", function()
            local spellIndex = KCDM.SpellIndex.GetInstance()
            spellIndex.SearchAll = function()
                return {
                    {
                        type = "spell",
                        id = 55555,
                        name = "Pet Action Spell",
                        iconID = 132199,
                        unit = "pet",
                    },
                }
            end

            local results = Autocomplete.searchCooldowns("pet action", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(55555, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns cached pet spells even without active pet", function()
            local spellIndex = KCDM.SpellIndex.GetInstance()
            spellIndex.SearchAll = function()
                return {
                    {
                        type = "spell",
                        id = 77777,
                        name = "Pet Aura",
                        iconID = 135932,
                        unit = "pet",
                    },
                }
            end

            setSpellBookField("HasPetSpells", function()
                return 0, nil
            end)

            local results = Autocomplete.searchCooldowns("aura", 10)

            assert.are.equal(1, #results)
            assert.equals("spell", results[1].type)
            assert.equals(77777, results[1].id)
            assert.equals("pet", results[1].unit)
        end)

        it("returns player spells from SearchAll text search", function()
            local spellIndex = KCDM.SpellIndex.GetInstance()
            local banks = _G.Enum and _G.Enum.SpellBookSpellBank
            local playerBank = banks and banks.Player or 0

            setSpellBookField("GetNumSpellBookSkillLines", function()
                return 1
            end)
            setSpellBookField("GetSpellBookSkillLineInfo", function()
                return {
                    itemIndexOffset = 0,
                    numSpellBookItems = 2,
                    shouldHide = false,
                }
            end)
            setSpellBookField("GetSpellBookItemInfo", function(index, bank)
                if index == 1 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 11111,
                        isPassive = false,
                        name = "Fireball",
                        iconID = 135812,
                    }
                elseif index == 2 and bank == playerBank then
                    return {
                        itemType = _G.Enum.SpellBookItemType.Spell,
                        spellID = 22222,
                        isPassive = false,
                        name = "Frostbolt",
                        iconID = 135813,
                    }
                end
                return nil
            end)

            spellIndex:ScanPlayerSpellbook()

            local results = Autocomplete.searchCooldowns("fire", 10)

            local found = false
            for _, result in ipairs(results) do
                if result.type == "spell" and result.id == 11111 then
                    found = true
                    break
                end
            end
            assert.is_true(found, "Fireball should appear in text search results")
        end)
    end)

    describe("Create", function()
        it("returns nil when CreateFrame is unavailable", function()
            local saved = _G.CreateFrame
            _G.CreateFrame = nil

            local ok, result = pcall(Autocomplete.Create, {}, function() end)

            _G.CreateFrame = saved
            assert.is_true(ok)
            assert.is_nil(result)
        end)

        it("initializes EditBox with empty text for proper placeholder display", function()
            local createdFrames = {}
            local savedCreateFrame = _G.CreateFrame

            _G.CreateFrame = function(frameType, name, parent, template)
                local frame = savedCreateFrame(frameType, name, parent, template)
                table.insert(createdFrames, {
                    frame = frame,
                    type = frameType,
                    template = template,
                })
                return frame
            end

            local autocomplete = Autocomplete.Create(nil, function() end, "Test Placeholder")

            _G.CreateFrame = savedCreateFrame

            assert.is_table(autocomplete)

            local editBoxFound = false
            for _, frameInfo in ipairs(createdFrames) do
                if frameInfo.type == "EditBox" and frameInfo.template == "InputBoxTemplate" then
                    editBoxFound = true
                    local text = frameInfo.frame:GetText()
                    assert.equals("", text, "EditBox should start with empty text, not template default")
                end
            end

            assert.is_true(editBoxFound, "EditBox should have been created")
        end)
    end)
end)
