describe("Swipe color configuration #unit #config #display", function()
    local mock, loader

    local function loadConfig()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        return KCDM
    end

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function markSpellKnown(_, spellID)
        mock.spellKnown[spellID] = true
    end

    local function findContainer()
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameName == "KCDMContainer" then
                return frame
            end
        end
        return nil
    end

    local function findCooldownFrame(container)
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameType == "Cooldown" and frame._parent then
                if frame._parent._parent == container then
                    return frame
                end
            end
        end
        return nil
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        rawset(_G, "GetTime", function() return 0 end)
    end)

    it("stores swipe color in group config", function()
        local KCDM = loadConfig()
        local group = KCDM.DB.Groups.Get(1)

        group.display = group.display or {}
        group.display.swipeColor = { r = 0.1, g = 0.2, b = 0.3, a = 0.4 }

        assert.are.equal(0.1, group.display.swipeColor.r)
        assert.are.equal(0.2, group.display.swipeColor.g)
        assert.are.equal(0.3, group.display.swipeColor.b)
        assert.are.equal(0.4, group.display.swipeColor.a)
    end)

    it("stores swipe color in global config", function()
        local KCDM = loadConfig()
        local config = KCDM.DB.Get().config

        config.swipeColor = { r = 0.5, g = 0.5, b = 0.5, a = 0.5 }

        assert.are.equal(0.5, config.swipeColor.r)
    end)

    it("applies group swipe color to cooldown frame on refresh", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].display = db.groups[1].display or {}
        db.groups[1].display.swipeColor = { r = 0.2, g = 0.4, b = 0.6, a = 0.9 }
        db.groups[1].entries = { { type = "spell", id = 12345 } }
        markSpellKnown(KCDM, 12345)

        mock.spellCooldowns[12345] = {
            startTime = 1, duration = 10, isActive = true,
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        local cooldown = findCooldownFrame(container)
        assert.is_truthy(cooldown)
        assert.is_truthy(cooldown._swipeColor)
        assert.are.equal(0.2, cooldown._swipeColor.r)
        assert.are.equal(0.4, cooldown._swipeColor.g)
        assert.are.equal(0.6, cooldown._swipeColor.b)
        assert.are.equal(0.9, cooldown._swipeColor.a)
    end)

    it("falls back to global swipe color when group has none", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = { { type = "spell", id = 12345 } }
        db.config.swipeColor = { r = 0.7, g = 0.8, b = 0.9, a = 0.5 }
        markSpellKnown(KCDM, 12345)

        mock.spellCooldowns[12345] = {
            startTime = 1, duration = 10, isActive = true,
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        local cooldown = findCooldownFrame(container)
        assert.is_truthy(cooldown)
        assert.is_truthy(cooldown._swipeColor)
        assert.are.equal(0.7, cooldown._swipeColor.r)
        assert.are.equal(0.8, cooldown._swipeColor.g)
        assert.are.equal(0.9, cooldown._swipeColor.b)
        assert.are.equal(0.5, cooldown._swipeColor.a)
    end)

    it("uses default swipe color when no config set", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = { { type = "spell", id = 12345 } }
        markSpellKnown(KCDM, 12345)

        mock.spellCooldowns[12345] = {
            startTime = 1, duration = 10, isActive = true,
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        local cooldown = findCooldownFrame(container)
        assert.is_truthy(cooldown)
        assert.is_truthy(cooldown._swipeColor)
        assert.are.equal(0, cooldown._swipeColor.r)
        assert.are.equal(0, cooldown._swipeColor.g)
        assert.are.equal(0, cooldown._swipeColor.b)
        assert.are.equal(0.8, cooldown._swipeColor.a)
    end)
end)
