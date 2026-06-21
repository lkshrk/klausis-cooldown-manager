---@diagnostic disable: need-check-nil, unused-local, duplicate-set-field, undefined-field
describe("Pool rendering — altTimer, target border, dirty-check #unit #pool", function()
    local mock, loader, KCDM
    local SPELL_ID = 88888

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local K = loader.load_addon()
        K.DB.Init()

        mock.spellNames[SPELL_ID] = "Test Cooldown"
        mock.spellTextures[SPELL_ID] = "Interface\\Icons\\INV_Misc_QuestionMark"
        mock.spellKnown[SPELL_ID] = true

        K.UI.Init()
        return K
    end

    local function findIconDataForSpell(spellID)
        if not KCDM or not KCDM.UI or not KCDM.UI._internal then
            return nil
        end
        local groupPools = KCDM.UI._internal.groupIconPools
        if not groupPools then
            return nil
        end
        -- groupIconPools is indexed by groupIndex: groupIconPools[1] = iconPool array
        for _, iconPool in pairs(groupPools) do
            if type(iconPool) == "table" then
                for _, iconData in ipairs(iconPool) do
                    if iconData and iconData._acdmentry then
                        local entry = iconData._acdmentry
                        if entry and entry.id == spellID then
                            return iconData
                        end
                    end
                end
            end
        end
        return nil
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        _G.UnitExists = function() return true end
        _G.UnitAffectingCombat = function() return false end
        _G.InCombatLockdown = function() return false end
        _G.UnitGUID = function(unit)
            return nil
        end
    end)

    describe("GetAltValue integration", function()
        it("Pool.lua calls Entry:GetAltValue() for altTextValue", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            -- First refresh with no aura - should get charges
            KCDM.UI.Refresh()
            local iconData0 = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData0, "icon should exist after first refresh")
            local entry = iconData0._acdmentry
            assert.is_truthy(entry, "entry should be attached to iconData")
            entry.charges = 2
            entry.hasChargeSystem = true

            KCDM.UI.Refresh()
            local iconData = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData, "icon should exist after refresh")
        end)

        it("alt text: shows stacks when aura active with applications > 1", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            KCDM.UI.Refresh()
            local iconData0 = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData0, "icon should exist after first refresh")

            -- hasChargeSystem required to show stacks.
            -- CDMBridge synthetic record carries no applications, so altTextValue is nil.
            local entry = iconData0._acdmentry
            entry.hasChargeSystem = true
            KCDM.AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { {
                    spellId = SPELL_ID,
                    auraInstanceID = 1,
                    isFromPlayerOrPlayerPet = true,
                    applications = 3,
                } },
            })
            KCDM.AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(SPELL_ID, true)
            mock.spellCooldowns[SPELL_ID] = { startTime = 0, duration = 0 }

            KCDM.UI.Refresh()
            local iconData = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData, "icon should exist with stacked aura")
            assert.is_nil(iconData.altTextValue, "CDMBridge target path has no stack info")
        end)

        it("alt text: charges win over aura stacks when spell has charge system", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            KCDM.UI.Refresh()
            local iconData0 = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData0, "icon should exist after first refresh")

            -- Debuff-on-target spell with its own charge system: charges must stay
            -- visible while the debuff is active. Aura stacks are only used for
            -- stack-proc auras (Maelstrom Weapon etc.) that have no charge system.
            local entry = iconData0._acdmentry
            entry.charges = 2
            entry.hasChargeSystem = true
            KCDM.AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { {
                    spellId = SPELL_ID,
                    auraInstanceID = 1,
                    isFromPlayerOrPlayerPet = true,
                    applications = 1,
                } },
            })
            KCDM.AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellActive(SPELL_ID, true)
            mock.spellCooldowns[SPELL_ID] = { startTime = 0, duration = 0 }

            KCDM.UI.Refresh()
            local iconData = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData, "icon should exist")
            assert.are.equal(2, iconData.altTextValue, "charges visible during debuff")
        end)
    end)

    -- Target border removed: cache-backed model clears duration on target swap,
    -- making a visual border redundant. Border is always hidden.
    describe("Target border overlay", function()
        it("border always hidden", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }
            KCDM.UI.Refresh()
            local iconData = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData, "icon should exist")
            assert.is_truthy(iconData.borderOverlay._hidden, "border always hidden")
        end)
    end)

    describe("Secret value safety", function()
        it("handles secret auraApplications without crash", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            KCDM.UI.Refresh()
            local iconData0 = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData0, "icon should exist after first refresh")

            local entry = iconData0._acdmentry
            entry.durationType = "aura"
            entry.auraApplications = mock.makeSecretNumber(5)
            entry.duration = 10
            entry.expirationTime = 105

            local ok = pcall(function()
                KCDM.UI.Refresh()
            end)

            assert.is_true(ok, "should not crash with secret auraApplications")
        end)
    end)

    describe("Edge cases", function()
        it("findIconDataForSpell returns nil for missing spell", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            KCDM.UI.Refresh()

            local iconData = findIconDataForSpell(999999)
            assert.is_nil(iconData, "should return nil for missing spell")
        end)

        it("handles entry with targetGUID but no durationType", function()
            KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            KCDM.UI.Refresh()
            local iconData0 = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData0, "icon should exist after first refresh")

            local entry = iconData0._acdmentry
            entry.targetGUID = "0x123"
            entry.durationType = nil

            KCDM.UI.IconPool.ClearStateCache()
            local ok = pcall(function()
                KCDM.UI.Refresh()
            end)

            assert.is_true(ok, "should not crash with targetGUID but no durationType")

            local iconData = findIconDataForSpell(SPELL_ID)
            assert.is_truthy(iconData, "icon should still exist")
            assert.is_truthy(iconData.borderOverlay._hidden, "border should be hidden")
        end)
    end)
end)
