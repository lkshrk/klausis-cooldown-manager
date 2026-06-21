-- AuraCache — per-unit-token cache unit tests
---@diagnostic disable: undefined-field
describe("AuraCache #unit", function()
    local mock, loader, KCDM, AuraCache

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        AuraCache = KCDM.AuraCache
    end)

    -- Helper: make a minimal AuraData table
    local function makeAura(spellId, instanceID, fromPlayer, apps)
        return {
            spellId = spellId,
            auraInstanceID = instanceID,
            -- Lua ternary gotcha: `cond and false or true` evaluates to true.
            -- Use explicit nil check instead.
            isFromPlayerOrPlayerPet = fromPlayer == nil and true or fromPlayer,
            applications = apps or 1,
        }
    end

    -- ================================================================
    -- RebuildUnit
    -- ================================================================
    describe("RebuildUnit", function()
        it("populates cache from GetAuraDataByIndex scan", function()
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = makeAura(980, 5, true, 3),
                    [2] = makeAura(172, 6, true, 1),
                },
            })

            AuraCache.RebuildUnit("nameplate4")

            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
            assert.equal(980, record.spellId)
            assert.equal(3, record.applications)
        end)

        it("wipes previous data on rebuild", function()
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = makeAura(980, 5, true),
                },
            })
            AuraCache.RebuildUnit("nameplate4")
            assert.is_not_nil(AuraCache.FindPlayerAura("nameplate4", 980))

            -- Rebuild with empty auras
            mock.override_aura_scan({ ["nameplate4"] = {} })
            AuraCache.RebuildUnit("nameplate4")
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("filters out non-player auras (fromPlayer=false)", function()
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = makeAura(980, 5, false),
                },
            })
            AuraCache.RebuildUnit("nameplate4")
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("keeps auras with secret isFromPlayerOrPlayerPet", function()
            local secretTrue = mock.makeSecretNumber(1) -- secret, not false
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = {
                        spellId = 980,
                        auraInstanceID = 5,
                        isFromPlayerOrPlayerPet = secretTrue,
                        applications = 1,
                    },
                },
            })
            AuraCache.RebuildUnit("nameplate4")
            -- isMine stored as nil (secret), but isPlayerCast accepts nil
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.is_nil(record.isMine)
        end)

        it("stores nil spellId for secret spellId auras", function()
            local secretSpell = mock.makeSecretNumber(980)
            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = {
                        spellId = secretSpell,
                        auraInstanceID = 5,
                        isFromPlayerOrPlayerPet = true,
                        applications = 1,
                    },
                },
            })
            AuraCache.RebuildUnit("nameplate4")
            -- Cannot find by spellId since it was secret
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)
    end)

    -- ================================================================
    -- OnUnitAura
    -- ================================================================
    describe("OnUnitAura", function()
        it("handles addedAuras", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 2) },
            })
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
            assert.equal(2, record.applications)
        end)

        it("handles removedAuraInstanceIDs", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            assert.is_not_nil(AuraCache.FindPlayerAura("nameplate4", 980))

            AuraCache.OnUnitAura("nameplate4", {
                removedAuraInstanceIDs = { 5 },
            })
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("handles updatedAuraInstanceIDs via re-fetch", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 1) },
            })

            -- Override GetAuraDataByAuraInstanceID to return updated data
            _G.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
                if unit == "nameplate4" and id == 5 then
                    return makeAura(980, 5, true, 4)
                end
                return nil
            end

            AuraCache.OnUnitAura("nameplate4", {
                updatedAuraInstanceIDs = { 5 },
            })
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(4, record.applications)
        end)

        it("handles updatedAuraInstanceIDs nil return as removal", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })

            _G.C_UnitAuras.GetAuraDataByAuraInstanceID = function()
                return nil
            end

            AuraCache.OnUnitAura("nameplate4", {
                updatedAuraInstanceIDs = { 5 },
            })
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("handles isFullUpdate via full rebuild", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })

            mock.override_aura_scan({
                ["nameplate4"] = {
                    [1] = makeAura(172, 7, true),
                },
            })

            AuraCache.OnUnitAura("nameplate4", { isFullUpdate = true })
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
            assert.is_not_nil(AuraCache.FindPlayerAura("nameplate4", 172))
        end)
    end)

    -- ================================================================
    -- ResolveUnit
    -- ================================================================
    describe("ResolveUnit", function()
        it("returns nameplate token for target when available", function()
            mock.override_nameplate({ target = "nameplate4" })
            assert.equal("nameplate4", AuraCache.ResolveUnit("target"))
        end)

        it("falls back to 'target' when no nameplate", function()
            assert.equal("target", AuraCache.ResolveUnit("target"))
        end)

        it("passes through non-target units unchanged", function()
            assert.equal("player", AuraCache.ResolveUnit("player"))
            assert.equal("nameplate7", AuraCache.ResolveUnit("nameplate7"))
        end)
    end)

    -- ================================================================
    -- FindPlayerAura
    -- ================================================================
    describe("FindPlayerAura", function()
        it("returns nil for empty cache", function()
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("returns record for matching spellId", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 3) },
            })
            local record, resolved = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
            assert.equal("nameplate4", resolved)
        end)

        it("uses AuraMapping reverse lookup", function()
            -- Initialize DB so AuraMapping.SetMapping persists
            KCDM.DB.Init()

            -- Set up mapping: castSpellId 5782 → auraSpellId 118699
            KCDM.AuraMapping.SetMapping(5782, 118699)

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(118699, 10, true) },
            })

            -- Query by cast spell ID (5782), should find via mapping
            local record = AuraCache.FindPlayerAura("nameplate4", 5782)
            assert.is_not_nil(record)
            assert.equal(10, record.auraInstanceID)
        end)

        it("follows aliases", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")

            local record = AuraCache.FindPlayerAura("target", 980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
        end)
    end)

    -- ================================================================
    -- InvalidateUnit
    -- ================================================================
    describe("InvalidateUnit", function()
        it("wipes unit data", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            assert.is_not_nil(AuraCache.FindPlayerAura("nameplate4", 980))

            AuraCache.InvalidateUnit("nameplate4")
            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
        end)

        it("clears aliases pointing to invalidated unit", function()
            AuraCache.AliasUnit("target", "nameplate4")
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })

            AuraCache.InvalidateUnit("nameplate4")
            assert.is_nil(AuraCache.FindPlayerAura("target", 980))
        end)
    end)

    -- ================================================================
    -- AliasUnit
    -- ================================================================
    describe("AliasUnit", function()
        it("maps alias to resolved unit", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")

            local record = AuraCache.FindPlayerAura("target", 980)
            assert.is_not_nil(record)
        end)

        it("self-alias is a no-op (cleared)", function()
            AuraCache.AliasUnit("target", "target")
            -- Should still work as direct lookup
            AuraCache.OnUnitAura("target", {
                addedAuras = { makeAura(980, 5, true) },
            })
            assert.is_not_nil(AuraCache.FindPlayerAura("target", 980))
        end)
    end)

    -- ================================================================
    -- Clear
    -- ================================================================
    describe("Clear", function()
        it("wipes all data and aliases", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")
            AuraCache.Clear()

            assert.is_nil(AuraCache.FindPlayerAura("nameplate4", 980))
            assert.is_nil(AuraCache.FindPlayerAura("target", 980))
        end)
    end)

    -- ================================================================
    -- FindPlayerAuraOnTarget
    -- ================================================================
    describe("FindPlayerAuraOnTarget", function()
        it("finds aura via target alias to nameplate", function()
            mock.override_nameplate({ target = "nameplate4" })
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")

            local record = AuraCache.FindPlayerAuraOnTarget(980)
            assert.is_not_nil(record)
            assert.equal(5, record.auraInstanceID)
        end)
    end)

    -- ================================================================
    -- Edge cases
    -- ================================================================
    describe("edge cases", function()
        it("multiple auras same spell different instances", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = {
                    makeAura(980, 5, true, 2),
                    makeAura(980, 6, true, 3),
                },
            })
            -- Should find one of them
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
            assert.equal(980, record.spellId)
        end)

        it("different units same spell", function()
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 2) },
            })
            AuraCache.OnUnitAura("nameplate7", {
                addedAuras = { makeAura(980, 8, true, 1) },
            })

            local r4 = AuraCache.FindPlayerAura("nameplate4", 980)
            local r7 = AuraCache.FindPlayerAura("nameplate7", 980)
            assert.equal(5, r4.auraInstanceID)
            assert.equal(8, r7.auraInstanceID)
        end)

        it("processes non-table aura entries safely", function()
            -- Should not error on non-table entries in addedAuras.
            -- ipairs stops at nil, so place garbage at valid indices.
            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { "garbage", 42, makeAura(980, 5, true) },
            })
            local record = AuraCache.FindPlayerAura("nameplate4", 980)
            assert.is_not_nil(record)
        end)
    end)
end)
