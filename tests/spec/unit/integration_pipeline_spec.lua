describe("Integration: cooldown pipeline #integration", function()
    local mock, loader

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function markSpellKnown(KCDM, spellID)
        mock.spellKnown[spellID] = true
        if type(KCDM.SpellIndex) == "table" and type(KCDM.SpellIndex.GetInstance) == "function" then
            KCDM.SpellIndex.GetInstance():ClearKnownCache()
        end
    end

    local function findCooldownFrame()
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameType == "Cooldown" and frame._parent then
                return frame
            end
        end
        return nil
    end

    local function findIconFrame(entryType, entryId)
        for _, frame in ipairs(mock.createdFrames) do
            local entry = frame._acdmentry
            if entry and entry.type == entryType and entry.id == entryId then
                return frame
            end
        end
        return nil
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        _G.GetTime = function() return 0 end
    end)

    describe("spell cooldown → UI refresh → widget", function()
        it("passes cooldown values to Cooldown widget via BCM pattern", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Frostbolt"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            mock.spellCooldowns[12345] = {
                startTime = 100, duration = 30, isEnabled = true, modRate = 1,
            }

            KCDM.DataStore.PopulateFromDB()
            KCDM.UI.Refresh()

            local icon = findIconFrame("spell", 12345)
            assert.is_truthy(icon, "spell icon should be visible")

            local cooldown = findCooldownFrame()
            assert.is_truthy(cooldown, "cooldown frame should exist")
            -- Snapshot carries opaque secrets; assert they round-trip as secrets.
            assert.is_true(_G.issecretvalue(cooldown._setCooldownFromDurationObjectArgs.snapshot.startTime))
            assert.is_true(_G.issecretvalue(cooldown._setCooldownFromDurationObjectArgs.snapshot.duration))
            assert.is_true(_G.issecretvalue(cooldown._setCooldownFromDurationObjectArgs.snapshot.modRate))
        end)

        it("applies cooldown for GCD-only cooldowns", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Frostbolt"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 1.5, isEnabled = true, modRate = 1, isOnGCD = true,
            }

            KCDM.DataStore.PopulateFromDB()
            KCDM.UI.Refresh()

            local cooldown = findCooldownFrame()
            assert.is_truthy(cooldown)
            -- startTime=0 stays plain (inactive sentinel); duration=1.5 wraps as secret.
            assert.equals(0, cooldown._setCooldownFromDurationObjectArgs.snapshot.startTime)
            assert.is_true(_G.issecretvalue(cooldown._setCooldownFromDurationObjectArgs.snapshot.duration))
        end)

        it("shows icon in always mode even when not on cooldown", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Frostbolt"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, isEnabled = true, modRate = 1,
            }

            KCDM.DataStore.PopulateFromDB()
            KCDM.UI.Refresh()

            local icon = findIconFrame("spell", 12345)
            assert.is_truthy(icon, "icon should be visible in always mode")
        end)

        it("hides icon in onCooldown mode when not on cooldown", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Frostbolt"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "onCooldown"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, isEnabled = true, modRate = 1,
            }

            KCDM.DataStore.PopulateFromDB()
            KCDM.UI.Refresh()

            local icon = findIconFrame("spell", 12345)
            assert.is_nil(icon, "icon should be hidden in onCooldown mode when off cooldown")
        end)
    end)

    describe("item cooldown → UI refresh", function()
        it("displays item cooldown via API query", function()
            local KCDM = setupAddon()
            mock.itemNames[5512] = "Healthstone"
            mock.itemIcons[5512] = "Interface/Icons/INV_Stone_04"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            mock.itemCooldowns[5512] = {
                startTime = 50, duration = 120, enableCooldownTimer = true,
            }

            KCDM.DataStore.PopulateFromDB()
            KCDM.UI.Refresh()

            local icon = findIconFrame("item", 5512)
            assert.is_truthy(icon, "item icon should be visible")
        end)
    end)

    describe("secret values through full pipeline", function()
        it("spell cooldown with secret startTime/duration does not crash and shows icon", function()
            local KCDM = setupAddon()

            mock.spellNames[12345] = "Frostbolt"
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            local secretStart = mock.makeSecretNumber(100)
            local secretDur = mock.makeSecretNumber(30)
            mock.spellCooldowns[12345] = {
                startTime = secretStart, duration = secretDur, isEnabled = true, modRate = 1,
            }

            KCDM.DataStore.PopulateFromDB()

            assert.has_no_error(function()
                KCDM.UI.Refresh()
            end)

            local icon = findIconFrame("spell", 12345)
            assert.is_truthy(icon, "spell icon should be visible even with secret cooldown values")
        end)

        it("secret charges pass through to UI charges text as raw values", function()
            local KCDM = setupAddon()

            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            KCDM.DataStore.PopulateFromDB()

            local secretCharges = mock.makeSecretNumber(3)
            mock.spellCharges[5512] = {
                currentCharges = secretCharges, maxCharges = 3,
                cooldownStartTime = 100, cooldownDuration = 10, chargeModRate = 1,
            }

            KCDM.ApiService.GetCooldown = function()
                return {
                    ok = true, startTime = 0, duration = 30, modRate = 1, enabled = 1,
                    charges = { current = secretCharges },
                }
            end

            assert.has_no_error(function()
                KCDM.UI.Refresh()
            end)

            local icon = findIconFrame("item", 5512)
            assert.is_truthy(icon, "item icon should be visible")
        end)
    end)

    describe("charge tracking integration", function()
        it("displays charges from DataStore entry on UI", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            KCDM.DataStore.PopulateFromDB()

            local entry = KCDM.DataStore.Get("item:5512:player")
            assert.is_truthy(entry)
            entry:UpdateCharges(3)

            -- For items with uses count (like Healthstone), set up itemCounts with uses
            mock.itemCounts[5512] = { uses = 3 }

            KCDM.ApiService.GetCooldown = function()
                return {
                    ok = true, startTime = 0, duration = 30, modRate = 1, enabled = 1,
                    charges = { current = 3 },
                }
            end

            KCDM.UI.Refresh()

            local icon = findIconFrame("item", 5512)
            assert.is_truthy(icon)
            assert.is_truthy(icon._acdmAltText)
            assert.equals("3", icon._acdmAltText:GetText())
        end)

        it("hides charges text when charges are depleted", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()
            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            KCDM.DataStore.PopulateFromDB()

            local entry = KCDM.DataStore.Get("item:5512:player")
            entry:UpdateCharges(0)

            -- For items with uses count, set uses to 0
            mock.itemCounts[5512] = { uses = 0 }

            KCDM.ApiService.GetCooldown = function()
                return {
                    ok = true, startTime = 10, duration = 30, modRate = 1, enabled = 1,
                    charges = { current = 0 },
                }
            end

            KCDM.UI.Refresh()

            local icon = findIconFrame("item", 5512)
            assert.is_truthy(icon)
            assert.is_true(icon._acdmAltText._hidden, "charges text should be hidden when depleted")
        end)
    end)
end)
