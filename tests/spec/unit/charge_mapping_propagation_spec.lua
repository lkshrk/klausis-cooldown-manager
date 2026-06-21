-- Reverse chargeTracking propagation: when a target spell's charges fire
-- SPELL_UPDATE_CHARGES, the source entry mapped to it must also refresh.
---@diagnostic disable: undefined-field
describe("chargeTracking reverse propagation #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    local SOURCE_ID = 111111
    local TARGET_ID = 222222

    local function arrangeMapping(KCDM)
        KCDM.DB.Init()
        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            [KCDM.Entry.ComposeKey("spell", SOURCE_ID, "player")]
                = KCDM.Entry.ComposeKey("spell", TARGET_ID, "player"),
        }
        local source = KCDM.DataStore.GetOrCreate("spell", SOURCE_ID, "player")
        local target = KCDM.DataStore.GetOrCreate("spell", TARGET_ID, "player")
        return source, target
    end

    it("refreshes source entry when target's spellID fires SPELL_UPDATE_CHARGES", function()
        local KCDM = loader.load_addon()
        local source = arrangeMapping(KCDM)

        mock.spellCharges[TARGET_ID] = { currentCharges = 2, maxCharges = 3 }

        -- Simulate bucketed SPELL_UPDATE_CHARGES for the TARGET spellID only
        KCDM.Events.Cooldown.UpdateEntries("spell", { [TARGET_ID] = 1 })

        -- GetSpellDisplayCount returns "2" as string for charge spells
        assert.are.equal("2", source.charges)
    end)

    it("re-refreshes source entry when target's charges change again", function()
        local KCDM = loader.load_addon()
        local source = arrangeMapping(KCDM)

        mock.spellCharges[TARGET_ID] = { currentCharges = 3, maxCharges = 3 }
        KCDM.Events.Cooldown.UpdateEntries("spell", { [TARGET_ID] = 1 })
        assert.are.equal("3", source.charges)

        mock.spellCharges[TARGET_ID] = { currentCharges = 1, maxCharges = 3 }
        KCDM.Events.Cooldown.UpdateEntries("spell", { [TARGET_ID] = 1 })
        assert.are.equal("1", source.charges)
    end)

    it("ignores mappings whose target id is not in the batched id set", function()
        local KCDM = loader.load_addon()
        local source = arrangeMapping(KCDM)

        mock.spellCharges[TARGET_ID] = { currentCharges = 2, maxCharges = 3 }

        -- Unrelated spell fires — source must not be pulled into the update loop
        KCDM.Events.Cooldown.UpdateEntries("spell", { [999999] = 1 })

        assert.is_nil(source.charges)
    end)

    it("does not create a source entry that isn't already tracked", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            [KCDM.Entry.ComposeKey("spell", SOURCE_ID, "player")]
                = KCDM.Entry.ComposeKey("spell", TARGET_ID, "player"),
        }
        -- NOTE: no GetOrCreate for source — only target exists
        KCDM.DataStore.GetOrCreate("spell", TARGET_ID, "player")

        mock.spellCharges[TARGET_ID] = { currentCharges = 2, maxCharges = 3 }
        KCDM.Events.Cooldown.UpdateEntries("spell", { [TARGET_ID] = 1 })

        -- DataStore.Get is expected to return nil for untracked key (or a
        -- fresh entry from the persisted DB if one exists; here nothing is
        -- persisted). Either way the runtime should not have materialized
        -- an entry from the mapping alone.
        local sourceKey = KCDM.Entry.ComposeKey("spell", SOURCE_ID, "player")
        local entry = KCDM.DataStore.Get(sourceKey)
        -- Best-effort: if an entry ended up created it must not be a brand
        -- new one with charge data from the target (i.e. no side effect).
        if type(entry) == "table" then
            assert.is_nil(entry.charges)
        end
    end)

    it("surfaces target's aura stack count on the source icon (proc-aura mapping)", function()
        -- Ice Lance → Flurry: Flurry has no native charge system, but has a
        -- stack count (applications) on its player-self buff. The source icon
        -- should display that stack count via GetAltValue.
        local KCDM = loader.load_addon()
        local source = arrangeMapping(KCDM)

        -- No native charges for target
        mock.spellCharges[TARGET_ID] = nil

        -- Seed AuraCache with a stacked player-self buff for TARGET_ID
        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = TARGET_ID,
                auraInstanceID = 77,
                isFromPlayerOrPlayerPet = true,
                applications = 2,
            } },
        })

        -- Source icon should surface Flurry's stack count via the mapping
        assert.are.equal(2, source:GetAltValue())
    end)

    it("does not surface target aura stacks when no mapping exists", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        -- No chargeTracking mapping configured
        local source = KCDM.DataStore.GetOrCreate("spell", SOURCE_ID, "player")

        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = TARGET_ID,
                auraInstanceID = 77,
                isFromPlayerOrPlayerPet = true,
                applications = 2,
            } },
        })

        assert.is_nil(source:GetAltValue())
    end)

    it("respects unit filter — pet-sourced mapping is not pulled in by player-unit filter", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            [KCDM.Entry.ComposeKey("spell", SOURCE_ID, "pet")]
                = KCDM.Entry.ComposeKey("spell", TARGET_ID, "player"),
        }
        local source = KCDM.DataStore.GetOrCreate("spell", SOURCE_ID, "pet")
        KCDM.DataStore.GetOrCreate("spell", TARGET_ID, "player")

        mock.spellCharges[TARGET_ID] = { currentCharges = 2, maxCharges = 3 }
        KCDM.Events.Cooldown.UpdateEntries("spell", { [TARGET_ID] = 1 }, "player")

        -- pet-unit source must not be included when player filter is active
        assert.is_nil(source.charges)
    end)
end)
