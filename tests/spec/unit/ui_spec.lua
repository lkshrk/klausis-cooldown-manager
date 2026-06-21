---@diagnostic disable: need-check-nil
describe("UI module visibilityMode #unit #visibility", function()
    local mock, loader
    local originalUnitExists
    local originalUnitAffectingCombat
    local originalInCombatLockdown

    local function setGlobal(name, value)
        rawset(_G, name, value)
    end

    local function setSpellBookField(field, value)
        if type(_G.C_SpellBook) == "table" then
            rawset(_G.C_SpellBook, field, value)
        end
    end

    local function findContainer()
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameName == "KCDMContainer" then
                return frame
            end
        end
        return nil
    end

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function findFirstIconFrame(container)
        for _, frame in ipairs(mock.createdFrames) do
            if frame._parent == container and frame._acdmentry then
                return frame
            end
        end
        return nil
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        originalUnitExists = _G.UnitExists
        originalUnitAffectingCombat = _G.UnitAffectingCombat
        originalInCombatLockdown = _G.InCombatLockdown
    end)

    after_each(function()
        _G.UnitExists = originalUnitExists
        _G.UnitAffectingCombat = originalUnitAffectingCombat
        _G.InCombatLockdown = originalInCombatLockdown
    end)

    it("shows container when visibilityMode is always", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {}

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container and container:IsShown() == true)
    end)

    it("hides container when visibilityMode is never", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].entries = {
            { type = "spell", id = 12345, unit = "player" }
        }

        db.groups[1].visibilityMode = "always"
        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container and container:IsShown() == true)

        db.groups[1].visibilityMode = "never"
        KCDM.UI.Refresh()

        assert.is_true(container and container:IsShown() == false)
    end)

    it("shows withTarget when target exists", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "withTarget"
        db.groups[1].entries = {}

        setGlobal("UnitExists", function(unit)
            if unit == "target" then return true end
            return false
        end)
        setGlobal("UnitAffectingCombat", function() return false end)
        setGlobal("InCombatLockdown", function() return false end)

        KCDM.UI.Refresh()
        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
    end)

    it("shows withTarget when in combat (no target)", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "withTarget"
        db.groups[1].entries = {}

        setGlobal("UnitExists", function(unit)
            if unit == "target" then return false end
            return false
        end)
        setGlobal("UnitAffectingCombat", function(unit)
            if unit == "player" then return true end
            return false
        end)
        setGlobal("InCombatLockdown", function() return true end)

        KCDM.UI.Refresh()
        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
    end)

    it("shows withTarget when both target exists and in combat", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "withTarget"
        db.groups[1].entries = {}

        setGlobal("UnitExists", function(unit)
            if unit == "target" then return true end
            return false
        end)
        setGlobal("UnitAffectingCombat", function(unit)
            if unit == "player" then return true end
            return false
        end)
        setGlobal("InCombatLockdown", function() return true end)

        KCDM.UI.Refresh()
        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
    end)

    it("hides withTarget when no target and not in combat", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "withTarget"
        db.groups[1].entries = {}

        setGlobal("UnitExists", function(unit)
            if unit == "target" then return false end
            return false
        end)
        setGlobal("UnitAffectingCombat", function() return false end)
        setGlobal("InCombatLockdown", function() return false end)

        KCDM.UI.Refresh()
        local container = findContainer()
        -- Container may be nil (not created) or hidden
        if container then
            assert.is_false(container:IsShown())
        end
        -- Pass: container not visible
    end)

    it("applies visibilityMode inCombat based on UnitAffectingCombat", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "inCombat"
        db.groups[1].entries = {}

        local inCombat = false
        setGlobal("UnitAffectingCombat", function(unit)
            if unit == "player" then
                return inCombat
            end
            return nil
        end)

        KCDM.UI.Refresh()
        local container = findContainer()
        -- Container should exist but be hidden when not in combat
        assert.is_truthy(container)
        assert.is_false(container:IsShown())

        inCombat = true

        KCDM.UI.Refresh()
        container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
    end)

    it("hides unlearned spells from icon rendering", function()
        local KCDM = setupAddon()
        -- Mock empty spellbook - spell not found = hidden
        setSpellBookField("GetNumSpellBookSkillLines", function() return 0 end)
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345, unit = "player" },
        }

        mock.playerSpells[12345] = false
        mock.spellKnown[12345] = false

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
        assert.is_nil(findFirstIconFrame(container))
    end)

    it("still renders known spells even when spell name data is missing", function()
        local KCDM = setupAddon()
        -- Mock empty spellbook - spell not found = hidden
        setSpellBookField("GetNumSpellBookSkillLines", function() return 0 end)
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 67890, unit = "player" },
        }

        mock.playerSpells[67890] = true
        mock.spellKnown[67890] = true
        mock.spellNames[67890] = nil

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_true(container:IsShown())
        assert.is_truthy(findFirstIconFrame(container))
    end)

    it("keeps pet autocast glow running across refreshes", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()
        local glow = _G.LibStub:NewLibrary("LibCustomGlow-1.0", 1)
        local starts = 0
        local stops = 0

        glow.PixelGlow_Start = function() end
        glow.PixelGlow_Stop = function() end
        glow.AutoCastGlow_Start = function(frame)
            starts = starts + 1
            frame._testAutocastRunning = true
        end
        glow.AutoCastGlow_Stop = function(frame)
            stops = stops + 1
            frame._testAutocastRunning = nil
        end

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 89751, unit = "pet" },
        }

        mock.spellKnown[89751] = true
        mock.spellNames[89751] = "Test Pet Spell"

        -- Mock the spellbook APIs to simulate pet having spell 89751
        setSpellBookField("HasPetSpells", function()
            return 1, "PetName"
        end)
        setSpellBookField("GetSpellBookItemInfo", function(index, _)
            if index == 1 then
                return {
                    spellID = 89751,
                    name = "Test Pet Spell",
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    isPassive = false
                }
            end
            return nil
        end)

        setGlobal("UnitExists", function(unit)
            return unit == "pet"
        end)
        KCDM.ApiService.GetSpellAutoCast = function(spellID)
            assert.equals(89751, spellID)
            return true, true
        end

        KCDM.SpellIndex.GetInstance():ClearKnownCache()
        KCDM.SpellIndex.GetInstance():ScanPetSpellbook()
        KCDM.UI.Refresh()

        local container = findContainer()
        local iconFrame = findFirstIconFrame(container)
        assert.is_truthy(iconFrame)
        assert.equals(1, starts)
        assert.equals(0, stops)
        assert.is_true(iconFrame._acdAutocastState)
        assert.is_true(iconFrame._testAutocastRunning)

        KCDM.UI.Refresh()

        container = findContainer()
        iconFrame = findFirstIconFrame(container)
        assert.is_truthy(iconFrame)
        assert.equals(1, starts)
        assert.equals(0, stops)
        assert.is_true(iconFrame._acdAutocastState)
        assert.is_true(iconFrame._testAutocastRunning)
    end)

    it("does not auto-inject untracked pet spells into the active group", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {}

        mock.spellKnown[89751] = true
        mock.spellNames[89751] = "Test Pet Spell"

        setSpellBookField("HasPetSpells", function()
            return 1, "PetName"
        end)
        setSpellBookField("GetSpellBookItemInfo", function(index)
            if index == 1 then
                return {
                    spellID = 89751,
                    name = "Test Pet Spell",
                    itemType = _G.Enum.SpellBookItemType.Spell,
                    isPassive = false,
                }
            end
            return nil
        end)

        setGlobal("UnitExists", function(unit)
            return unit == "pet"
        end)

        KCDM.SpellIndex.GetInstance():ScanPetSpellbook()
        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_nil(findFirstIconFrame(container))
    end)
end)
