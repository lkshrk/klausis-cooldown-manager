local mock = require("tests.mocks.init")
local loader = require("tests.support.addon_loader")

describe("CastBar event handling #unit", function()
    before_each(function()
        mock.setup()
    end)

    after_each(function()
        mock.reset()
    end)

    it("keeps an active castbar visible when a failed spellcast event has a different castID", function()
        local KCDM = loader.load_addon()
        local savedUnitCastingInfo = _G.UnitCastingInfo

        local db = KCDM.DB.Get()
        db.castBar = db.castBar or {}
        db.castBar.enabled = true
        db.castBar.visibilityMode = "onCast"
        db.castBar.showIcon = true
        db.castBar.showSpellName = true
        db.castBar.showCastTime = true

        rawset(_G, "UnitCastingInfo", function(unit)
            if unit ~= "player" then
                return nil
            end

            return "Fireball", nil, 136048, 1000, 4000, nil, "active-cast", false, 133
        end)

        local ok, err = pcall(function()
            KCDM.UI.CastBar.OnUnitSpellcastStart("player", "active-cast", 133)

            assert.is_true(KCDM.UI.CastBar.IsCasting())
            assert.is_true(KCDM.UI.CastBar.IsFrameShown())

            local frame = KCDM.UI.CastBar.GetFrame()
            assert.is_truthy(frame)
            assert.are.equal("Fireball", frame.SpellNameText:GetText())

            KCDM.UI.CastBar.OnUnitSpellcastFailed("player", "spam-cast", 116)

            assert.is_true(KCDM.UI.CastBar.IsCasting())
            assert.is_true(KCDM.UI.CastBar.IsFrameShown())
            assert.are.equal("Fireball", frame.SpellNameText:GetText())
        end)

        rawset(_G, "UnitCastingInfo", savedUnitCastingInfo)

        assert.is_true(ok, err)
    end)

    it("clears the active castbar when the failed event matches the active castID", function()
        local KCDM = loader.load_addon()
        local savedUnitCastingInfo = _G.UnitCastingInfo

        local db = KCDM.DB.Get()
        db.castBar = db.castBar or {}
        db.castBar.enabled = true
        db.castBar.visibilityMode = "onCast"
        db.castBar.showIcon = true
        db.castBar.showSpellName = true
        db.castBar.showCastTime = true

        rawset(_G, "UnitCastingInfo", function(unit)
            if unit ~= "player" then
                return nil
            end

            return "Fireball", nil, 136048, 1000, 4000, nil, "active-cast", false, 133
        end)

        local ok, err = pcall(function()
            KCDM.UI.CastBar.OnUnitSpellcastStart("player", "active-cast", 133)
            assert.is_true(KCDM.UI.CastBar.IsCasting())

            KCDM.UI.CastBar.OnUnitSpellcastFailed("player", "active-cast", 133)

            assert.is_false(KCDM.UI.CastBar.IsCasting())
            assert.is_false(KCDM.UI.CastBar.IsFrameShown())
        end)

        rawset(_G, "UnitCastingInfo", savedUnitCastingInfo)

        assert.is_true(ok, err)
    end)

    it("uses duration objects for active cast timing without Lua time math", function()
        local KCDM = loader.load_addon()
        local savedUnitCastingInfo = _G.UnitCastingInfo
        local savedUnitCastingDuration = _G.UnitCastingDuration

        local db = KCDM.DB.Get()
        db.castBar = db.castBar or {}
        db.castBar.enabled = true
        db.castBar.visibilityMode = "onCast"
        db.castBar.showIcon = true
        db.castBar.showSpellName = true
        db.castBar.showCastTime = true

        rawset(_G, "UnitCastingInfo", function(unit)
            if unit ~= "player" then
                return nil
            end

            return "Fireball", nil, 136048, 1000, 4000, nil, "active-cast", false, 133
        end)

        rawset(_G, "UnitCastingDuration", function(unit)
            if unit ~= "player" then
                return nil
            end

            return KCDM.Duration.CreateFromStart(1, 3, 1)
        end)

        local ok, err = pcall(function()
            KCDM.UI.CastBar.OnUnitSpellcastStart("player", "active-cast", 133)

            local frame = KCDM.UI.CastBar.GetFrame()
            assert.is_truthy(frame)
            assert.is_true((frame.StatusBar._setTimerDurationCount or 0) >= 1)
            assert.are.equal(3, frame.StatusBar._setTimerDurationArgs.snapshot.duration)
        end)

        rawset(_G, "UnitCastingInfo", savedUnitCastingInfo)
        rawset(_G, "UnitCastingDuration", savedUnitCastingDuration)

        assert.is_true(ok, err)
    end)
end)
