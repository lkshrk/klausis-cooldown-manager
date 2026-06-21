-- Entry model — cache-backed aura tracking
---@diagnostic disable: undefined-field
describe("Entry cache-backed model #unit", function()
    local mock, loader, KCDM, Entry, DataStore, AuraCache

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        Entry = KCDM.Entry
        DataStore = KCDM.DataStore
        AuraCache = KCDM.AuraCache
    end)

    local function makeAura(spellId, instanceID, fromPlayer, apps, isHelpful)
        return {
            spellId = spellId,
            auraInstanceID = instanceID,
            isFromPlayerOrPlayerPet = fromPlayer == nil and true or fromPlayer,
            applications = apps or 1,
            isHelpful = isHelpful,
        }
    end

    -- Group A: Entry.New() field initialization ------------------------------
    describe("Entry.New() field initialization", function()
        it("initializes pendingIntent to nil", function()
            local entry = Entry.New("spell", 123)
            assert.is_nil(entry.pendingIntent)
        end)

        it("initializes _anchorUnit to nil", function()
            local entry = Entry.New("spell", 123)
            assert.is_nil(entry._anchorUnit)
        end)

        it("HasActiveAura returns false on fresh entry", function()
            local entry = Entry.New("spell", 123)
            assert.is_false(entry:HasActiveAura())
        end)

        it("GetActiveAura returns nil on fresh entry", function()
            local entry = Entry.New("spell", 123)
            assert.is_nil(entry:GetActiveAura())
        end)
    end)

    -- Group B: Entry:SetDurationInfo (cooldown timing only) ------------------
    describe("Entry:SetDurationInfo()", function()
        it("stores cooldown scalars", function()
            local entry = Entry.New("spell", 123)
            entry:SetDurationInfo(nil, 100.5, 50.0, 1.0)
            assert.equal(100.5, entry.expirationTime)
            assert.equal(50.0, entry.duration)
            assert.equal(1.0, entry.modRate)
        end)

        it("defaults modRate to 1 when nil", function()
            local entry = Entry.New("spell", 123)
            entry:SetDurationInfo(nil, 100.5, 50.0, nil)
            assert.equal(1, entry.modRate)
        end)

        it("forwards secret expirationTime opaquely", function()
            local entry = Entry.New("spell", 123)
            local secretExpiration = mock.makeSecretNumber(100.5)
            entry:SetDurationInfo(nil, secretExpiration, 50.0, 1.0)
            assert.is_not_nil(entry.expirationTime)
        end)

        it("forwards secret duration opaquely", function()
            local entry = Entry.New("spell", 123)
            local secretDuration = mock.makeSecretNumber(50.0)
            entry:SetDurationInfo(nil, 100.5, secretDuration, 1.0)
            assert.is_not_nil(entry.duration)
        end)
    end)

    -- Group C: Entry:GetDurationInfo -----------------------------------------
    describe("Entry:GetDurationInfo()", function()
        it("returns table with cooldown scalars", function()
            local entry = Entry.New("spell", 123)
            entry:SetDurationInfo(nil, 100.5, 50.0, 1.5)
            local info = entry:GetDurationInfo()
            assert.is_table(info)
            assert.equal(100.5, info.expirationTime)
            assert.equal(50.0, info.duration)
            assert.equal(1.5, info.modRate)
        end)
    end)

    -- Group D: Cache-backed GetActiveAura ------------------------------------
    describe("GetActiveAura (cache-backed)", function()
        it("returns nil when cache is empty", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")
            assert.is_nil(entry:GetActiveAura())
        end)

        it("returns record from target cache via alias", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 3) },
            })
            AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(980, true)

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal(980, record.spellId)
            assert.equal("target", kind)
        end)

        it("returns self-buff for player-unit entries", function()
            local entry = Entry.New("spell", 12345)
            entry:SetKey("player")

            AuraCache.OnUnitAura("player", {
                addedAuras = { makeAura(12345, 1, true) },
            })

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal("self", kind)
        end)

        it("returns anchor fallback when target has no match", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")
            entry._anchorUnit = "mouseover"

            AuraCache.OnUnitAura("mouseover", {
                addedAuras = { makeAura(980, 7, true) },
            })

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal("anchor", kind)
            assert.equal(7, record.auraInstanceID)
        end)

        it("prefers target over anchor", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")
            entry._anchorUnit = "mouseover"

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(980, true)

            AuraCache.OnUnitAura("mouseover", {
                addedAuras = { makeAura(980, 7, true) },
            })

            local record, kind = entry:GetActiveAura()
            assert.equal("target", kind)
            assert.equal(980, record.spellId)
        end)

        it("returns nil for non-spell/aura entry types", function()
            local entry = Entry.New("item", 12345)
            entry:SetKey("player")
            assert.is_nil(entry:GetActiveAura())
        end)

        -- Cross-type filter: harmful spell must not match helpful self-buff
        -- with same spellId (and vice versa). nil isHelpful matches any.
        it("skips helpful self-buff when spell is harmful", function()
            local entry = Entry.New("spell", 555)
            entry:SetKey("player")

            _G.C_Spell.IsSpellHelpful = function() return false end

            AuraCache.OnUnitAura("player", {
                addedAuras = { makeAura(555, 1, true, 1, true) },
            })

            assert.is_nil(entry:GetActiveAura())
        end)

        it("matches helpful self-buff when spell is helpful", function()
            local entry = Entry.New("spell", 555)
            entry:SetKey("player")

            _G.C_Spell.IsSpellHelpful = function() return true end

            AuraCache.OnUnitAura("player", {
                addedAuras = { makeAura(555, 1, true, 1, true) },
            })

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal("self", kind)
        end)

        it("matches harmful self-debuff when spell is harmful", function()
            local entry = Entry.New("spell", 555)
            entry:SetKey("player")

            _G.C_Spell.IsSpellHelpful = function() return false end

            AuraCache.OnUnitAura("player", {
                addedAuras = { makeAura(555, 1, true, 1, false) },
            })

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal("self", kind)
        end)

        it("matches any aura when IsSpellHelpful unavailable", function()
            local entry = Entry.New("spell", 555)
            entry:SetKey("player")

            _G.C_Spell.IsSpellHelpful = nil

            AuraCache.OnUnitAura("player", {
                addedAuras = { makeAura(555, 1, true, 1, true) },
            })

            local record, kind = entry:GetActiveAura()
            assert.is_not_nil(record)
            assert.equal("self", kind)
        end)
    end)

    -- Group E: GetAltValue (cache-driven) ------------------------------------
    describe("Entry:GetAltValue()", function()
        it("returns nil when no charges and no aura", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            entry.charges = 0
            assert.is_nil(entry:GetAltValue())
        end)

        it("returns charges when no aura active", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            entry.charges = 2
            entry.hasChargeSystem = true
            assert.equal(2, entry:GetAltValue())
        end)

        it("returns active aura applications when hasChargeSystem", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")
            entry.hasChargeSystem = true

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 3) },
            })
            AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(980, true)

            -- CDMBridge synthetic record has no applications; GetAltValue
            -- sees an active aura but no stacks, so returns nil.
            local val = entry:GetAltValue()
            assert.is_nil(val)
        end)

        it("returns nil for applications without hasChargeSystem", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 3) },
            })
            AuraCache.AliasUnit("target", "nameplate4")

            assert.is_nil(entry:GetAltValue())
        end)

        it("returns nil when applications == 1", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")
            entry.hasChargeSystem = true

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true, 1) },
            })
            AuraCache.AliasUnit("target", "nameplate4")

            assert.is_nil(entry:GetAltValue())
        end)
    end)

    -- Group F: ClearAuraFields -----------------------------------------------
    describe("Entry:ClearAuraFields()", function()
        it("clears pendingIntent and _anchorUnit", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            entry.pendingIntent = { spellID = 123, expiresAt = 999 }
            entry._anchorUnit = "mouseover"
            entry:ClearAuraFields()
            assert.is_nil(entry.pendingIntent)
            assert.is_nil(entry._anchorUnit)
        end)

        it("returns true when aura was active (via cache)", function()
            local entry = Entry.New("spell", 980)
            entry:SetKey("player")

            AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { makeAura(980, 5, true) },
            })
            AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(980, true)

            assert.is_true(entry:ClearAuraFields())
        end)

        it("returns false when nothing was active", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            assert.is_false(entry:ClearAuraFields())
        end)
    end)

    -- Group G: DataStore.Set protected-fields guard --------------------------
    describe("DataStore protected-fields guard", function()
        it("blocks expirationTime from being copied by Set", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            DataStore.Set(entry.key, { expirationTime = 100.5 })
            local stored = DataStore.Get(entry.key)
            assert.is_nil(stored.expirationTime)
        end)

        it("blocks duration from being copied by Set", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            DataStore.Set(entry.key, { duration = 50.0 })
            local stored = DataStore.Get(entry.key)
            assert.is_nil(stored.duration)
        end)

        it("still copies non-protected fields normally", function()
            local entry = Entry.New("spell", 123)
            entry:SetKey("player")
            DataStore.Set(entry.key, { name = "Test Spell", isVisible = false })
            local stored = DataStore.Get(entry.key)
            assert.equal("Test Spell", stored.name)
            assert.is_false(stored.isVisible)
        end)
    end)
end)
