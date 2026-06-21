---@diagnostic disable: undefined-global, undefined-field
describe("ResourceBar token templates #unit #resourcebar #tracker", function()
    local mock, loader

    local function setupMocks()
        _G.Enum = _G.Enum or {}
        _G.Enum.PowerType = {
            Mana = 0, HolyPower = 9, SoulShards = 7, ComboPoints = 4,
            Chi = 12, ArcaneCharges = 16, Essence = 19, Runes = 5, Maelstrom = 11,
        }

        rawset(_G, "GetSpecialization", function() return 1 end)
        rawset(_G, "GetSpecializationInfo", function() return 123 end)
        rawset(_G, "UnitAffectingCombat", function() return false end)
        rawset(_G, "InCombatLockdown", function() return false end)
        rawset(_G, "UnitPowerType", function() return 0 end)
        rawset(_G, "UnitPower", function(_, powerType)
            if powerType == 9 then return 3 end
            return 75
        end)
        rawset(_G, "UnitPowerMax", function(_, powerType)
            if powerType == 9 then return 5 end
            return 100
        end)
        rawset(_G, "UnitPowerMissing", function(_, powerType)
            return UnitPowerMax("player", powerType) - UnitPower("player", powerType)
        end)
        rawset(_G, "UnitPowerPercent", function(_, powerType)
            local cur, max = UnitPower("player", powerType), UnitPowerMax("player", powerType)
            if max == 0 then return 0 end
            return (cur / max) * 100
        end)
        rawset(_G, "UnitHealth", function() return 250000 end)
        rawset(_G, "UnitHealthMax", function() return 400000 end)
        rawset(_G, "UnitHealthMissing", function() return 150000 end)
        rawset(_G, "UnitHealthPercent", function() return 62.5 end)
        rawset(_G, "UnitGetTotalAbsorbs", function() return nil end)
        rawset(_G, "AbbreviateLargeNumbers", function(value)
            if type(value) ~= "number" then return tostring(value) end
            return tostring(value)
        end)
    end

    local function loadAddon()
        loader.reset_addon()
        mock.reset()
        local KCDM = loader.load_addon()
        setupMocks()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("{cur} token renders current value", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{cur}" },
            additional = { template = "" },
        })
        assert.are.equal("75", frame.MainText:GetText())
    end)

    it("{cur} / {max} token renders current and max", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{cur} / {max}" },
            additional = { template = "" },
        })
        assert.are.equal("75 / 100", frame.MainText:GetText())
    end)

    it("{pct} token renders integer percentage", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{pct}%" },
            additional = { template = "" },
        })
        assert.are.equal("75%", frame.MainText:GetText())
    end)

    it("{deficit} token renders missing amount", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "-{deficit}" },
            additional = { template = "" },
        })
        assert.are.equal("-25", frame.MainText:GetText())
    end)

    it("combines multiple tokens in a single template", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{cur}/{max} ({pct}%)" },
            additional = { template = "" },
        })
        assert.are.equal("75/100 (75%)", frame.MainText:GetText())
    end)

    it("empty template hides the font string", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "" },
            additional = { template = "" },
        })
        assert.is_true(frame.MainText._hidden)
    end)

    it("template on additional text renders independently", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{cur}" },
            additional = { template = "{pct}%" },
        })
        assert.are.equal("75", frame.MainText:GetText())
        assert.are.equal("75%", frame.AdditionalText:GetText())
    end)

    it("health bar template uses HEALTH powerType for pct/deficit", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("health")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("health", 250000, 400000, "HEALTH", {
            main = { template = "{pct}% (-{deficit})" },
            additional = { template = "" },
        })
        assert.are.equal("62% (-150000)", frame.MainText:GetText())
    end)

    it("template takes precedence over labelFormat fallback", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { template = "{cur}", labelFormat = "currentMax" },
            additional = { template = "" },
        })
        assert.are.equal("75", frame.MainText:GetText())
    end)

    it("forwards secret {cur} through widget's SetFormattedText path", function()
        local KCDM = loadAddon()
        local mock_lib = require("tests.mocks.init")
        local secretCur = mock_lib.makeSecretNumber(75)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, 100, 0, {
            main = { template = "{cur}" },
            additional = { template = "" },
        })
        -- Widget path unwraps secret for rendering; feature remains visible.
        assert.are.equal("75", frame.MainText:GetText())
    end)

    it("renders combined template when {cur} and {max} are both secret", function()
        local KCDM = loadAddon()
        local mock_lib = require("tests.mocks.init")
        local secretCur = mock_lib.makeSecretNumber(75)
        local secretMax = mock_lib.makeSecretNumber(100)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, secretMax, 0, {
            main = { template = "{cur} / {max}" },
            additional = { template = "" },
        })
        assert.are.equal("75 / 100", frame.MainText:GetText())
    end)

    it("falls back to labelFormat when template is nil", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", 75, 100, 0, {
            main = { labelFormat = "currentMax" },
            additional = { labelFormat = "none" },
        })
        assert.are.equal("75 / 100", frame.MainText:GetText())
    end)
end)
