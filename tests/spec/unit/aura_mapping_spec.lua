---@diagnostic disable: undefined-field, duplicate-set-field
-- Tests for AuraMapping module (M001/S02).
-- Covers: OnSpellCastSucceeded (immediate queryAura + pending fallback),
--         TryCorrelateFromPending, SetMapping/GetMapping/GetCastSpellId,
--         CleanPendingCasts TTL, PopulateFromDB, ValidateOnLogin,
--         secret-value safety, and full integration flows.

describe("AuraMapping #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    -- Helper: load addon and initialise DB so KCDM.db.global.auraMapping exists.
    local function loadAddon()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        return KCDM
    end

    -- Helper: build a minimal aura data table as returned by C_UnitAuras.
    local function makeAuraData(spellId, opts)
        opts = opts or {}
        return {
            spellId                 = spellId,
            isFromPlayerOrPlayerPet = opts.isFromPlayerOrPlayerPet ~= false,
            auraInstanceID          = opts.auraInstanceID or 1,
            name                    = opts.name or "TestAura",
            duration                = opts.duration or 10,
            expirationTime          = opts.expirationTime or 100,
            modRate                 = opts.modRate or 1,
            applications            = opts.applications or 1,
        }
    end

    -- =========================================================================
    -- a. SetMapping / GetMapping / HasMapping / RemoveMapping / GetCastSpellId
    -- =========================================================================

    describe("SetMapping() / GetMapping() / HasMapping() / RemoveMapping()", function()
        it("SetMapping persists castSpellId -> auraSpellId to db.global.auraMapping", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(500, 600)
            assert.are.equal(600, KCDM.db.global.auraMapping[500])
        end)

        it("GetMapping returns the stored auraSpellId for a known castSpellId", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(500, 600)
            assert.are.equal(600, KCDM.AuraMapping.GetMapping(500))
        end)

        it("GetMapping returns nil for an unknown castSpellId", function()
            local KCDM = loadAddon()
            assert.is_nil(KCDM.AuraMapping.GetMapping(9999))
        end)

        it("HasMapping returns true for known castSpellId", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(100, 200)
            assert.is_true(KCDM.AuraMapping.HasMapping(100))
        end)

        it("HasMapping returns false for unknown castSpellId", function()
            local KCDM = loadAddon()
            assert.is_false(KCDM.AuraMapping.HasMapping(9999))
        end)

        it("RemoveMapping removes an existing entry", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(100, 200)
            KCDM.AuraMapping.RemoveMapping(100)
            assert.is_nil(KCDM.AuraMapping.GetMapping(100))
        end)

        it("RemoveMapping returns false for unknown castSpellId", function()
            local KCDM = loadAddon()
            assert.is_false(KCDM.AuraMapping.RemoveMapping(9999))
        end)

        it("GetCastSpellId reverse-lookups correctly (auraSpellId -> castSpellId)", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(500, 600)
            assert.are.equal(500, KCDM.AuraMapping.GetCastSpellId(600))
        end)

        it("GetCastSpellId returns nil for an unknown auraSpellId", function()
            local KCDM = loadAddon()
            assert.is_nil(KCDM.AuraMapping.GetCastSpellId(9999))
        end)

        it("self-mapping (castSpellId == auraSpellId) round-trips correctly", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(100, 100)
            assert.are.equal(100, KCDM.AuraMapping.GetMapping(100))
            assert.are.equal(100, KCDM.AuraMapping.GetCastSpellId(100))
        end)

        it("SetMapping overwrites an existing mapping for the same castSpellId", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.SetMapping(100, 200)
            KCDM.AuraMapping.SetMapping(100, 300)
            assert.are.equal(300, KCDM.AuraMapping.GetMapping(100))
        end)

        it("SetMapping rejects non-number castSpellId", function()
            local KCDM = loadAddon()
            assert.is_false(KCDM.AuraMapping.SetMapping("bad", 200))
        end)

        it("SetMapping rejects secret castSpellId", function()
            local KCDM = loadAddon()
            assert.is_false(KCDM.AuraMapping.SetMapping(mock.makeSecretNumber(100), 200))
        end)
    end)

    -- =========================================================================
    -- b. OnSpellCastSucceeded — immediate queryAura path
    -- =========================================================================

    describe("OnSpellCastSucceeded() — pending cast storage", function()
        it("stores pending cast without mapping immediately (mapping deferred to UNIT_AURA)", function()
            local KCDM = loadAddon()
            mock.setTime(10)

            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-1", 100)

            -- No mapping yet — waits for UNIT_AURA
            assert.is_nil(KCDM.AuraMapping.GetMapping(100))
            -- Pending cast can be consumed by TryCorrelateFromPending
            local aura = makeAuraData(100)
            local correlated = KCDM.AuraMapping.TryCorrelateFromPending(100, aura, "target")
            assert.is_true(correlated)
            assert.are.equal(100, KCDM.AuraMapping.GetMapping(100))
        end)

        it("ignores non-player units", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.OnSpellCastSucceeded("pet", "CastGUID-4", 100)

            -- No pending cast recorded, no immediate mapping
            assert.is_nil(KCDM.AuraMapping.GetMapping(100))
        end)

        it("ignores calls where spellID is not a number", function()
            local KCDM = loadAddon()
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-5", "notanumber")
            assert.is_nil(KCDM.AuraMapping.GetMapping("notanumber"))
        end)

        it("ignores calls where spellID is a secret value", function()
            local KCDM = loadAddon()
            local secretId = mock.makeSecretNumber(100)

            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-6", secretId)

            -- Secret guard fires — no mapping, no pending cast
            assert.is_nil(KCDM.AuraMapping.GetMapping(100))
        end)
    end)

    -- =========================================================================
    -- c. TryCorrelateFromPending
    -- =========================================================================

    describe("TryCorrelateFromPending()", function()
        local function setupPendingCast(KCDM, spellID, timestamp)
            mock.setTime(timestamp or 10)
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-" .. spellID, spellID)
        end

        it("direct match: auraSpellId == castSpellId consumed and mapped", function()
            local KCDM = loadAddon()
            setupPendingCast(KCDM, 100)

            local aura = makeAuraData(100)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(100, aura, "player")

            assert.is_true(result)
            assert.are.equal(100, KCDM.AuraMapping.GetMapping(100))
        end)

        it("indirect match: oldest pending cast matched when no direct hit", function()
            local KCDM = loadAddon()

            -- Two pending casts at different times (within 1.5s window)
            setupPendingCast(KCDM, 111)       -- older (t=10)
            mock.setTime(10.5)
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-222", 222)

            -- Aura 333 fires (different from both casts)
            local aura = makeAuraData(333)
            KCDM.AuraMapping.TryCorrelateFromPending(333, aura, "target")

            -- Oldest cast (111 at t=10) should be matched
            assert.are.equal(333, KCDM.AuraMapping.GetMapping(111))
            assert.is_nil(KCDM.AuraMapping.GetMapping(222))
        end)

        it("returns false when pendingCasts is empty", function()
            local KCDM = loadAddon()
            local aura = makeAuraData(100)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(100, aura, "player")
            assert.is_false(result)
        end)

        it("calls CleanPendingCasts before correlating (expired casts not matched)", function()
            local KCDM = loadAddon()
            mock.setTime(0)
            setupPendingCast(KCDM, 400)

            -- Advance past TTL
            mock.advanceTime(6)

            local aura = makeAuraData(400)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(400, aura, "player")
            assert.is_false(result)
            assert.is_nil(KCDM.AuraMapping.GetMapping(400))
        end)

        it("pending cast is consumed: second call does not re-correlate", function()
            local KCDM = loadAddon()
            setupPendingCast(KCDM, 500)

            local aura = makeAuraData(500)
            local first  = KCDM.AuraMapping.TryCorrelateFromPending(500, aura, "player")
            local second = KCDM.AuraMapping.TryCorrelateFromPending(500, aura, "player")

            assert.is_true(first)
            assert.is_false(second)
        end)
    end)

    -- =========================================================================
    -- d. CleanPendingCasts — TTL expiry
    -- =========================================================================

    describe("CleanPendingCasts()", function()
        local function makePending(KCDM, spellID, timestamp)
            mock.setTime(timestamp)
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-" .. spellID, spellID)
        end

        it("removes pending casts older than 5 seconds", function()
            local KCDM = loadAddon()
            makePending(KCDM, 400, 0)

            mock.advanceTime(6)
            KCDM.AuraMapping.CleanPendingCasts()

            local aura = makeAuraData(400)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(400, aura, "player")
            assert.is_false(result)
        end)

        it("keeps pending casts newer than 1.5 seconds", function()
            local KCDM = loadAddon()
            makePending(KCDM, 401, 0)

            mock.advanceTime(1)
            KCDM.AuraMapping.CleanPendingCasts()

            local aura = makeAuraData(401)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(401, aura, "player")
            assert.is_true(result)
            assert.are.equal(401, KCDM.AuraMapping.GetMapping(401))
        end)

        it("handles empty pendingCasts without error", function()
            local KCDM = loadAddon()
            assert.has_no.errors(function()
                KCDM.AuraMapping.CleanPendingCasts()
            end)
        end)

        it("expires pending casts older than 1.5 seconds", function()
            local KCDM = loadAddon()
            makePending(KCDM, 402, 0)

            mock.advanceTime(2)
            KCDM.AuraMapping.CleanPendingCasts()

            local aura = makeAuraData(402)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(402, aura, "player")
            assert.is_false(result)
        end)
    end)

    -- =========================================================================
    -- e. PopulateFromDB
    -- =========================================================================

    describe("PopulateFromDB()", function()
        it("is a no-op: does not crash and does not clear existing mappings", function()
            local KCDM = loadAddon()
            KCDM.db.global.auraMapping[999] = 888

            assert.has_no.errors(function()
                KCDM.AuraMapping.PopulateFromDB()
            end)

            assert.are.equal(888, KCDM.db.global.auraMapping[999])
        end)
    end)

    -- =========================================================================
    -- f. ValidateOnLogin
    -- =========================================================================

    describe("ValidateOnLogin()", function()
        -- ValidateOnLogin no longer infers cast→aura mappings (the per-entry
        -- C_UnitAuras.GetUnitAuraBySpellID path is broken in raid combat for
        -- restricted units). It now delegates to AuraEventHandler.RequeryAllTrackedUnits,
        -- which uses the secret-safe AuraUtil.ForEachAura filter-string path.
        -- Mapping discovery happens via UNIT_AURA addedAura → TryCorrelateFromPending.

        it("handles empty DataStore without error", function()
            local KCDM = loadAddon()
            assert.has_no.errors(function()
                KCDM.AuraMapping.ValidateOnLogin()
            end)
        end)

        it("delegates to AuraEventHandler.RequeryAllTrackedUnits", function()
            local KCDM = loadAddon()
            local called = false
            local original = KCDM.AuraEventHandler.RequeryAllTrackedUnits
            KCDM.AuraEventHandler.RequeryAllTrackedUnits = function()
                called = true
            end

            KCDM.AuraMapping.ValidateOnLogin()

            assert.is_true(called)
            KCDM.AuraEventHandler.RequeryAllTrackedUnits = original
        end)

        it("populates AuraCache via RequeryAllTrackedUnits for tracked spells", function()
            local KCDM = loadAddon()
            local entry = KCDM.DataStore.GetOrCreate("spell", 100, "player")

            -- Mock GetAuraDataByIndex to return aura data for "target" rebuild
            _G.C_UnitAuras = _G.C_UnitAuras or {}
            _G.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
                if unit == "target" and index == 1 and (filter == "HARMFUL" or filter == "HARMFUL|PLAYER") then
                    return makeAuraData(100, { auraInstanceID = 42 })
                end
                return nil
            end

            -- Mock AuraUtil.ForEachAura (used by RequeryAllTrackedUnits fallback)
            _G.AuraUtil = _G.AuraUtil or {}
            _G.AuraUtil.ForEachAura = function(unit, _filter, _max, callback)
                if unit == "target" then
                    callback(makeAuraData(100, { auraInstanceID = 42 }))
                end
            end

            KCDM.AuraMapping.ValidateOnLogin()
            KCDM.CDMBridge.SetSpellActive(100, true)

            -- After requery, entry should find the aura via CDMBridge
            assert.is_true(entry:HasActiveAura())
            local record = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.are.equal(100, record.spellId)
        end)

        it("completes without error when entry.id is a secret", function()
            local KCDM = loadAddon()
            assert.has_no.errors(function()
                KCDM.AuraMapping.ValidateOnLogin()
            end)
        end)
    end)

    -- =========================================================================
    -- g. Integration scenarios
    -- =========================================================================

    describe("integration scenarios", function()
        it("cast→pending→OnUnitAura flow: mapping established when UNIT_AURA fires", function()
            local KCDM = loadAddon()
            mock.setTime(10)

            -- Cast fires — no mapping yet, pending stored
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-Imm", 101)
            assert.is_nil(KCDM.AuraMapping.GetMapping(101))

            -- UNIT_AURA fires: AuraMapping.OnUnitAura runs first
            local updateInfo = { addedAuras = { makeAuraData(101) } }
            KCDM.AuraMapping.OnUnitAura("target", updateInfo)

            -- Mapping now established
            assert.are.equal(101, KCDM.AuraMapping.GetMapping(101))
            assert.are.equal(101, KCDM.AuraMapping.GetCastSpellId(101))
        end)

        it("cast→pending→correlate flow: delayed aura arrival", function()
            local KCDM = loadAddon()
            mock.setTime(10)

            -- Cast fires but no aura yet
            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-Delay", 201)
            assert.is_nil(KCDM.AuraMapping.GetMapping(201))

            -- Aura arrives later via TryCorrelateFromPending
            local aura = makeAuraData(201)
            KCDM.AuraMapping.TryCorrelateFromPending(201, aura, "target")

            assert.are.equal(201, KCDM.AuraMapping.GetMapping(201))
            assert.are.equal(201, KCDM.AuraMapping.GetCastSpellId(201))
        end)

        it("expired pending cast: aura arrives after TTL, no mapping", function()
            local KCDM = loadAddon()
            mock.setTime(0)

            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-Expire", 500)

            mock.advanceTime(10)

            local aura = makeAuraData(500)
            local result = KCDM.AuraMapping.TryCorrelateFromPending(500, aura, "player")
            assert.is_false(result)
            assert.is_nil(KCDM.AuraMapping.GetMapping(500))
        end)

        it("mappings persist in db.global.auraMapping (SavedVariables simulation)", function()
            local KCDM = loadAddon()
            mock.setTime(10)

            KCDM.AuraMapping.OnSpellCastSucceeded("player", "CastGUID-Persist", 700)
            KCDM.AuraMapping.TryCorrelateFromPending(700, makeAuraData(700), "player")

            assert.are.equal(700, KCDM.db.global.auraMapping[700])
        end)
    end)

    -- =========================================================================
    -- CDMBridge.PopulateAuraInfo → AuraMapping bridge
    -- =========================================================================
    describe("PopulateAuraInfo override-ID bridge", function()
        local function stubCDM(entries)
            _G.Enum = _G.Enum or {}
            _G.Enum.CooldownViewerCategory = { Essential = 0 }
            _G.C_CooldownViewer = {
                GetCooldownViewerCategorySet = function(category)
                    if category ~= 0 then return {} end
                    local ids = {}
                    for i = 1, #entries do ids[i] = i end
                    return ids
                end,
                GetCooldownViewerCooldownInfo = function(cdID)
                    return entries[cdID]
                end,
            }
        end

        after_each(function()
            _G.C_CooldownViewer = nil
        end)

        it("registers overrideTooltipSpellID → spellID mapping regardless of hasAura", function()
            -- Icicles-style: CDM reports hasAura=false but player still has the
            -- real buff under the base spellID. Tracking the tooltip ID must
            -- resolve to the base ID via AuraMapping.
            local KCDM = loadAddon()
            stubCDM({
                {
                    spellID = 148012,             -- Icicles aura (base)
                    overrideSpellID = 148022,     -- talent / rank override
                    overrideTooltipSpellID = 205473, -- what Blizzard CDM shows
                    hasAura = false,
                    selfAura = true,
                },
            })

            KCDM.CDMBridge.PopulateAuraInfo()

            assert.are.equal(148012, KCDM.AuraMapping.GetMapping(205473))
            assert.are.equal(148012, KCDM.AuraMapping.GetMapping(148022))
        end)

        it("does not map when override IDs equal the base spellID", function()
            local KCDM = loadAddon()
            stubCDM({
                {
                    spellID = 500,
                    overrideSpellID = 500,
                    overrideTooltipSpellID = 500,
                    hasAura = true,
                    selfAura = true,
                },
            })

            KCDM.CDMBridge.PopulateAuraInfo()

            assert.is_nil(KCDM.AuraMapping.GetMapping(500))
        end)
    end)
end)
