---@diagnostic disable: undefined-global, undefined-field
describe("ResourceBar separators #unit #resourcebar #tracker", function()
    local mock, loader

    local function setupMocks()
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
            if powerType == 9 then return 3 end
            return 75
        end)
        rawset(_G, "UnitPowerMax", function(_, powerType)
            if powerType == 9 then return 5 end
            return 100
        end)
        rawset(_G, "UnitHealth", function() return 250000 end)
        rawset(_G, "UnitHealthMax", function() return 400000 end)
        rawset(_G, "UnitHealthPercent", function() return 62.5 end)
        rawset(_G, "UnitGetTotalAbsorbs", function() return nil end)
        rawset(_G, "AbbreviateLargeNumbers", function(value) return tostring(value) end)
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

    local function countVisibleSeparators(frame)
        local n = 0
        if type(frame.Separators) ~= "table" then return 0 end
        for _, sep in ipairs(frame.Separators) do
            if sep and sep._hidden ~= true then
                n = n + 1
            end
        end
        return n
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("renders percent-mode separators across any bar, not just secondary", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.primaryResourceBar.separators = { mode = "percent", step = 25, values = {} }

        KCDM.UI.ResourceBar.Refresh()

        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        -- step=25 on a 0-100 percent scale → 25, 50, 75 (3 inner dividers).
        assert.are.equal(3, countVisibleSeparators(primary))
    end)

    it("renders absolute-mode separators only for values inside (0, max)", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.primaryResourceBar.separators = {
            mode = "absolute",
            step = 20,
            values = { 20, 50, 80, 120 }, -- max=100 (mana); 120 is out of range.
        }

        KCDM.UI.ResourceBar.Refresh()
        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.are.equal(3, countVisibleSeparators(primary))
    end)

    it("none mode hides all separators", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        -- First render with percent to create separator textures.
        db.primaryResourceBar.separators = { mode = "percent", step = 20, values = {} }
        KCDM.UI.ResourceBar.Refresh()
        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        assert.is_true(countVisibleSeparators(primary) > 0)

        -- Flip to none; existing textures must hide.
        db.primaryResourceBar.separators.mode = "none"
        KCDM.UI.ResourceBar.Refresh()
        assert.are.equal(0, countVisibleSeparators(primary))
    end)

    it("reverseFill-aware positioning mirrors separators when reverseFill=true", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()
        db.primaryResourceBar.enabled = true
        db.primaryResourceBar.separators = { mode = "percent", step = 25, values = {} }

        -- Baseline: no drain.
        db.primaryResourceBar.reverseFill = false
        KCDM.UI.ResourceBar.Refresh()
        local primary = KCDM.UI.ResourceBar.GetFrameForBar("primary")
        local normalPoints = {}
        for i, sep in ipairs(primary.Separators) do
            if sep._hidden ~= true and sep._points then
                for _, p in ipairs(sep._points) do
                    if p.point == "LEFT" then
                        normalPoints[i] = p.offsetX
                    end
                end
            end
        end

        -- Flip to drain.
        db.primaryResourceBar.reverseFill = true
        KCDM.UI.ResourceBar.Refresh()
        local drainPoints = {}
        for i, sep in ipairs(primary.Separators) do
            if sep._hidden ~= true and sep._points then
                for _, p in ipairs(sep._points) do
                    if p.point == "LEFT" then
                        drainPoints[i] = p.offsetX
                    end
                end
            end
        end

        -- Drain-aware positioning: same-index separator mirrors across the bar.
        -- normal[i] = width * ratio_i;  drain[i] = width * (1 - ratio_i)
        -- → normal[i] + drain[i] == width.
        assert.is_true(#normalPoints == #drainPoints and #normalPoints > 0)
        local width = primary.StatusBar:GetWidth()
        for i = 1, #normalPoints do
            assert.are.equal(width, normalPoints[i] + drainPoints[i])
        end
    end)
end)
