-- AuraEventHandler — cache-backed event dispatcher tests
---@diagnostic disable: undefined-field, duplicate-set-field
describe("AuraEventHandler cache-backed #unit", function()
    local mock, loader, KCDM, AuraEventHandler, AuraCache, DataStore

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        AuraEventHandler = KCDM.AuraEventHandler
        AuraCache = KCDM.AuraCache
        DataStore = KCDM.DataStore
    end)

    local function makeAura(spellId, instanceID, fromPlayer, apps)
        return {
            spellId = spellId,
            auraInstanceID = instanceID,
            isFromPlayerOrPlayerPet = fromPlayer == nil and true or fromPlayer,
            applications = apps or 1,
        }
    end

    local function setupEntry(entryType, id, unit)
        KCDM.DB.Init()
        DataStore.PopulateFromDB()
        local entry = DataStore.GetOrCreate(entryType, id, unit or "player")
        return entry
    end

    -- ================================================================
    -- OnUnitAura → cache delegation
    -- ================================================================
    describe("OnUnitAura", function()
        it("delegates addedAuras to AuraCache", function()
            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
        end)

        it("delegates removedAuraInstanceIDs to AuraCache", function()
            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraEventHandler.OnUnitAura("nameplate4", {
                removedAuraInstanceIDs = { 5 },
            })
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("delegates isFullUpdate to AuraCache rebuild", function()
            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })

            mock.override_aura_scan({ ["nameplate4"] = {} })
            AuraEventHandler.OnUnitAura("nameplate4", { isFullUpdate = true })
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("does not error on nil updateInfo", function()
            assert.has_no.errors(function()
                AuraEventHandler.OnUnitAura("target", nil)
            end)
        end)
    end)

    -- ================================================================
    -- OnTargetChanged
    -- ================================================================
    describe("OnTargetChanged", function()
        it("rebuilds target cache from nameplate", function()
            mock.override_nameplate({ target = "nameplate4" })
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = makeAura(980, 5, true, 2),
                },
            })

            AuraEventHandler.OnTargetChanged()

            local record = AuraCache.FindPlayerAuraOnTarget(980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
        end)

        it("updates alias on retarget", function()
            -- First target has Agony
            mock.override_nameplate({ target = "nameplate4" })
            mock.override_aura_scan({
                ["nameplate4"] = { [1] = makeAura(980, 5, true) },
            })
            AuraEventHandler.OnTargetChanged()
            assert.is_not_nil(AuraCache.FindPlayerAuraOnTarget(980))

            -- Retarget to nameplate7 which also has Agony
            mock.override_nameplate({ target = "nameplate7" })
            mock.override_aura_scan({
                ["nameplate7"] = { [1] = makeAura(980, 8, true) },
            })
            AuraEventHandler.OnTargetChanged()
            local record = AuraCache.FindPlayerAuraOnTarget(980)
            assert.is_not_nil(record)
            -- Should be nameplate7's aura, not nameplate4's
            assert.equal(8, record.auraInstanceID)
        end)

        it("skips rebuild when no nameplate available (restricted target)", function()
            -- No nameplate → ResolveUnit returns "target" → skip rebuild
            -- (scanning "target" is useless for restricted units).
            -- Alias stays at "target", data empty. Duration will appear
            -- once nameplate UNIT_AURA fires and DetectTargetNameplate sets alias.
            AuraEventHandler.OnTargetChanged()
            local record = AuraCache.FindPlayerAuraOnTarget(980)
            assert.is_nil(record)
        end)
    end)

    -- ================================================================
    -- OnNamePlateAdded
    -- ================================================================
    describe("OnNamePlateAdded", function()
        it("rebuilds target cache when added plate is current target", function()
            mock.override_nameplate({ target = "nameplate4" })
            mock.override_aura_scan({
                ["nameplate4"] = { [1] = makeAura(980, 5, true) },
            })

            AuraEventHandler.OnNamePlateAdded("nameplate4")

            local record = AuraCache.FindPlayerAuraOnTarget(980)
            assert.is_not_nil(record)
        end)

        it("ignores non-target nameplates", function()
            mock.override_nameplate({ target = "nameplate4" })
            AuraEventHandler.OnNamePlateAdded("nameplate7")
            -- Should not error or change target cache
            assert.is_nil(AuraCache.FindPlayerAuraOnTarget(980))
        end)
    end)

    -- ================================================================
    -- OnNamePlateRemoved
    -- ================================================================
    describe("OnNamePlateRemoved", function()
        it("invalidates cache for removed nameplate", function()
            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            assert.is_not_nil(AuraCache.FindPlayerAura("nameplate4", 980))

            AuraEventHandler.OnNamePlateRemoved("nameplate4")
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)
    end)

    -- ================================================================
    -- RequeryAllTrackedUnits
    -- ================================================================
    describe("RequeryAllTrackedUnits", function()
        it("rebuilds player and target caches", function()
            mock.override_nameplate({ target = "nameplate4" })
            mock.override_aura_scan({
                ["player"] = { [1] = makeAura(12345, 1, true) },
                ["nameplate4"] = { [1] = makeAura(980, 5, true) },
            })

            AuraEventHandler.RequeryAllTrackedUnits()

            assert.is_not_nil(AuraCache.FindPlayerAura("player", 12345))
            assert.is_not_nil(AuraCache.FindPlayerAuraOnTarget(980))
        end)
    end)

    -- ================================================================
    -- OnSpellCastSent + anchor attribution
    -- ================================================================
    describe("pendingIntent + anchor attribution", function()
        it("sets pendingIntent on matching entries", function()
            local entry = setupEntry("spell", 980, "player")

            AuraEventHandler.OnSpellCastSent(980)
            assert.is_table(entry.pendingIntent)
            assert.equal(980, entry.pendingIntent.spellID)
        end)

        it("sets _anchorUnit on non-target unit with fresh pendingIntent", function()
            local entry = setupEntry("spell", 980, "player")

            -- No nameplate for target → "target" is resolved
            AuraEventHandler.OnSpellCastSent(980)

            -- Aura arrives on mouseover (not target)
            AuraEventHandler.OnUnitAura("mouseover", {
                addedAuras = { makeAura(980, 5, true) },
            })

            assert.equal("mouseover", entry._anchorUnit)
            assert.is_nil(entry.pendingIntent)
        end)

        it("does not set _anchorUnit for target-matching nameplate", function()
            local entry = setupEntry("spell", 980, "player")

            mock.override_nameplate({ target = "nameplate4" })
            AuraEventHandler.OnSpellCastSent(980)

            -- Aura arrives on nameplate4 which IS target → not anchor
            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })

            assert.is_nil(entry._anchorUnit)
        end)

        it("does not set _anchorUnit without fresh pendingIntent", function()
            local entry = setupEntry("spell", 980, "player")

            -- No OnSpellCastSent → no pendingIntent
            AuraEventHandler.OnUnitAura("mouseover", {
                addedAuras = { makeAura(980, 5, true) },
            })

            assert.is_nil(entry._anchorUnit)
        end)

        it("ignores secret spellID in OnSpellCastSent", function()
            local entry = setupEntry("spell", 980, "player")
            local secretID = mock.makeSecretNumber(980)

            AuraEventHandler.OnSpellCastSent(secretID)
            assert.is_nil(entry.pendingIntent)
        end)
    end)

    -- ================================================================
    -- Integration: UNIT_AURA → cache → Entry query
    -- ================================================================
    describe("integration: cache → entry", function()
        it("Entry:HasActiveAura via cache after UNIT_AURA", function()
            local entry = setupEntry("spell", 980, "player")

            mock.override_nameplate({ target = "nameplate4" })
            AuraCache.AliasUnit("target", "nameplate4")

            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            KCDM.CDMBridge.SetSpellActive(980, true)

            assert.is_true(entry:HasActiveAura())
        end)

        it("Entry:GetActiveAura returns cache record after target change", function()
            local entry = setupEntry("spell", 980, "player")

            mock.override_nameplate({ target = "nameplate4" })
            mock.override_aura_scan({
                ["nameplate4"] = { [1] = makeAura(980, 5, true, 3) },
            })

            AuraEventHandler.OnTargetChanged()
            KCDM.CDMBridge.SetSpellActive(980, true)

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal(980, record.spellId)
        end)

        it("Entry:HasActiveAura returns false after aura removed", function()
            local entry = setupEntry("spell", 980, "player")

            mock.override_nameplate({ target = "nameplate4" })
            AuraCache.AliasUnit("target", "nameplate4")

            AuraEventHandler.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            KCDM.CDMBridge.SetSpellActive(980, true)
            assert.is_true(entry:HasActiveAura())

            AuraEventHandler.OnUnitAura("nameplate4", {
                removedAuraInstanceIDs = { 5 },
            })
            KCDM.CDMBridge.SetSpellActive(980, false)
            assert.is_false(entry:HasActiveAura())
        end)
    end)
end)
