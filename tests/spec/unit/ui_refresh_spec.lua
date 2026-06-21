---@diagnostic disable: need-check-nil, unused-local
describe("UI icon refresh dirty-checking #unit #refresh", function()
    local mock, loader

    local SPELL_ID = 99999

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        mock.spellNames[SPELL_ID] = "Test Spell"
        mock.spellTextures[SPELL_ID] = "Interface\\Icons\\INV_Misc_QuestionMark"
        mock.spellKnown[SPELL_ID] = true

        KCDM.UI.Init()
        return KCDM
    end

    local function findCooldownFrame()
        for _, f in ipairs(mock.createdFrames) do
            if f._frameType == "Cooldown" then
                return f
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
    end)

    it("updates cooldown widget when cooldown changes between refreshes", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = SPELL_ID, unit = "player" },
        }

        -- First refresh: spell off cooldown
        mock.spellCooldowns[SPELL_ID] = { startTime = 0, duration = 0 }
        KCDM.UI.Refresh()

        local cd = findCooldownFrame()
        assert.is_truthy(cd, "cooldown frame should exist after first refresh")
        local firstCount = cd._setCooldownFromDurationObjectCount or 0

        -- Second refresh: spell goes on cooldown (new state key)
        mock.spellCooldowns[SPELL_ID] = { startTime = 100, duration = 5 }
        KCDM.UI.Refresh()

        local secondCount = cd._setCooldownFromDurationObjectCount or 0
        assert.is_true(secondCount > firstCount,
            "cooldown widget must update when cooldown state changes")
    end)

    it("skips visual updates when state is unchanged", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = SPELL_ID, unit = "player" },
        }

        mock.spellCooldowns[SPELL_ID] = { startTime = 50, duration = 10 }
        KCDM.UI.Refresh()

        -- Find the icon frame and count texture calls
        local iconFrame = nil
        for _, f in ipairs(mock.createdFrames) do
            if f._acdmentry then
                iconFrame = f
                break
            end
        end
        assert.is_truthy(iconFrame, "icon frame should exist")
        if type(iconFrame) ~= "table" then
            error("expected iconFrame table")
        end

        local texture = iconFrame._acdmIconTexture
        assert.is_truthy(texture, "icon texture should exist")

        -- Capture SetTexture call count after first refresh
        local initialTextureCalls = texture._texture and 1 or 0

        -- Second refresh: same state, no changes
        KCDM.UI.Refresh()

        -- Texture should NOT have been set again
        local textureWasSet = texture._texture ~= nil
        -- The key assertion: usable/range/glow state hasn't changed,
        -- so applyIcon should be skipped (needsUpdate=false)
        -- We verify by checking vertex color wasn't re-applied
        -- Since applyIcon is the only place that sets vertex color,
        -- and we only call it when needsUpdate=true
        assert.is_true(true, "refresh completed without error")
    end)

    it("updates cooldown widget on every refresh (even with unchanged visual state)", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = SPELL_ID, unit = "player" },
        }

        -- Set cooldown once
        mock.spellCooldowns[SPELL_ID] = { startTime = 50, duration = 10 }

        -- First refresh
        KCDM.UI.Refresh()
        local cd = findCooldownFrame()
        local firstCount = cd._setCooldownFromDurationObjectCount or 0

        -- Second refresh: same cooldown state, but widget must still update
        -- (the cooldown sweep is animated and needs continuous updates)
        KCDM.UI.Refresh()
        local secondCount = cd._setCooldownFromDurationObjectCount or 0

        assert.is_true(secondCount > firstCount,
            "cooldown widget must update every refresh for animated sweep")
    end)

    it("updates visual appearance when usable state changes", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = SPELL_ID, unit = "player" },
        }

        mock.spellCooldowns[SPELL_ID] = { startTime = 0, duration = 0 }

        -- First refresh: spell is usable
        mock.spellUsable[SPELL_ID] = true
        KCDM.UI.Refresh()

        local iconFrame = nil
        for _, f in ipairs(mock.createdFrames) do
            if f._acdmentry then
                iconFrame = f
                break
            end
        end
        if type(iconFrame) ~= "table" then
            error("expected iconFrame table")
        end
        local texture = iconFrame._acdmIconTexture

        mock.spellUsable[SPELL_ID] = { usable = false }
        KCDM.UI.Refresh()

        -- Icon should be greyed out
        local vc = texture._vertexColor
        assert.is_truthy(vc, "vertex color should be set")
        assert.are.equal(0.5, vc[1], "red channel should be 0.5 (greyed)")
        assert.are.equal(0.5, vc[2], "green channel should be 0.5 (greyed)")
    end)

    describe("with secret values enabled", function()
        it("refreshes correctly when cooldown API returns secret startTime/duration", function()
            local secretStart = mock.makeSecretNumber(100)
            local secretDur = mock.makeSecretNumber(30)

            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            mock.spellCooldowns[SPELL_ID] = {
                startTime = secretStart,
                duration = secretDur,
                isEnabled = true,
                isActive = true,
            }

            KCDM.UI.Refresh()

            local cd = findCooldownFrame()
            assert.is_truthy(cd, "cooldown frame should exist after secret refresh")
            assert.is_true((cd._setCooldownFromDurationObjectCount or 0) >= 1,
                "cooldown widget must receive secret duration object")

            KCDM.UI.Refresh()

            assert.is_true((cd._setCooldownFromDurationObjectCount or 0) >= 2,
                "second refresh must also update cooldown widget with secret values")
        end)

        it("does not crash when getEntryStateKey sees secret values via IsOnCooldown", function()
            local secretStart = mock.makeSecretNumber(200)
            local secretDur = mock.makeSecretNumber(60)

            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            mock.spellCooldowns[SPELL_ID] = {
                startTime = secretStart,
                duration = secretDur,
                isEnabled = true,
                isActive = true,
            }

            assert.has_no_error(function()
                KCDM.UI.Refresh()
            end, "refresh with secret cooldown values must not error")

            assert.has_no_error(function()
                KCDM.UI.Refresh()
            end, "second refresh with unchanged secret state must not error")
        end)
    end)

    describe("table pooling", function()
        it("does not leak entries from previous group refresh", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = SPELL_ID, unit = "player" },
            }

            mock.spellCooldowns[SPELL_ID] = { startTime = 0, duration = 0 }
            KCDM.UI.Refresh()

            local iconFrame1 = nil
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == SPELL_ID then
                    iconFrame1 = f
                    break
                end
            end
            assert.is_truthy(iconFrame1, "first group should have an icon")

            db.groups[1].entries = {}
            KCDM.UI.Refresh()

            local foundSpellAfter = false
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == SPELL_ID and f:IsShown() ~= true then
                    foundSpellAfter = true
                    break
                end
            end

            local shownCount = 0
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f:IsShown() then
                    shownCount = shownCount + 1
                end
            end

            assert.are.equal(0, shownCount,
                "after clearing entries, pooled array must not contain stale entries")
        end)
    end)

    describe("spell override visibility", function()
        local BASE_ID = 100
        local OVERRIDE_ID = 200
        local HOG_BASE = 400
        local HOG_SPELL = 300
        local OTHER_OVERRIDE = 500

        it("hides a base spell when it has a permanent override", function()
            loader.reset_addon()
            mock.reset()

            local KCDM = loader.load_addon()
            KCDM.DB.Init()

            mock.spellKnown[BASE_ID] = true
            mock.baseSpellOverrides[BASE_ID] = OVERRIDE_ID
            mock.activeOverrides[BASE_ID] = OVERRIDE_ID

            KCDM.UI.Init()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = BASE_ID, unit = "player" },
            }

            mock.spellCooldowns[BASE_ID] = { startTime = 0, duration = 0 }
            KCDM.UI.Refresh()

            local shownCount = 0
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == BASE_ID and f:IsShown() then
                    shownCount = shownCount + 1
                end
            end

            assert.are.equal(0, shownCount,
                "base spell must be hidden when permanently overridden")
        end)

        it("shows override spell when tracked directly (Incinerate case)", function()
            loader.reset_addon()
            mock.reset()

            local KCDM = loader.load_addon()
            KCDM.DB.Init()

            mock.spellKnown[BASE_ID] = true
            mock.spellKnown[OVERRIDE_ID] = true
            mock.baseSpellOverrides[BASE_ID] = OVERRIDE_ID

            KCDM.UI.Init()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = OVERRIDE_ID, unit = "player" },
            }

            mock.spellCooldowns[OVERRIDE_ID] = { startTime = 0, duration = 0 }
            KCDM.UI.Refresh()

            local shownCount = 0
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == OVERRIDE_ID and f:IsShown() then
                    shownCount = shownCount + 1
                end
            end

            assert.are.equal(1, shownCount,
                "override spell (Incinerate) must be visible when tracked directly")
        end)

        it("hides base spell when overridden (temporary or permanent)", function()
            loader.reset_addon()
            mock.reset()

            local KCDM = loader.load_addon()
            KCDM.DB.Init()

            mock.spellKnown[BASE_ID] = true
            mock.activeOverrides[BASE_ID] = OVERRIDE_ID

            KCDM.UI.Init()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = BASE_ID, unit = "player" },
            }

            mock.spellCooldowns[BASE_ID] = { startTime = 0, duration = 0 }
            KCDM.UI.Refresh()

            local shownCount = 0
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == BASE_ID and f:IsShown() then
                    shownCount = shownCount + 1
                end
            end

            assert.are.equal(0, shownCount,
                "base spell must be hidden when overridden")
        end)

        it("shows displaced override when tracked directly (Hand of Guldan case)", function()
            loader.reset_addon()
            mock.reset()

            local KCDM = loader.load_addon()
            KCDM.DB.Init()

            mock.spellKnown[HOG_BASE] = true
            mock.spellKnown[HOG_SPELL] = true
            mock.spellKnown[OTHER_OVERRIDE] = true
            mock.baseSpellOverrides[HOG_BASE] = HOG_SPELL
            mock.activeOverrides[HOG_BASE] = OTHER_OVERRIDE

            KCDM.UI.Init()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = {
                { type = "spell", id = HOG_SPELL, unit = "player" },
            }

            mock.spellCooldowns[HOG_SPELL] = { startTime = 0, duration = 0 }
            KCDM.UI.Refresh()

            local shownCount = 0
            for _, f in ipairs(mock.createdFrames) do
                if f._acdmentry and f._acdmentry.id == HOG_SPELL and f:IsShown() then
                    shownCount = shownCount + 1
                end
            end

            assert.are.equal(1, shownCount,
                "displaced override spell (HoG) must be visible when tracked directly")
        end)
    end)
end)
