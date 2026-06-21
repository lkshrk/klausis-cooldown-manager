describe("ResourceBar runtime bars #unit #resourcebar", function()
    local mock, loader

    local function loadAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()

        _G.Enum = _G.Enum or {}
        _G.Enum.PowerType = {
            Mana = 0,
            HolyPower = 9,
            SoulShards = 7,
            ComboPoints = 4,
            Chi = 12,
            ArcaneCharges = 16,
            Essence = 19,
            Runes = 5,
            Maelstrom = 11,
        }

        rawset(_G, "GetSpecialization", function() return 1 end)
        rawset(_G, "GetSpecializationInfo", function() return 123 end)
        rawset(_G, "UnitAffectingCombat", function() return false end)
        rawset(_G, "InCombatLockdown", function() return false end)
        rawset(_G, "UnitPowerType", function() return 0 end)
        rawset(_G, "UnitPower", function(_, powerType)
            if powerType == 9 then
                return 3
            end
            return 75
        end)
        rawset(_G, "UnitPowerMax", function(_, powerType)
            if powerType == 9 then
                return 5
            end
            return 100
        end)
        rawset(_G, "UnitPowerMissing", function(_, powerType)
            local current = UnitPower("player", powerType)
            local max = UnitPowerMax("player", powerType)
            return max - current
        end)
        rawset(_G, "UnitPowerPercent", function(_, powerType)
            local current = UnitPower("player", powerType)
            local max = UnitPowerMax("player", powerType)
            if max == 0 then
                return 0
            end
            return (current / max) * 100
        end)
        rawset(_G, "UnitHealth", function()
            return 250000
        end)
        rawset(_G, "UnitHealthMax", function()
            return 400000
        end)
        rawset(_G, "UnitHealthMissing", function()
            return 150000
        end)
        rawset(_G, "UnitHealthPercent", function()
            return 62.5
        end)
        rawset(_G, "UnitGetTotalAbsorbs", function()
            return nil
        end)

        rawset(_G, "AbbreviateLargeNumbers", function(value)
            if type(value) ~= "number" then return tostring(value) end
            if value >= 1000000 then
                return string.format("%.1fM", value / 1000000)
            elseif value >= 1000 then
                return string.format("%.0fk", value / 1000)
            end
            return tostring(value)
        end)

        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function findFrameByName(name)
        for _, f in ipairs(mock.createdFrames) do
            if f._frameName == name then
                return f
            end
        end
        return nil
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("creates separate primary, secondary, and health bar frames", function()
        loadAddon()

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        local secondary = findFrameByName("KCDM_ResourceBar")
        local health = findFrameByName("KCDM_HealthBar")

        assert.is_truthy(primary)
        assert.is_truthy(secondary)
        assert.is_truthy(health)
        assert.is_true(primary ~= secondary)
        assert.is_true(primary ~= health)
        assert.is_true(secondary ~= health)
    end)

    it("shows primary independently from secondary enable state", function()
        local KCDM = loadAddon()

        rawset(_G, "UnitClass", function()
            return "Paladin", "PALADIN", 2
        end)

        local db = KCDM.DB.Get()
        db.primaryResourceBar = db.primaryResourceBar or {}
        db.primaryResourceBar.enabled = true
        db.secondaryResourceBar = db.secondaryResourceBar or {}
        db.secondaryResourceBar.enabled = false

        KCDM.UI.ResourceBar.Refresh()

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        local secondary = findFrameByName("KCDM_ResourceBar")

        assert.is_true(primary:IsShown())
        assert.is_false(secondary:IsShown())
    end)

    it("shows health independently from primary and secondary enable state", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = false
        db.secondaryResourceBar.enabled = false
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true

        KCDM.UI.ResourceBar.Refresh()

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        local secondary = findFrameByName("KCDM_ResourceBar")
        local health = findFrameByName("KCDM_HealthBar")

        assert.is_false(primary:IsShown())
        assert.is_false(secondary:IsShown())
        assert.is_true(health:IsShown())
    end)

    it("renders health label formats using health APIs", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("health")

        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "current")
        assert.are.equal("250k", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "currentMax")
        assert.are.equal("250k / 400k", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "missing", "HEALTH")
        assert.are.equal("-150k", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("health", 250000, 400000, "percentage", "HEALTH")
        assert.are.equal("62%", frame.Text:GetText())
    end)

    it("shows health incoming-heal prediction", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.primaryResourceBar.enabled = false
        db.secondaryResourceBar.enabled = false

        rawset(_G, "UnitGetIncomingHeals", function()
            return 200000
        end)

        KCDM.UI.ResourceBar.Refresh()
        KCDM.Events.OnEvent({}, "UNIT_HEAL_PREDICTION", "player")

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.PredictionBar.hidden == false)
        assert.are.equal(400000, health.PredictionBar._minMaxValues[2])
        assert.are.equal(200000, health.PredictionBar._value)
    end)

    it("hides health prediction when there are no incoming heals", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true

        rawset(_G, "UnitGetIncomingHeals", function()
            return 0
        end)

        KCDM.UI.ResourceBar.Refresh()
        KCDM.Events.OnEvent({}, "UNIT_HEAL_PREDICTION", "player")

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.PredictionBar.hidden == true)
        assert.is_true(health.OverhealGlow._hidden == true)
    end)

    it("shows health absorb overlay on the right when configured", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.healthBar.absorb = db.healthBar.absorb or {}
        db.healthBar.absorb.mode = "right"
        db.healthBar.absorb.texture = "Solid"
        db.healthBar.absorb.color = { r = 0.4, g = 0.8, b = 1.0, a = 0.7 }

        rawset(_G, "UnitGetTotalAbsorbs", function()
            return 50000
        end)

        KCDM.UI.ResourceBar.Refresh()

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.AbsorbBar.hidden == false)
        assert.are.equal(400000, health.AbsorbBar._minMaxValues[2])
        assert.are.equal(50000, health.AbsorbBar._value)
    end)

    it("shows health absorb overlay on the left when configured", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.healthBar.absorb = db.healthBar.absorb or {}
        db.healthBar.absorb.mode = "left"

        rawset(_G, "UnitGetTotalAbsorbs", function()
            return 100000
        end)

        KCDM.UI.ResourceBar.Refresh()

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.AbsorbBar.hidden == false)
        assert.are.equal(400000, health.AbsorbBar._minMaxValues[2])
        assert.are.equal(100000, health.AbsorbBar._value)
    end)

    it("hides health absorb overlay when disabled", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.healthBar.absorb = db.healthBar.absorb or {}
        db.healthBar.absorb.mode = "disabled"

        rawset(_G, "UnitGetTotalAbsorbs", function()
            return 100000
        end)

        KCDM.UI.ResourceBar.Refresh()

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.AbsorbBar.hidden == true)
    end)

    it("renders supported label formats and handles none", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 30, 100, "current")
        assert.are.equal("30", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 30, 100, "currentMax")
        assert.are.equal("30 / 100", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 30, 100, "missing", 0)
        assert.are.equal("-25", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 30, 100, "percentage", 0)
        assert.are.equal("75%", frame.Text:GetText())

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 30, 100, "none")
        assert.is_true(frame.Text._hidden)
    end)

    it("renders additional text independently from main text", function()
        local KCDM = loadAddon()
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        local config = KCDM.DB.Get().primaryResourceBar
        config.enabled = true
        config.text.main.labelFormat = "current"
        config.text.additional.labelFormat = "missing"

        KCDM.UI.ResourceBar.Refresh()

        assert.are.equal("75", frame.MainText:GetText())
        assert.are.equal("-25", frame.AdditionalText:GetText())
    end)

    it("uses class color by default for secondary and power color by default for primary", function()
        local KCDM = loadAddon()
        rawset(_G, "RAID_CLASS_COLORS", {
            PALADIN = { r = 1, g = 0.5, b = 0.7 },
        })
        rawset(_G, "UnitClass", function()
            return "Paladin", "PALADIN", 2
        end)
        rawset(_G, "UnitPowerType", function()
            return 0, "MANA"
        end)
        rawset(_G, "PowerBarColor", {
            MANA = { r = 0.1, g = 0.2, b = 0.9 },
        })

        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.secondaryResourceBar.enabled = true

        KCDM.UI.ResourceBar.Refresh()

        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        local secondary = KCDM.UI.ResourceBar.GetFrameForBar("secondary")
        local pr, pg, pb = primary.StatusBar:GetStatusBarColor()
        local sr, sg, sb = secondary.StatusBar:GetStatusBarColor()

        assert.are.same({ 0.1, 0.2, 0.9 }, { pr, pg, pb })
        assert.are.same({ 1, 0.5, 0.7 }, { sr, sg, sb })
    end)

    it("keeps label rendering secret-safe with fallback behavior", function()
        local KCDM = loadAddon()

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        local secretCurrent = mock.makeSecretNumber(12)
        local secretMax = mock.makeSecretNumber(100)

        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", secretCurrent, secretMax, "current")
        end)

        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", secretCurrent, secretMax, "currentMax")
        end)

        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", secretCurrent, secretMax, "missing")
        end)

        assert.has_no_error(function()
            KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", secretCurrent, secretMax, "percentage")
        end)

        assert.are.equal("", frame.Text:GetText())
    end)

    it("applies prediction only when cast cost matches tracked bar power type", function()
        local KCDM = loadAddon()
        rawset(_G, "UnitClass", function()
            return "Paladin", "PALADIN", 2
        end)

        local db = KCDM.DB.Get()
        db.primaryResourceBar = db.primaryResourceBar or {}
        db.primaryResourceBar.enabled = true
        db.secondaryResourceBar = db.secondaryResourceBar or {}
        db.secondaryResourceBar.enabled = true

        rawset(_G.C_Spell, "GetSpellPowerCost", function()
            return {
                { type = 9, cost = 2 },
            }
        end)

        KCDM.UI.ResourceBar.Refresh()
        KCDM.Events.OnEvent({}, "UNIT_SPELLCAST_START", "player", "cast-1", 12345)

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        local secondary = findFrameByName("KCDM_ResourceBar")

        assert.is_true(primary.PredictionBar.hidden == true)
        assert.is_true(secondary.PredictionBar.hidden == false)
    end)

    it("shows primary prediction from costPercent for mana spells", function()
        local KCDM = loadAddon()
        rawset(_G, "UnitClass", function()
            return "Mage", "MAGE", 8
        end)

        local db = KCDM.DB.Get()
        db.primaryResourceBar = db.primaryResourceBar or {}
        db.primaryResourceBar.enabled = true
        db.secondaryResourceBar = db.secondaryResourceBar or {}
        db.secondaryResourceBar.enabled = false

        rawset(_G.C_Spell, "GetSpellPowerCost", function()
            return {
                { type = 0, costPercent = 25 },
            }
        end)

        KCDM.UI.ResourceBar.Refresh()

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        primary.StatusBar:SetWidth(196)
        KCDM.Events.OnEvent({}, "UNIT_SPELLCAST_START", "player", "cast-2", 67890)

        assert.is_true(primary.PredictionBar.hidden == false)
        assert.are.equal(49, primary.PredictionBar:GetWidth())
    end)

    it("cost prediction sets StatusBar to remaining value and PredictionBar to original", function()
        local KCDM = loadAddon()
        rawset(_G, "UnitClass", function()
            return "Paladin", "PALADIN", 2
        end)

        -- HolyPower: current=3, max=5, cost=2 → remaining=1
        rawset(_G, "UnitPowerType", function()
            return 9, "HOLYPOWER"
        end)
        rawset(_G, "UnitPower", function(_, powerType)
            if powerType == 9 then return 3 end
            return 0
        end)
        rawset(_G, "UnitPowerMax", function(_, powerType)
            if powerType == 9 then return 5 end
            return 0
        end)

        local db = KCDM.DB.Get()
        db.secondaryResourceBar.enabled = true

        rawset(_G.C_Spell, "GetSpellPowerCost", function()
            return { { type = 9, cost = 2 } }
        end)

        KCDM.UI.ResourceBar.Refresh()
        KCDM.Events.OnEvent({}, "UNIT_SPELLCAST_START", "player", "cast-1", 12345)

        local secondary = findFrameByName("KCDM_ResourceBar")
        assert.is_false(secondary.PredictionBar.hidden)
        -- StatusBar shows remaining (3-2=1), PredictionBar shows original (3)
        assert.are.equal(1, secondary.StatusBar._value)
        assert.are.equal(3, secondary.PredictionBar._value)
    end)

    it("prediction color is luminance-adjusted from the bar color", function()
        local KCDM = loadAddon()
        rawset(_G, "UnitClass", function()
            return "Mage", "MAGE", 8
        end)
        rawset(_G, "UnitPowerType", function()
            return 0, "MANA"
        end)
        rawset(_G, "PowerBarColor", {
            MANA = { r = 0.1, g = 0.2, b = 0.9 },
        })

        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true

        rawset(_G.C_Spell, "GetSpellPowerCost", function()
            return { { type = 0, costPercent = 25 } }
        end)

        KCDM.UI.ResourceBar.Refresh()

        local primary = findFrameByName("KCDM_PrimaryResourceBar")
        primary.StatusBar:SetWidth(200)
        KCDM.Events.OnEvent({}, "UNIT_SPELLCAST_START", "player", "cast-3", 99999)

        assert.is_false(primary.PredictionBar.hidden)

        -- mana blue (0.1, 0.2, 0.9): luminance ≈ 0.23 → mix toward white by 35%
        -- predR = 0.1 + 0.9*0.35 = 0.415, predG = 0.2 + 0.8*0.35 = 0.48, predB = 0.9 + 0.1*0.35 = 0.935
        local c = primary.PredictionBar._statusBarColor
        assert.is_truthy(c)
        assert.is_near(0.415, c[1], 0.001)
        assert.is_near(0.48, c[2], 0.001)
        assert.is_near(0.935, c[3], 0.001)

        -- prediction bar color must differ from the source bar color
        local sc = primary.StatusBar._statusBarColor
        assert.is_true(c[1] ~= sc[1] or c[2] ~= sc[2] or c[3] ~= sc[3])
    end)

    it("absorb bar hides when absorb amount is zero", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.healthBar.absorb = db.healthBar.absorb or {}
        db.healthBar.absorb.mode = "right"

        rawset(_G, "UnitGetTotalAbsorbs", function()
            return 0
        end)

        KCDM.UI.ResourceBar.Refresh()

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_true(health.AbsorbBar.hidden)
    end)

    it("absorb bar applies configured color", function()
        local KCDM = loadAddon()

        local db = KCDM.DB.Get()
        db.healthBar = db.healthBar or {}
        db.healthBar.enabled = true
        db.healthBar.absorb = db.healthBar.absorb or {}
        db.healthBar.absorb.mode = "left"
        db.healthBar.absorb.color = { r = 0.4, g = 0.8, b = 1.0, a = 0.7 }

        rawset(_G, "UnitGetTotalAbsorbs", function()
            return 30000
        end)

        KCDM.UI.ResourceBar.Refresh()

        local health = findFrameByName("KCDM_HealthBar")
        assert.is_truthy(health)
        assert.is_false(health.AbsorbBar.hidden)
        local c = health.AbsorbBar._statusBarColor
        assert.is_truthy(c)
        assert.are.equal(0.4, c[1])
        assert.are.equal(0.8, c[2])
        assert.are.equal(1.0, c[3])
        assert.are.equal(0.7, c[4])
    end)

    it("missing format uses UnitPowerMissing for non-health power types", function()
        local KCDM = loadAddon()

        -- UnitPower(mana) = 75, UnitPowerMax(mana) = 100 → missing = 25
        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")

        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 75, 100, "missing", 0)
        assert.are.equal("-25", frame.Text:GetText())
    end)

    it("missing format returns empty string when no missing power", function()
        local KCDM = loadAddon()

        rawset(_G, "UnitPowerMissing", function()
            return 0
        end)

        local frame = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        KCDM.UI.ResourceBar.SetFrameLabelForBar("primary", 100, 100, "missing", 0)
        assert.are.equal("", frame.Text:GetText())
    end)
end)
