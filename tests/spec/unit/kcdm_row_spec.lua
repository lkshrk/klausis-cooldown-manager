describe("KCDMRow widget #unit", function()
    local mock

    setup(function()
        mock = require("tests.mocks.init")
    end)

    before_each(function()
        mock.reset()
        package.loaded["addon/Config/Widgets/Row"] = nil
    end)

    local function makeWidget(rowWidth)
        local frame = mock.makeFrame("Frame", nil, mock.makeFrame("Frame"))
        frame:SetWidth(rowWidth or 300)
        frame:SetHeight(26)

        local children = {}
        local specs = {}
        local widget = {
            frame = frame,
            children = children,
            specs = specs,
            type = "KCDMRow",
        }

        package.loaded["addon/Config/Widgets/Row"] = nil

        if not _G.wipe then
            _G.wipe = function(t)
                for k in pairs(t) do t[k] = nil end
            end
        end

        local origCreateFrame = _G.CreateFrame
        local mockAce = {
            GetWidgetVersion = function() return 0 end,
            RegisterWidgetType = function() return true end,
            RegisterAsWidget = function(w) return w end,
            Create = function(_, widgetType)
                local child = {
                    type = widgetType,
                    frame = mock.makeFrame("Frame"),
                    callbacks = {},
                }
                function child.SetLabel() end
                function child.SetText() end
                function child.SetList() end
                function child.SetValue(_, value) child.value = value end
                function child.SetTriState() end
                function child.SetSliderValues() end
                function child.SetIsPercent() end
                function child.SetFontObject() end
                function child.SetColor(_, r, g, b, a)
                    child.color = { r, g, b, a }
                end
                function child.SetCallback(_, event, func)
                    child.callbacks[event] = func
                    child[event] = func
                end
                function child.SetDisabled(_, disabled)
                    child.disabled = disabled
                end
                function child.SetWidth(_, w) child.frame:SetWidth(w) end
                function child.SetHeight(_, h) child.frame:SetHeight(h) end
                return child
            end,
            Release = function() end,
        }
        _G.LibStub = function(name) return name == "AceGUI-3.0" and mockAce or nil end

        _G.KCDM = _G.KCDM or {}
        function _G.KCDM.Module(name)
            local mod = KCDM[name]
            if not mod then mod = {} KCDM[name] = mod end
            return mod
        end

        dofile("addon/Config/Widgets/Row.lua")
        _G.CreateFrame = origCreateFrame

        local methods = KCDM.KCDMRowMethods
        if not methods then
            error("Failed to load KCDMRowMethods", 2)
        end
        for k, v in pairs(methods) do
            widget[k] = v
        end
        widget.SetWidth = function(_, width)
            widget.frame:SetWidth(width)
            widget.frame.width = width
            if widget.OnWidthSet then widget:OnWidthSet(width) end
        end
        widget.SetHeight = function(_, height)
            widget.frame:SetHeight(height)
            widget.frame.height = height
        end
        widget:SetWidth(rowWidth or 300)
        return widget, children
    end

    describe("layout", function()
        it("distributes two buttons with equal width", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            assert.equals(200, w.children[1].frame._width)
            assert.equals(200, w.children[2].frame._width)
        end)

        it("positions children at increasing x offsets", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            local _, _, _, x1 = w.children[1].frame:GetPoint(1)
            local _, _, _, x2 = w.children[2].frame:GetPoint(1)
            assert.equals(0, x1)
            assert.equals(200, x2)
        end)

        it("respects explicit width specs", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A", width = 100 },
                { type = "Button", text = "B" },
            })
            assert.equals(100, w.children[1].frame._width)
            assert.equals(300, w.children[2].frame._width)
        end)

        it("handles relative width (fraction < 1)", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A", width = 0.3 },
                { type = "Button", text = "B" },
            })
            assert.equals(120, w.children[1].frame._width)
            assert.equals(280, w.children[2].frame._width)
        end)

        it("handles three children with even split", function()
            local w, _ = makeWidget(360)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
                { type = "Button", text = "C" },
            })
            for _, child in ipairs(w.children) do
                assert.equals(120, child.frame._width)
            end
        end)

        it("enforces 60px minimum on auto-sized items", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A", width = 340 },
                { type = "Button", text = "B" },
            })
            assert.equals(340, w.children[1].frame._width)
            assert.equals(60, w.children[2].frame._width)
        end)

        it("re-layouts on OnWidthSet", function()
            local w, _ = makeWidget(600)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            assert.equals(300, w.children[1].frame._width)

            w:SetWidth(360)
            assert.equals(180, w.children[1].frame._width)
            assert.equals(180, w.children[2].frame._width)
        end)

        it("sets frame height based on tallest child + 4px padding", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            assert.equals(104, w.frame._height)
        end)
    end)

    describe("vertical centering", function()
        it("centers a shorter child vertically relative to the tallest", function()
            local w, _ = makeWidget(400)
            local child1 = { type = "Button", frame = mock.makeFrame("Frame") }
            child1.frame:SetHeight(40)
            child1.SetWidth = function(_, wd) child1.frame:SetWidth(wd) end
            local child2 = { type = "Button", frame = mock.makeFrame("Frame") }
            child2.frame:SetHeight(20)
            child2.SetWidth = function(_, wd) child2.frame:SetWidth(wd) end

            w.children = { child1, child2 }
            w.specs = { { type = "Button" }, { type = "Button" } }
            w:LayoutChildren()

            local _, _, _, _, y1 = child1.frame:GetPoint(1)
            local _, _, _, _, y2 = child2.frame:GetPoint(1)
            assert.equals(0, y1)
            assert.equals(-10, y2)
        end)

        it("does not offset children of equal height", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            local _, _, _, _, y1 = w.children[1].frame:GetPoint(1)
            local _, _, _, _, y2 = w.children[2].frame:GetPoint(1)
            assert.equals(y1, y2)
        end)
    end)

    describe("lifecycle", function()
        it("ignores unknown widget types", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                { type = "FakeWidget" },
                { type = "Button", text = "Real" },
            })
            assert.equals(1, #w.children)
        end)

        it("ignores nil data", function()
            local w, _ = makeWidget(300)
            w:SetCustomData(nil)
            assert.is_nil(w.children)
        end)

        it("clears previous children on new SetCustomData", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                { type = "Button", text = "A" },
                { type = "Button", text = "B" },
            })
            assert.equals(2, #w.children)

            w:SetCustomData({
                { type = "Button", text = "C" },
            })
            assert.equals(1, #w.children)
        end)
    end)

    describe("widget types", function()
        it("re-evaluates sibling disabled state after a child callback changes value", function()
            local useClassColor = false
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "CheckBox",
                    label = "Use Class Color",
                    get = function() return useClassColor end,
                    set = function(value) useClassColor = value end,
                },
                {
                    type = "ColorPicker",
                    label = "Bar Color",
                    hasAlpha = true,
                    disabled = function()
                        return useClassColor == true
                    end,
                    get = function() return 1, 1, 1, 1 end,
                    set = function() end,
                },
            })

            assert.is_false(w.children[2].disabled)

            w.children[1].OnValueChanged(nil, nil, true)

            assert.is_true(useClassColor)
            assert.is_true(w.children[2].disabled)
        end)

        it("rebuilds from stored custom data to reapply cross-row state", function()
            local matchAnchorWidth = false
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "CheckBox",
                    label = "Match Anchor Width",
                    get = function() return matchAnchorWidth end,
                    set = function(value) matchAnchorWidth = value end,
                },
                {
                    type = "Slider",
                    label = "Width",
                    disabled = function()
                        return matchAnchorWidth
                    end,
                    get = function()
                        return matchAnchorWidth and 275 or 200
                    end,
                    set = function() end,
                },
            })

            assert.is_false(w.children[2].disabled)
            assert.equals(200, w.children[2].value)

            matchAnchorWidth = true
            w:SetCustomData(w._customData)

            assert.is_true(w.children[2].disabled)
            assert.equals(275, w.children[2].value)
        end)

        it("creates Button widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({ { type = "Button", text = "Go" } })
            assert.equals("Button", w.children[1].type)
        end)

        it("creates Dropdown widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "Dropdown",
                    label = "Pick",
                    values = { a = "A" },
                    get = function() return "a" end,
                    set = function() end,
                },
            })
            assert.equals("Dropdown", w.children[1].type)
        end)

        it("creates CheckBox widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "CheckBox",
                    label = "Toggle",
                    get = function() return true end,
                    set = function() end,
                },
            })
            assert.equals("CheckBox", w.children[1].type)
        end)

        it("creates Slider widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "Slider",
                    label = "Value",
                    min = 0,
                    max = 100,
                    step = 1,
                    get = function() return 50 end,
                    set = function() end,
                },
            })
            assert.equals("Slider", w.children[1].type)
        end)

        it("creates EditBox widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({
                {
                    type = "EditBox",
                    label = "Input",
                    get = function() return "hello" end,
                    set = function() end,
                },
            })
            assert.equals("EditBox", w.children[1].type)
        end)

        it("creates Label widgets", function()
            local w, _ = makeWidget(300)
            w:SetCustomData({ { type = "Label", text = "Info", fontSize = "medium" } })
            assert.equals("Label", w.children[1].type)
        end)

        it("handles mixed widget types in one row", function()
            local w, _ = makeWidget(400)
            w:SetCustomData({
                {
                    type = "CheckBox",
                    label = "On",
                    get = function() return true end,
                    set = function() end,
                },
                { type = "Button", text = "Go" },
                {
                    type = "Dropdown",
                    label = "Pick",
                    values = { a = "A" },
                    get = function() return "a" end,
                    set = function() end,
                },
            })
            assert.equals(3, #w.children)
            assert.equals("CheckBox", w.children[1].type)
            assert.equals("Button", w.children[2].type)
            assert.equals("Dropdown", w.children[3].type)
        end)
    end)
end)
