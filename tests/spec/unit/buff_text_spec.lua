describe("Buff text configuration #unit #config #bufftext", function()
    local mock, loader

    local function loadConfig()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        return KCDM
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("uses orange color as default for buff text", function()
        local KCDM = loadConfig()
        local defaultProfile = KCDM.Profile.GetDefaultProfile()

        assert.are.equal(1.0, defaultProfile.config.text.buff.color.r)
        assert.are.equal(0.72, defaultProfile.config.text.buff.color.g)
        assert.are.equal(0.22, defaultProfile.config.text.buff.color.b)
        assert.are.equal(1.0, defaultProfile.config.text.buff.color.a)
    end)

    it("centers buff text by default", function()
        local KCDM = loadConfig()
        local defaultProfile = KCDM.Profile.GetDefaultProfile()

        assert.are.equal("CENTER", defaultProfile.config.text.buff.point)
        assert.are.equal("CENTER", defaultProfile.config.text.buff.relativePoint)
    end)

    it("ensures group has buff text config", function()
        local KCDM = loadConfig()
        local group = KCDM.DB.Groups.Get(1)

        group.text = group.text or {}
        KCDM.Config._internal.EnsureGroupTextConfig(group, "buff")

        assert.is_table(group.text.buff)
        assert.are.equal(14, group.text.buff.fontSize)
    end)
end)
