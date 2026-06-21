describe("UI container drag behavior #unit", function()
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

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    it("starts dragging when unlocked and stops cleanly while persisting anchor", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.locked = false
        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_false(container._mouseEnabled)

        assert.is_true(require("tests.mocks.c_timer").runNext())
        assert.is_true(container._mouseEnabled)

        KCDM.UI._internal.OnDragStart(container)
        assert.is_true(container._acdmDragging)
        assert.is_true(container._startedMoving)
        assert.is_true(container._mouseEnabled)

        container:ClearAllPoints()
        container:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 111, -222)
        KCDM.UI._internal.OnDragStop(container)

        assert.is_nil(container._acdmDragging)
        assert.is_true(container._stoppedMoving)
        assert.are.equal("TOPLEFT", db.groups[1].anchor.point)
        assert.are.equal("TOPLEFT", db.groups[1].anchor.relativePoint)
        assert.are.equal(111, db.groups[1].anchor.offsetX)
        assert.are.equal(-222, db.groups[1].anchor.offsetY)
        assert.are.equal("SCREEN_CENTER", db.groups[1].anchor.parentKey)
    end)

    it("does not start dragging while locked", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()

        db.locked = true
        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_false(container._mouseEnabled)

        KCDM.UI._internal.OnDragStart(container)
        assert.is_nil(container._acdmDragging)
        assert.is_false(container._startedMoving)
    end)

    it("defers mouse re-enable until after unlock click completes", function()
        local KCDM = setupAddon()
        local db = KCDM.DB.Get()
        local cTimer = require("tests.mocks.c_timer")

        db.locked = true
        db.groups[1].enabled = true
        db.groups[1].visibilityMode = "always"
        db.groups[1].entries = {
            { type = "spell", id = 12345 },
        }

        KCDM.UI.Refresh()

        local container = findContainer()
        assert.is_truthy(container)
        assert.is_false(container._mouseEnabled)

        db.locked = false
        KCDM.UI._internal.SyncGroupContainerMouseState()

        assert.is_false(container._mouseEnabled)

        assert.is_true(cTimer.runNext())
        assert.is_true(container._mouseEnabled)
    end)
end)
