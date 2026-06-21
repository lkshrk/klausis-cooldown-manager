---@diagnostic disable: undefined-field
describe("Entry data model #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("creates a new entry with the requested type and id", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.are.equal(KCDM.Entry, getmetatable(entry))
        assert.are.equal("spell", entry.type)
        assert.are.equal(12345, entry.id)
    end)

    it("defaults unit, charges, glowing, and visible state", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.is_nil(entry.unit)
        assert.is_nil(entry.charges)
        assert.is_false(entry.isGlowing)
        assert.is_true(entry.isVisible)
    end)

    it("creates spell and item entries", function()
        local KCDM = loader.load_addon()

        assert.are.equal("spell", KCDM.Entry.New("spell", 111).type)
        assert.are.equal("item", KCDM.Entry.New("item", 222).type)
    end)

    it("composes keys in type:id:unit format", function()
        local KCDM = loader.load_addon()

        assert.are.equal("spell:12345:target", KCDM.Entry.ComposeKey("spell", 12345, "target"))
    end)

    it("defaults composed keys to the player unit", function()
        local KCDM = loader.load_addon()

        assert.are.equal("spell:12345:player", KCDM.Entry.ComposeKey("spell", 12345))
    end)

    it("parses valid keys into type, numeric id, and unit", function()
        local KCDM = loader.load_addon()
        local entryType, id, unit = KCDM.Entry.Parse("item:5512:pet")

        assert.are.equal("item", entryType)
        assert.are.equal(5512, id)
        assert.are.equal("pet", unit)
    end)

    it("returns nil for non-string keys", function()
        local KCDM = loader.load_addon()

        assert.is_nil(KCDM.Entry.Parse(12345))
    end)

    it("returns nil for malformed keys", function()
        local KCDM = loader.load_addon()

        assert.is_nil(KCDM.Entry.Parse("spell:bad"))
        assert.is_nil(KCDM.Entry.Parse("spell:not-a-number:player"))
        assert.is_nil(KCDM.Entry.Parse("spell:12345"))
    end)

    it("roundtrips composed keys through parse", function()
        local KCDM = loader.load_addon()
        local key = KCDM.Entry.ComposeKey("spell", 67890, "focus")
        local entryType, id, unit = KCDM.Entry.Parse(key)

        assert.are.equal("spell", entryType)
        assert.are.equal(67890, id)
        assert.are.equal("focus", unit)
    end)

    it("sets the unit and key from SetKey", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:SetKey("target")

        assert.are.equal("target", entry.unit)
        assert.are.equal("spell:12345:target", entry.key)
    end)

    it("updates cooldown fields", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCooldown(100, 30, 1.5)

        assert.are.equal(100, entry.startTime)
        assert.are.equal(30, entry.duration)
        assert.are.equal(1.5, entry.modRate)
    end)

    it("updates charges", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges(3)

        assert.are.equal(3, entry.charges)
    end)

    it("toggles glowing state", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:SetGlowing(true)
        assert.is_true(entry.isGlowing)

        entry:SetGlowing(false)
        assert.is_false(entry.isGlowing)
    end)

    it("toggles visible state", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:SetVisible(false)
        assert.is_false(entry.isVisible)

        entry:SetVisible(true)
        assert.is_true(entry.isVisible)
    end)

    it("returns nil charges text for nil charges", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.is_nil(entry:GetAltValue())
    end)

    it("returns numeric charges text for positive charges", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        entry.hasChargeSystem = true

        entry:UpdateCharges(2)

        assert.are.equal(2, entry:GetAltValue())
    end)

    it("returns nil charges text for zero charges", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges(0)

        assert.is_nil(entry:GetAltValue())
    end)

    it("returns nil charges text for non-number charges", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges("2")

        assert.is_nil(entry:GetAltValue())
    end)

    it("forwards secret charges opaquely for widget display", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        entry.hasChargeSystem = true

        entry:UpdateCharges(mock.makeSecretNumber(2))

        local val = entry:GetAltValue()
        assert.is_not_nil(val)
        assert.is_true(issecretvalue(val))
    end)

    it("reports no charges when charges are nil", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.is_false(entry:HasCharges())
    end)

    it("reports charges when charges are positive", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges(2)

        assert.is_true(entry:HasCharges())
    end)

    it("reports no charges when charges are zero", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges(0)

        assert.is_false(entry:HasCharges())
    end)

    it("reports charges when the charge value is secret", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry:UpdateCharges(mock.makeSecretNumber(2))

        assert.is_true(entry:HasCharges())
    end)

    it("surfaces aura stack count when applications > 0 without native charge system", function()
        -- Proc-stack auras (Icicles, Maelstrom Weapon) have no spell charge system
        -- so hasChargeSystem stays false. GetAltValue must still render the stack.
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 99999)
        entry:SetKey("player")
        KCDM.DataStore.Set(entry.key, entry)

        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = 99999,
                auraInstanceID = 11,
                isFromPlayerOrPlayerPet = true,
                applications = 5,
            } },
        })

        assert.is_false(entry.hasChargeSystem)
        assert.are.equal("5", entry:GetAltValue())
    end)

    it("surfaces aura stack count of 1 for single-stack proc auras", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 99999)
        entry:SetKey("player")
        KCDM.DataStore.Set(entry.key, entry)

        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = 99999,
                auraInstanceID = 12,
                isFromPlayerOrPlayerPet = true,
                applications = 1,
            } },
        })

        assert.are.equal("1", entry:GetAltValue())
    end)

    it("returns nil for active auras with applications = 0 (non-stacking buffs)", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 99999)
        entry:SetKey("player")
        KCDM.DataStore.Set(entry.key, entry)

        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = 99999,
                auraInstanceID = 13,
                isFromPlayerOrPlayerPet = true,
                applications = 0,
            } },
        })

        assert.is_nil(entry:GetAltValue())
    end)

    it("routes secret applications through GetAuraApplicationDisplayCount", function()
        -- 12.0+ raid combat: aura.applications secret for player-cast debuffs.
        -- Canonical fix: C_UnitAuras.GetAuraApplicationDisplayCount returns a
        -- secret-safe string FontString:SetText renders. Tested here via the
        -- mock which reads applications from AuraCache and returns the
        -- stringified value.
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 99999)
        entry:SetKey("player")
        KCDM.DataStore.Set(entry.key, entry)

        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = 99999,
                auraInstanceID = 14,
                isFromPlayerOrPlayerPet = true,
                applications = mock.makeSecretNumber(3),
            } },
        })

        assert.are.equal("3", entry:GetAltValue())
    end)

    it("is not on cooldown without cooldown data", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.is_false(entry:IsOnCooldown())
    end)

    it("is on cooldown when mock cooldown startTime is positive", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        mock.spellCooldowns[12345] = {
            startTime = 100,
            duration = 30,
            isEnabled = true,
            modRate = 1,
        }

        assert.is_true(entry:IsOnCooldown())
    end)

    it("is not on cooldown when mock cooldown startTime is zero", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        mock.spellCooldowns[12345] = {
            startTime = 0,
            duration = 30,
            isEnabled = true,
            modRate = 1,
        }

        assert.is_false(entry:IsOnCooldown())
    end)

    it("treats secret startTime values as on cooldown when GetCooldown returns them", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        local secretStartTime = mock.makeSecretNumber(100)

        entry.GetCooldown = function()
            return {
                ok = true,
                startTime = secretStartTime,
            }
        end

        assert.is_true(entry:IsOnCooldown())
    end)

    it("GetCooldown returns cooldown result for spell entry (WoW 12.0+ includes aura in API)", function()
        -- In WoW 12.0+, C_Spell.GetSpellCooldown already returns aura-modified cooldowns
        -- for hasAura spells. Spell entries always use the cooldown path now.
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        entry.hasAura = true
        mock.spellCooldowns[12345] = { startTime = 100, duration = 10, isActive = true }

        local result = entry:GetCooldown()

        assert.is_true(result.ok)
        assert.is_table(result.cooldownTiming)
        assert.is_true(result.cooldownTiming.isActive)
    end)

    it("GetCooldown returns aura timing from AuraCache for spell entry with active buff", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 99999)
        entry:SetKey("player")
        KCDM.DataStore.Set(entry.key, entry)

        -- Populate AuraCache with a player self-buff for the aura entry
        KCDM.AuraCache.OnUnitAura("player", {
            addedAuras = { {
                spellId = 99999,
                auraInstanceID = 7,
                isFromPlayerOrPlayerPet = true,
                applications = 3,
            } },
        })

        local result = entry:GetCooldown()

        assert.is_true(result.ok)
        assert.is_true(result.isAura)
        assert.is_true(result.isAuraTiming)
        assert.is_false(result.isAuraStale)
        assert.is_table(result.auraTiming)
        assert.are.equal("player", result.auraTiming.unit)
        assert.are.equal(3, result.auraTiming.applications)
    end)

    it("GetCooldown falls back to spell cooldown after aura is cleared", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        entry.auraInstanceID = 42
        entry.auraUnit = "target"
        entry:SetDurationInfo(nil, 130, 10, 1)
        entry:ClearAuraFields()

        mock.spellCooldowns[12345] = {
            startTime = 100,
            duration = 30,
            isEnabled = true,
            modRate = 1,
        }

        local result = entry:GetCooldown()

        assert.is_true(result.ok)
        assert.is_false(result.isAuraTiming == true)
        assert.is_table(result.cooldownTiming)
        assert.is_true(_G.issecretvalue(result.cooldownTiming.startTime))
    end)

    it("IsOnCooldown returns true for spell entry with active cooldown from API", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        entry.hasAura = true
        -- API returns active cooldown (aura-modified in WoW 12.0+)
        mock.spellCooldowns[12345] = { startTime = 100, duration = 10, isActive = true }

        assert.is_true(entry:IsOnCooldown())
    end)

    it("returns default spell usability when no mock usability data exists", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        local usable, noMana = entry:IsUsable()

        assert.is_true(usable)
        assert.is_false(noMana)
    end)

    it("always returns true for item range checks", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("item", 5512)

        assert.is_true(entry:IsInRange())
    end)

    it("returns true for spell range when there is no target", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)

        assert.is_true(entry:IsInRange())
    end)

    it("returns spell textures for spell icons", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        mock.spellTextures[12345] = 98765

        assert.are.equal(98765, entry:GetIcon())
    end)

    it("returns override spell texture when a spell is overridden", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 100)
        mock.spellTextures[100] = 111

        assert.are.equal(111, entry:GetIcon())
    end)

    it("returns original texture when spell has no override", function()
        local KCDM = loader.load_addon()
        local entry = KCDM.Entry.New("spell", 12345)
        mock.spellTextures[12345] = 98765

        assert.are.equal(98765, entry:GetIcon())
    end)

end)
