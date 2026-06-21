---@diagnostic disable: need-check-nil
describe("UI module layout growth direction #unit", function()
    local mock, loader

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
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

    it("anchors first icon from bottom-center when growthDirection is UP", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
            { type = "item", id = 5512 },
        }
        db.groups[1].display = {
            columns = 8,
            iconSize = 36,
            padding = 4,
        }
        db.groups[1].layout = { growthDirection = "UP", alignment = "RIGHT" }

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)

        local point, _, relPoint, x, y = frame:GetPoint(1)
        assert.equals("BOTTOM", point)
        assert.equals("BOTTOM", relPoint)
        assert.equals(0, x)
        assert.equals(0, y)
    end)

    it("anchors first icon from right-center when growthDirection is LEFT", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
            { type = "item", id = 5512 },
        }
        db.groups[1].display = {
            columns = 8,
            iconSize = 36,
            padding = 4,
        }
        db.groups[1].layout = { growthDirection = "LEFT", alignment = "CENTER" }

        KCDM.ApiService.GetCooldown = function()
            return activeCooldown()
        end

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        local frame = findFirstIconFrame(container)
        assert.is_truthy(frame)

        local point, _, relPoint, x, y = frame:GetPoint(1)
        assert.equals("RIGHT", point)
        assert.equals("RIGHT", relPoint)
        assert.equals(0, x)
        assert.equals(0, y)
    end)
end)
