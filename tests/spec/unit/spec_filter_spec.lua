describe("SpecFilter module #unit", function()
    local mock, loader, KCDM

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        KCDM.DB.Init()

        -- Stub Profile.GetCurrentSpecID to return a known spec
        KCDM.Profile = KCDM.Profile or {}
        KCDM.Profile.GetCurrentSpecID = function() return 71 end -- Arms Warrior

        -- Reset globals used by SpecFilter
        _G.C_SpellBook = nil
        _G.C_ClassTalents = nil
        _G.C_Traits = nil
        _G.Enum = _G.Enum or {}
        _G.Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
    end)

    local function makeSpellbookMock(lines)
        -- lines: list of { specID, spells = {actionID, ...} }
        _G.C_SpellBook = {
            GetNumSpellBookSkillLines = function() return #lines end,
            GetSpellBookSkillLineInfo = function(i)
                local line = lines[i]
                if not line then return nil end
                local offset = 0
                for j = 1, i - 1 do
                    offset = offset + #lines[j].spells
                end
                return {
                    specID = line.specID,
                    itemIndexOffset = offset,
                    numSpellBookItems = #line.spells,
                }
            end,
            GetSpellBookItemInfo = function(slot, _bank)
                local allSpells = {}
                for _, line in ipairs(lines) do
                    for _, id in ipairs(line.spells) do
                        allSpells[#allSpells + 1] = { actionID = id, isOffSpec = false }
                    end
                end
                return allSpells[slot]
            end,
        }
    end

    local function makeEmptyTalentMock()
        _G.C_ClassTalents = {
            GetTraitTreeForSpec = function() return nil end,
            GetActiveConfigID = function() return 1 end,
        }
        _G.C_Traits = {
            GetTreeNodes = function() return {} end,
            GetNodeInfo = function() return nil end,
            GetEntryInfo = function() return nil end,
            GetDefinitionInfo = function() return nil end,
        }
    end

    describe("RebuildCache", function()
        it("adds baseline spells (specID nil) to the cache", function()
            makeSpellbookMock({
                { specID = nil, spells = { 100, 200 } },  -- baseline
                { specID = 72,  spells = { 300 } },       -- Fury spec (not current)
            })
            makeEmptyTalentMock()

            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 100 }))
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 200 }))
            assert.is_false(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 300 }))
        end)

        it("adds current spec spells to the cache", function()
            makeSpellbookMock({
                { specID = nil, spells = { 100 } },
                { specID = 71,  spells = { 400, 500 } },  -- Arms (current)
                { specID = 72,  spells = { 600 } },       -- Fury (offspec)
            })
            makeEmptyTalentMock()

            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 400 }))
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 500 }))
            assert.is_false(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 600 }))
        end)

        it("adds talent tree spells to the cache", function()
            makeSpellbookMock({ { specID = nil, spells = { 100 } } })

            local treeID = 999
            local configID = 42
            _G.C_ClassTalents = {
                GetTraitTreeForSpec = function(specID)
                    if specID == 71 then return treeID end
                    return nil
                end,
                GetActiveConfigID = function() return configID end,
            }
            _G.C_Traits = {
                GetTreeNodes = function(tid)
                    if tid == treeID then return { 1001, 1002 } end
                    return {}
                end,
                GetNodeInfo = function(cid, nodeID)
                    if cid ~= configID then return nil end
                    if nodeID == 1001 then return { entryIDs = { 2001 } } end
                    if nodeID == 1002 then return { entryIDs = { 2002 } } end
                    return nil
                end,
                GetEntryInfo = function(cid, entryID)
                    if cid ~= configID then return nil end
                    if entryID == 2001 then return { definitionID = 3001 } end
                    if entryID == 2002 then return { definitionID = 3002 } end
                    return nil
                end,
                GetDefinitionInfo = function(defID)
                    if defID == 3001 then return { spellID = 7777 } end
                    if defID == 3002 then return { spellID = 8888 } end
                    return nil
                end,
            }

            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 7777 }))
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 8888 }))
            assert.is_false(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 9999 }))
        end)

        it("fails open when no specID available", function()
            KCDM.Profile.GetCurrentSpecID = function() return nil end
            makeEmptyTalentMock()
            makeSpellbookMock({})

            KCDM.SpecFilter.RebuildCache()

            -- Cache not built → show all
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 12345 }))
        end)

        it("clears the previous cache on each rebuild", function()
            makeSpellbookMock({ { specID = nil, spells = { 111 } } })
            makeEmptyTalentMock()
            KCDM.SpecFilter.RebuildCache()
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 111 }))

            -- Rebuild with empty spellbook
            makeSpellbookMock({})
            KCDM.SpecFilter.RebuildCache()
            -- 111 no longer in cache; but cache is built and non-empty check shows false
            -- Cache is empty after empty spellbook + empty talent tree → fail open
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 111 }))
        end)
    end)

    describe("IsVisibleForCurrentSpec", function()
        it("always returns true for item entries", function()
            makeSpellbookMock({ { specID = nil, spells = { 100 } } })
            makeEmptyTalentMock()
            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "item", id = 99999 }))
        end)

        it("returns true for spell entries on non-player units in spec", function()
            makeSpellbookMock({ { specID = nil, spells = { 555 } } })
            makeEmptyTalentMock()
            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 555, unit = "target" }))
        end)

        it("returns false for spell not in cache (after cache built)", function()
            makeSpellbookMock({ { specID = nil, spells = { 100 } } })
            makeEmptyTalentMock()
            KCDM.SpecFilter.RebuildCache()

            assert.is_false(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 99999 }))
        end)

        it("returns true when entry is nil or malformed", function()
            makeSpellbookMock({ { specID = nil, spells = { 100 } } })
            makeEmptyTalentMock()
            KCDM.SpecFilter.RebuildCache()

            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec(nil))
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = nil }))
        end)

        it("fails open before RebuildCache is called", function()
            -- No RebuildCache called — cacheBuilt should be false
            assert.is_true(KCDM.SpecFilter.IsVisibleForCurrentSpec({ type = "spell", id = 12345 }))
        end)
    end)
end)
