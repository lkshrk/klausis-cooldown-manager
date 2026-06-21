---@diagnostic disable: undefined-global, undefined-field
describe("ResourceBar secret-value token rendering #unit #resourcebar #secret", function()
    local mock, loader

    local function setupMocks()
        _G.Enum = _G.Enum or {}
        _G.Enum.PowerType = {
            Mana = 0, HolyPower = 9, SoulShards = 7, ComboPoints = 4,
            Chi = 12, ArcaneCharges = 16, Essence = 19, Runes = 5, Maelstrom = 11,
        }

        rawset(_G, "GetSpecialization", function() return 1 end)
        rawset(_G, "GetSpecializationInfo", function() return 123 end)
        rawset(_G, "UnitAffectingCombat", function() return true end)
        rawset(_G, "InCombatLockdown", function() return true end)
        rawset(_G, "UnitPowerType", function() return 0 end)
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

    it("{cur} with secret value renders abbreviated via AbbreviateLargeNumbers", function()
        local KCDM = loadAddon()
        local secretCur = mock.makeSecretNumber(250000)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, 400000, 0, {
            main = { template = "{cur}" },
            additional = { template = "" },
        })
        -- Mock AbbreviateLargeNumbers unwraps the secret and abbreviates.
        -- Live WoW: engine returns a secret abbreviated string; widget renders it.
        assert.are.equal("250k", frame.MainText:GetText())
    end)

    it("{cur} / {max} with both secrets renders abbreviated", function()
        local KCDM = loadAddon()
        local secretCur = mock.makeSecretNumber(250000)
        local secretMax = mock.makeSecretNumber(400000)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, secretMax, 0, {
            main = { template = "{cur} / {max}" },
            additional = { template = "" },
        })
        assert.are.equal("250k / 400k", frame.MainText:GetText())
    end)

    it("secret {cur} below 1k passes through unchanged", function()
        local KCDM = loadAddon()
        local secretCur = mock.makeSecretNumber(75)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, 100, 0, {
            main = { template = "{cur}" },
            additional = { template = "" },
        })
        assert.are.equal("75", frame.MainText:GetText())
    end)

    it("missing label format abbreviates for non-secret values", function()
        local KCDM = loadAddon()
        rawset(_G, "UnitHealthMissing", function() return 150000 end)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("health")
        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "missing", "HEALTH")
        assert.are.equal("-150k", frame.Text:GetText())
    end)

    it("missing label format abbreviates secret values via engine path", function()
        local KCDM = loadAddon()
        local secretMissing = mock.makeSecretNumber(150000)
        rawset(_G, "UnitHealthMissing", function() return secretMissing end)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("health")
        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "missing", "HEALTH")
        assert.are.equal("-150k", frame.Text:GetText())
    end)

    it("no throw when cur and max are both secret via token path", function()
        local KCDM = loadAddon()
        local secretCur = mock.makeSecretNumber(250000)
        local secretMax = mock.makeSecretNumber(400000)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, secretMax, 0, {
                main = { template = "{cur}/{max}" },
                additional = { template = "" },
            })
        end)
        assert.are.equal("250k/400k", frame.MainText:GetText())
    end)

    it("template rendering does not compare secret-string results to literals", function()
        -- Regression: Labels.lua:155 used `value ~= ""` on the token result.
        -- In live WoW, AbbreviateLargeNumbers(secret) returns a SECRET STRING
        -- which errors on `== ""` comparison. Simulate that by returning a
        -- secret-wrapped string that throws on equality with any literal.
        local SecretString = {}
        SecretString.__index = SecretString
        SecretString.__tostring = function(self) return self._value end
        SecretString.__concat = function(a, b) return tostring(a) .. tostring(b) end
        SecretString.__eq = function() error("attempt to compare a secret value", 2) end
        SecretString.__lt = function() error("attempt to compare a secret value", 2) end
        SecretString.__le = function() error("attempt to compare a secret value", 2) end

        local KCDM = loadAddon()
        rawset(_G, "AbbreviateLargeNumbers", function(value)
            local numeric = value
            if mock.isSecretNumber(value) then
                numeric = value._value
            end
            if type(numeric) ~= "number" then return tostring(numeric) end
            local formatted
            if numeric >= 1000000 then
                formatted = string.format("%.1fM", numeric / 1000000)
            elseif numeric >= 1000 then
                formatted = string.format("%.0fk", numeric / 1000)
            else
                formatted = tostring(numeric)
            end
            -- Input was secret → output wraps as secret string that errors on
            -- literal comparison, matching live SecretArguments behavior.
            if mock.isSecretNumber(value) then
                return setmetatable({ _value = formatted }, SecretString)
            end
            return formatted
        end)

        local secretCur = mock.makeSecretNumber(250000)
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelsForBar("primary", secretCur, 400000, 0, {
                main = { template = "{cur}" },
                additional = { template = "" },
            })
        end)
    end)
end)
