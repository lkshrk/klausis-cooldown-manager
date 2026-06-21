describe("Group panel BuildEntryRowData #unit", function()
    local loader, mock, KCDM

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
        KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.Config.Init()
    end)

    local function getGroupInternal()
        return KCDM.Config._internal
    end

    describe("BuildEntryRowData layout", function()
        it("returns a table with 5 array specs and a _registryKey", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            assert.is_not_nil(result)
            assert.equals("trackedEntry1", result._registryKey)
            assert.equals(4, #result)
        end)

        it("spec[1] is Label with width 0.85 and onEnter/onLeave tooltip callbacks", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            assert.equals("Label", result[1].type)
            assert.equals(0.85, result[1].width)
            assert.is_function(result[1].onEnter)
            assert.is_function(result[1].onLeave)
        end)

        -- Gear icon removed: hasAura auto-detected via CDMBridge.

        it("spec[2] is the move-up IconButton", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            assert.equals("IconButton", result[2].type)
            assert.is_truthy(result[2].icon:find("Arrow%-Up"))
        end)

        it("spec[3] is the move-down IconButton", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            assert.equals("IconButton", result[3].type)
            assert.is_truthy(result[3].icon:find("Arrow%-Down"))
        end)

        it("spec[4] is the remove IconButton", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            assert.equals("IconButton", result[4].type)
            assert.is_truthy(result[4].icon:find("UI%-GroupLoot%-Pass"))
        end)

        it("spec widths sum to 1.0", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result = internal.BuildEntryRowData(entry, 1)

            local total = 0
            for i = 1, 4 do
                total = total + result[i].width
            end
            assert.is_true(math.abs(total - 1.0) < 1e-9)
        end)

        it("registryKey encodes the entry index", function()
            local internal = getGroupInternal()
            local entry = { name = "Fireball" }
            local result2 = internal.BuildEntryRowData(entry, 2)
            assert.equals("trackedEntry2", result2._registryKey)
        end)
    end)
end)
