describe("Text settings defaults #unit #config #text", function()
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

    it("defaults scaleWithIcon to true for cooldown text", function()
        local KCDM = loadConfig()
        local defaultProfile = KCDM.Profile.GetDefaultProfile()

        assert.is_true(defaultProfile.config.text.primaryText.scaleWithIcon)
    end)

    it("defaults scaleWithIcon to true for charges text", function()
        local KCDM = loadConfig()
        local defaultProfile = KCDM.Profile.GetDefaultProfile()

        assert.is_true(defaultProfile.config.text.altText.scaleWithIcon)
    end)

    it("defaults scaleWithIcon to true for buff text", function()
        local KCDM = loadConfig()
        local defaultProfile = KCDM.Profile.GetDefaultProfile()

        assert.is_true(defaultProfile.config.text.buff.scaleWithIcon)
    end)

    it("preserves scaleWithIcon false when explicitly set", function()
        local KCDM = loadConfig()
        local group = KCDM.DB.Groups.Get(1)

        group.text = group.text or {}
        group.text.primaryText = { scaleWithIcon = false }

        KCDM.Config._internal.EnsureGroupTextConfig(group, "primaryText")

        assert.is_false(group.text.primaryText.scaleWithIcon)
    end)

    it("applies scaleWithIcon true when not explicitly set", function()
        local KCDM = loadConfig()
        local group = KCDM.DB.Groups.Get(1)

        group.text = group.text or {}
        group.text.primaryText = {}

        KCDM.Config._internal.EnsureGroupTextConfig(group, "primaryText")

        assert.is_true(group.text.primaryText.scaleWithIcon)
    end)
end)
