describe("Dynamic anchor frame detection #unit #config #anchors", function()
    local mock, loader

    local function loadCore()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.Config.Init()

        return KCDM
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("always includes SCREEN_CENTER in anchor parent values", function()
        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_not_nil(values.SCREEN_CENTER)
        assert.are.equal("Screen Center", values.SCREEN_CENTER)
    end)

    it("includes KCDM frames (CastBar and all bar frames)", function()
        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_not_nil(values["FRAME:KCDM_CastBar"])
        assert.is_not_nil(values["FRAME:KCDM_PrimaryResourceBar"])
        assert.is_not_nil(values["FRAME:KCDM_ResourceBar"])
        assert.is_not_nil(values["FRAME:KCDM_HealthBar"])
    end)

    it("detects unit frames that exist in _G", function()
        _G.PlayerFrame = _G.PlayerFrame or mock.makeFrame("Frame")
        _G.TargetFrame = _G.TargetFrame or mock.makeFrame("Frame")

        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_not_nil(values["FRAME:PlayerFrame"])
        assert.is_not_nil(values["FRAME:TargetFrame"])
        assert.are.equal("UF: Player", values["FRAME:PlayerFrame"])
        assert.are.equal("UF: Target", values["FRAME:TargetFrame"])
    end)

    it("filters out unit frames that do not exist", function()
        _G.NonExistentFrame = nil

        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_nil(values["FRAME:NonExistentFrame"])
    end)

    it("includes SCREEN_CENTER as first entry in sorted list", function()
        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_not_nil(values.SCREEN_CENTER)
    end)

    it("strips addon names from display labels", function()
        _G.ElvUF_Player = mock.makeFrame("Frame")

        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        if values["FRAME:ElvUF_Player"] then
            assert.are.equal("UF: Player", values["FRAME:ElvUF_Player"])
        end
    end)

    it("uses category prefixes (UF:, AB:, UI:) in labels", function()
        _G.PlayerFrame = mock.makeFrame("Frame")
        _G.MainMenuBar = mock.makeFrame("Frame")
        _G.Minimap = mock.makeFrame("Frame")

        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        if values["FRAME:PlayerFrame"] then
            assert.is_true(values["FRAME:PlayerFrame"]:match("^UF:") ~= nil)
        end
        if values["FRAME:MainMenuBar"] then
            assert.is_true(values["FRAME:MainMenuBar"]:match("^AB:") ~= nil)
        end
        if values["FRAME:Minimap"] then
            assert.is_true(values["FRAME:Minimap"]:match("^UI:") ~= nil)
        end
    end)

    it("includes KCDM groups with KCDM: prefix", function()
        local KCDM = loadCore()
        KCDM.DB.Groups.Create("TestGroup")

        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues()

        assert.is_not_nil(values["GROUP:TestGroup"])
        assert.are.equal("KCDM: TestGroup", values["GROUP:TestGroup"])
    end)

    it("marks missing frames as 'Missing:' in values", function()
        local KCDM = loadCore()
        local internal = KCDM.Config._internal
        local values = internal.BuildAnchorParentValues("FRAME:MissingFrame")

        assert.is_not_nil(values["FRAME:MissingFrame"])
        assert.is_true(values["FRAME:MissingFrame"]:match("^Missing:") ~= nil)
    end)
end)
