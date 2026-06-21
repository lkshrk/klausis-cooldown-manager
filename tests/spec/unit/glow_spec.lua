describe("Glow module #unit", function()
    local mock, loader

    local function installLibCustomGlow()
        local calls = {
            pixelStarts = {},
            pixelStops = {},
            autocastStarts = {},
            autocastStops = {},
        }
        local lib = {}

        lib.PixelGlow_Start = function(...)
            calls.pixelStarts[#calls.pixelStarts + 1] = { ... }
        end

        lib.PixelGlow_Stop = function(...)
            calls.pixelStops[#calls.pixelStops + 1] = { ... }
        end

        lib.AutoCastGlow_Start = function(...)
            calls.autocastStarts[#calls.autocastStarts + 1] = { ... }
        end

        lib.AutoCastGlow_Stop = function(...)
            calls.autocastStops[#calls.autocastStops + 1] = { ... }
        end

        rawset(_G, "LibStub", function(name)
            if name == "LibCustomGlow-1.0" then
                return lib
            end
            return nil
        end)

        return calls
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("does nothing in ApplyProc when entry is not a table", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()

        KCDM.UI.Glow.ApplyProc({ frame = {} }, nil, "pixel_default")

        assert(#calls.pixelStarts == 0)
        assert(#calls.pixelStops == 0)
    end)

    it("does nothing in ApplyProc when LibCustomGlow is unavailable", function()
        local KCDM = loader.load_addon()
        local ok = pcall(function()
            rawset(_G, "LibStub", nil)
            KCDM.Events.IsSpellGlowing = function()
                return true
            end
            KCDM.UI.Glow.ApplyProc({ frame = {} }, { type = "spell", id = 12345, unit = "player" }, "pixel_default")
        end)

        assert(ok == true)
    end)

    it("starts pixel glow in ApplyProc when the spell is glowing", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {}

        KCDM.Events.IsSpellGlowing = function(entryType, id, unit)
            return entryType == "spell" and id == 12345 and unit == "player"
        end

        KCDM.UI.Glow.ApplyProc({ frame = frame }, { type = "spell", id = 12345, unit = "player" }, "pixel_default")

        assert(#calls.pixelStarts == 1)
        assert(frame == calls.pixelStarts[1][1])
        assert(calls.pixelStarts[1][3] == 8)
        assert(calls.pixelStarts[1][10] == "procGlow")
        assert(frame._acdProcGlowState == true)
        assert(frame._acdProcGlowEffect == "pixel_default")
    end)

    it("stops pixel glow in ApplyProc when the spell is no longer glowing", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {}
        local isGlowing = true

        KCDM.Events.IsSpellGlowing = function()
            return isGlowing
        end

        KCDM.UI.Glow.ApplyProc({ frame = frame }, { type = "spell", id = 12345, unit = "player" }, "pixel_default")
        isGlowing = false
        KCDM.UI.Glow.ApplyProc({ frame = frame }, { type = "spell", id = 12345, unit = "player" }, "pixel_default")

        assert(#calls.pixelStops == 1)
        assert(frame == calls.pixelStops[1][1])
        assert(calls.pixelStops[1][2] == "procGlow")
        assert(frame._acdProcGlowState == nil)
        assert(frame._acdProcGlowEffect == nil)
    end)

    it("uses the solid_border proc glow variant", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()

        KCDM.Events.IsSpellGlowing = function()
            return true
        end

        KCDM.UI.Glow.ApplyProc({ frame = {} }, { type = "spell", id = 12345, unit = "player" }, "solid_border")

        assert(#calls.pixelStarts == 1)
        assert(calls.pixelStarts[1][3] == 1)
        assert(calls.pixelStarts[1][10] == "procGlow")
    end)

    it("stops proc glow when procEffect is none", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {
            _acdProcGlowState = true,
            _acdProcGlowEffect = "pixel_default",
        }

        KCDM.UI.Glow.ApplyProc({ frame = frame }, { type = "spell", id = 12345, unit = "player" }, "none")

        assert(#calls.pixelStops == 1)
        assert(frame == calls.pixelStops[1][1])
        assert(calls.pixelStops[1][2] == "procGlow")
        assert(frame._acdProcGlowState == nil)
    end)

    it("does nothing in ApplyAutocast when LibCustomGlow is unavailable", function()
        local KCDM = loader.load_addon()
        local ok = pcall(function()
            rawset(_G, "LibStub", nil)
            KCDM.UI.Glow.ApplyAutocast({ frame = {} }, {
                unit = "player",
                GetAutocastStatus = function()
                    return true, true
                end,
            }, "autocast_default")
        end)

        assert(ok == true)
    end)

    it("does nothing in ApplyAutocast for pet spells when allowed and enabled are nil", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()

        KCDM.UI.Glow.ApplyAutocast({ frame = {} }, {
            unit = "pet",
            GetAutocastStatus = function()
                return nil, nil
            end,
        }, "autocast_default")

        assert(#calls.autocastStarts == 0)
        assert(#calls.autocastStops == 0)
    end)

    it("starts autocast glow in ApplyAutocast when allowed and enabled", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {}

        KCDM.UI.Glow.ApplyAutocast({ frame = frame }, {
            unit = "player",
            GetAutocastStatus = function()
                return true, true
            end,
        }, "autocast_default")

        assert(#calls.autocastStarts == 1)
        assert(frame == calls.autocastStarts[1][1])
        assert(calls.autocastStarts[1][8] == "autocastGlow")
        assert(frame._acdAutocastState == true)
        assert(frame._acdAutocastEffect == "autocast_default")
    end)

    it("stops autocast glow in ApplyAutocast when it is not allowed", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {}
        local allowed = true

        local entry = {
            unit = "player",
            GetAutocastStatus = function()
                return allowed, true
            end,
        }

        KCDM.UI.Glow.ApplyAutocast({ frame = frame }, entry, "autocast_default")
        allowed = false
        KCDM.UI.Glow.ApplyAutocast({ frame = frame }, entry, "autocast_default")

        assert(#calls.autocastStops == 1)
        assert(frame == calls.autocastStops[1][1])
        assert(calls.autocastStops[1][2] == "autocastGlow")
        assert(frame._acdAutocastState == nil)
        assert(frame._acdAutocastEffect == nil)
    end)

    it("clears all glow state fields in StopAll", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()
        local frame = {
            _acdProcGlowState = true,
            _acdAutocastState = true,
            _acdProcGlowEffect = "pixel_default",
            _acdAutocastEffect = "autocast_default",
        }

        KCDM.UI.Glow.StopAll(frame)

        assert(#calls.pixelStops == 1)
        assert(#calls.autocastStops == 1)
        assert(frame._acdProcGlowState == nil)
        assert(frame._acdAutocastState == nil)
        assert(frame._acdProcGlowEffect == nil)
        assert(frame._acdAutocastEffect == nil)
    end)

    it("does nothing in StopAll when frame is not a table", function()
        local KCDM = loader.load_addon()
        local calls = installLibCustomGlow()

        KCDM.UI.Glow.StopAll(nil)

        assert(#calls.pixelStops == 0)
        assert(#calls.autocastStops == 0)
    end)

    it("delegates Cleanup to StopAll", function()
        local KCDM = loader.load_addon()
        local frame = {}
        local captured = nil

        KCDM.UI.Glow.StopAll = function(targetFrame)
            captured = targetFrame
        end

        KCDM.UI.Glow.Cleanup({ frame = frame })

        assert(frame == captured)
    end)
end)
