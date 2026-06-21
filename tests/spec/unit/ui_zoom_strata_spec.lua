---@diagnostic disable: need-check-nil
describe("UI module per-group zoom and frame strata #unit", function()
    local mock, loader

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function markSpellKnown(KCDM, spellID)
        mock.spellKnown[spellID] = true
        if type(KCDM.SpellIndex) == "table" and type(KCDM.SpellIndex.GetInstance) == "function" then
            KCDM.SpellIndex.GetInstance():ClearKnownCache()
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

    local function findFirstIconFrame(container)
        for _, frame in ipairs(mock.createdFrames) do
            if frame._parent == container and frame._acdmentry then
                return frame
            end
        end
        return nil
    end

    local function activeCooldown()
        return {
            startTime = 0,
            duration = 10,
            startTimeRaw = 0,
            durationRaw = 10,
            modRateRaw = 1,
        }
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("uses group display zoomedIcons for icon tex coords", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }
        db.groups[1].display = {}
        db.groups[1].display.zoomedIcons = true
        markSpellKnown(KCDM, 12345)

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)

        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)
        assert.is_truthy(frame._acdmIconTexture)

        local left, right, top, bottom = frame._acdmIconTexture:GetTexCoord()
        assert.equals(0.08, left)
        assert.equals(0.92, right)
        assert.equals(0.08, top)
        assert.equals(0.92, bottom)
    end)

    it("falls back to global config zoomedIcons when group setting is nil", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }
        db.groups[1].display = {}
        db.groups[1].display.zoomedIcons = nil
        db.config.zoomedIcons = true
        markSpellKnown(KCDM, 12345)

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)

        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)
        assert.is_truthy(frame._acdmIconTexture)

        local left, right, top, bottom = frame._acdmIconTexture:GetTexCoord()
        assert.equals(0.08, left)
        assert.equals(0.92, right)
        assert.equals(0.08, top)
        assert.equals(0.92, bottom)
    end)

    it("applies non-zoomed tex coords when zoomedIcons is false", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }
        db.groups[1].display = {}
        db.groups[1].display.zoomedIcons = false
        markSpellKnown(KCDM, 12345)

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)

        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)
        assert.is_truthy(frame._acdmIconTexture)

        local left, right, top, bottom = frame._acdmIconTexture:GetTexCoord()
        assert.equals(0, left)
        assert.equals(1, right)
        assert.equals(0, top)
        assert.equals(1, bottom)
    end)

    it("defaults to non-zoomed when both group and global zoomedIcons are nil", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }
        db.groups[1].display = {}
        db.groups[1].display.zoomedIcons = nil
        db.config.zoomedIcons = nil
        markSpellKnown(KCDM, 12345)

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)

        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)
        assert.is_truthy(frame._acdmIconTexture)

        local left, right, top, bottom = frame._acdmIconTexture:GetTexCoord()
        assert.equals(0, left)
        assert.equals(1, right)
        assert.equals(0, top)
        assert.equals(1, bottom)
    end)

    it("applies group anchor frame strata to container", function()
        local KCDM = setupAddon()
        mock.spellNames[12345] = "Test Spell"
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }
        db.groups[1].anchor.frameStrata = "TOOLTIP"
        markSpellKnown(KCDM, 12345)

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.equals("TOOLTIP", container:GetFrameStrata())
    end)
end)
