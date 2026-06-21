rawset(_G, "KCDM", rawget(_G, "KCDM") or {})

local KCDM = rawget(_G, "KCDM") or {}
local LibStub = _G.LibStub
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)

local Type, Version = "KCDMRow", 4
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local wipe = wipe
local CreateFrame, UIParent = CreateFrame, UIParent

local WIDGET_TYPES = {
    Button = true,
    IconButton = true,
    Dropdown = true,
    EditBox = true,
    CheckBox = true,
    Slider = true,
    Label = true,
    ColorPicker = true,
    Widget = true,
}

local function localize(key)
    local globalKCDM = rawget(_G, "KCDM")
    local locale = globalKCDM and globalKCDM.L
    if type(locale) == "table" and locale[key] ~= nil then
        return locale[key]
    end
    return key
end

local function applyDisabledState(widget, spec, row)
    if not widget or not widget.SetDisabled then return end

    local disabled = row and row._disabled == true
    if not disabled then
        local specDisabled = spec and spec.disabled
        if type(specDisabled) == "function" then
            specDisabled = specDisabled()
        end
        disabled = specDisabled == true
    end

    widget:SetDisabled(disabled)
end

local function syncDisabledStates(row)
    if not row or not row.children then return end
    for i, child in ipairs(row.children) do
        applyDisabledState(child, row.specs and row.specs[i], row)
    end
end

local function configureWidget(widget, spec, row)
    local t = spec.type
    local function syncRow()
        syncDisabledStates(row)
    end

    local function runClickAction(action)
        if type(action) ~= "function" then
            return
        end
        local function runAndSync()
            action()
            syncRow()
        end
        if spec.confirm ~= true then
            runAndSync()
            return
        end

        local popupDialogs = _G.StaticPopupDialogs
        local popupShow = _G.StaticPopup_Show
        if type(popupDialogs) ~= "table" or type(popupShow) ~= "function" then
            runAndSync()
            return
        end

        local popupKey = "KCDM_ROW_CONFIRM"
        popupDialogs[popupKey] = popupDialogs[popupKey] or {
            button1 = _G.YES,
            button2 = _G.NO,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
            OnAccept = function(_, data)
                if type(data) == "table" and type(data.onAccept) == "function" then
                    data.onAccept()
                end
            end,
        }

        popupDialogs[popupKey].text = spec.confirmText or localize("CONFIG_CONFIRM_GENERIC")
        local popupFrame = popupShow(popupKey, nil, nil, {
            onAccept = function()
                runAndSync()
            end,
        })
        if type(popupFrame) == "table" and type(popupFrame.SetFrameStrata) == "function" then
            popupFrame:SetFrameStrata("TOOLTIP")
        end
    end

    if t == "Button" or t == "IconButton" then
        if t == "IconButton" and spec.icon then
            if widget.SetIcon then
                widget:SetIcon(spec.icon, spec.iconSize)
            else
                widget:SetText(spec.text or "")
            end
        else
            widget:SetText(spec.text or "")
        end
        if spec.onClick then
            widget:SetCallback("OnClick", function() runClickAction(spec.onClick) end)
        end

    elseif t == "Dropdown" then
        if spec.label then widget:SetLabel(spec.label) end
        local list = spec.values
        if type(list) == "function" then list = list() end
        local order = spec.sorting
        if type(order) == "function" then order = order() end
        if type(list) == "table" then widget:SetList(list, order) end
        local val = spec.get and spec.get()
        if val and type(list) == "table" and list[val] then
            widget:SetValue(val)
        end
        if spec.set then
            widget:SetCallback("OnValueChanged", function(_, _, v)
                spec.set(v)
                syncRow()
            end)
        end

    elseif t == "EditBox" then
        if spec.label then widget:SetLabel(spec.label) end
        local val = spec.get and spec.get() or ""
        widget:SetText(tostring(val))
        if spec.set then
            widget:SetCallback("OnEnterPressed", function(_, _, v)
                spec.set(v)
                syncRow()
            end)
        end

    elseif t == "CheckBox" then
        if spec.label then widget:SetLabel(spec.label) end
        local val = spec.get and spec.get() or false
        widget:SetValue(val)
        if spec.set then
            widget:SetCallback("OnValueChanged", function(_, _, v)
                spec.set(v)
                syncRow()
            end)
        end
        if spec.tristate then
            widget:SetTriState(true)
        end

    elseif t == "Slider" then
        if spec.label then widget:SetLabel(spec.label) end
        widget:SetSliderValues(spec.min or 0, spec.max or 100, spec.step or 1)
        if spec.isPercent then widget:SetIsPercent(true) end
        local val = spec.get and spec.get() or spec.min or 0
        widget:SetValue(val)
        if spec.set then
            widget:SetCallback("OnValueChanged", function(_, _, v)
                spec.set(v)
                syncRow()
            end)
            widget:SetCallback("OnMouseUp", function(_, _, v)
                spec.set(v)
                syncRow()
            end)
        end

    elseif t == "Label" then
        widget:SetText(spec.text or "")
        if spec.noWrap and widget.label then
            widget.label:SetNonSpaceWrap(false)
        end
        if widget.label and widget.label.SetWordWrap then
            widget.label:SetWordWrap(false)
        end
        if widget.label and widget.label.SetMaxLines then
            widget.label:SetMaxLines(1)
        end
        if spec.fontSize == "medium" then
            widget:SetFontObject(_G.GameFontHighlight)
        elseif spec.fontSize == "large" then
            widget:SetFontObject(_G.GameFontHighlightLarge)
        end
        local widgetFrame = rawget(widget, "frame")
        if type(widgetFrame) == "table" then
            if spec.onEnter or spec.onLeave then
                widgetFrame:EnableMouse(true)
            end
            if spec.onEnter then
                widgetFrame:SetScript("OnEnter", spec.onEnter)
            end
            if spec.onLeave then
                widgetFrame:SetScript("OnLeave", spec.onLeave)
            end
        end

    elseif t == "ColorPicker" then
        if spec.label then widget:SetLabel(spec.label) end
        if spec.hasAlpha and widget.SetHasAlpha then widget:SetHasAlpha(true) end
        if spec.get then
            local r, g, b, a = spec.get()
            widget:SetColor(r or 1, g or 1, b or 1, a or 1)
        end
        if spec.set then
            widget:SetCallback("OnValueChanged", function(_, _, r, g, b, a)
                spec.set(r, g, b, a)
                syncRow()
            end)
            widget:SetCallback("OnValueConfirmed", function(_, _, r, g, b, a)
                spec.set(r, g, b, a)
                syncRow()
            end)
        end

    elseif t == "Widget" then
        if spec.setup and type(spec.setup) == "function" then
            spec.setup(widget)
        end
    end

    applyDisabledState(widget, spec, row)
end

-- Compute column widths from specs.
-- width < 1 = fraction of totalWidth; width >= 1 = absolute pixels.
-- Specs without width share remaining space equally (min 60px).
local function computeCellWidths(specs, totalWidth)
    local n = #specs
    if n == 0 then return {} end

    local widths = {}
    local totalSpecified = 0
    local numAuto = 0

    for i, spec in ipairs(specs) do
        local w = spec.width
        if w then
            if w < 1 then
                widths[i] = totalWidth * w
            else
                widths[i] = w
            end
            totalSpecified = totalSpecified + widths[i]
        else
            numAuto = numAuto + 1
        end
    end

    local autoWidth = numAuto > 0 and math.max((totalWidth - totalSpecified) / numAuto, 60) or 0

    for i, _ in ipairs(specs) do
        if not widths[i] then
            widths[i] = autoWidth
        end
    end

    return widths
end

-- Compute childWidth from cellWidth, accounting for itemWidth scaling.
local function resolveChildWidth(cellWidth, spec)
    if spec and spec.itemWidth then
        local childWidth
        if spec.itemWidth < 1 then
            childWidth = cellWidth * spec.itemWidth
        else
            childWidth = spec.itemWidth
        end
        return math.min(childWidth, cellWidth)
    end
    return cellWidth
end

-- Compute x-offset within a cell based on alignX.
local function alignXOffset(cellWidth, childWidth, spec)
    local alignX = spec and spec.alignX or "left"
    if alignX == "center" then
        return (cellWidth - childWidth) / 2
    elseif alignX == "right" then
        return cellWidth - childWidth
    end
    return 0
end

-- Compute y-offset within the row based on alignY.
local function alignYOffset(maxHeight, childHeight, spec)
    local alignY = spec and spec.alignY or "center"
    local extraOffset = spec and spec.offsetY or 0
    if alignY == "bottom" then
        return -(maxHeight - childHeight) + extraOffset
    elseif alignY == "top" then
        return extraOffset
    end
    return -(maxHeight - childHeight) / 2 + extraOffset
end

local methods = {
    OnAcquire = function(self)
        self._disabled = false
        self:SetHeight(26)
        self:SetWidth(300)
    end,

    OnRelease = function(self)
        if self._registryKey and KCDM.Config and KCDM.Config._internal then
            KCDM.Config._internal._rowWidgetRegistry[self._registryKey] = nil
        end
        self._registryKey = nil
        self._customData = nil
        self:ReleaseChildren()
    end,

    ReleaseChildren = function(self)
        if not self.children then return end
        for _, child in ipairs(self.children) do
            AceGUI:Release(child)
        end
        wipe(self.children)
        self.children = nil
        self.specs = nil
    end,

    SetCustomData = function(self, data)
        self:BuildRow(data)
    end,

    BuildRow = function(self, data)
        self:ReleaseChildren()
        if type(data) ~= "table" then return end

        self._customData = data
        self._registryKey = data._registryKey or nil
        if self._registryKey and KCDM.Config and KCDM.Config._internal then
            KCDM.Config._internal._rowWidgetRegistry[self._registryKey] = self
        end

        self.children = {}
        self.specs = {}

        for _, spec in ipairs(data) do
            if type(spec) == "table" and spec.type and WIDGET_TYPES[spec.type] then
                local widgetType
                if spec.type == "Widget" then
                    widgetType = spec.widgetType
                elseif spec.type == "IconButton" then
                    widgetType = "KCDMIconButton"
                else
                    widgetType = spec.type
                end
                local createWidget = type(AceGUI) == "table" and rawget(AceGUI, "Create") or nil
                local widget = type(widgetType) == "string" and type(createWidget) == "function"
                        and createWidget(AceGUI, widgetType)
                    or nil
                if widget then
                    configureWidget(widget, spec, self)
                    local widgetFrame = rawget(widget, "frame")
                    if type(widgetFrame) == "table" then
                        widgetFrame:SetParent(self.frame)
                        widgetFrame:Show()
                    end

                    self.children[#self.children + 1] = widget
                    self.specs[#self.specs + 1] = spec
                end
            end
        end

        syncDisabledStates(self)
        self:LayoutChildren()
    end,

    LayoutChildren = function(self)
        local children = self.children
        if not children or #children == 0 then return end

        local specs = self.specs
        local totalWidth = self.frame:GetWidth() or 300
        if totalWidth <= 0 then
            local parent = self.frame:GetParent()
            totalWidth = parent and parent.GetWidth and parent:GetWidth() or 300
        end

        local cellWidths = computeCellWidths(specs, totalWidth)

        local maxHeight = 0
        local childWidths = {}
        for i, child in ipairs(children) do
            local spec = specs[i]
            local cellWidth = cellWidths[i]
            local childWidth = resolveChildWidth(cellWidth, spec)
            childWidths[i] = childWidth
            child:SetWidth(childWidth)
            local h = child.frame:GetHeight() or 26
            if h > maxHeight then maxHeight = h end
        end

        self:SetHeight(maxHeight + 4)

        local xCursor = 0
        for i, child in ipairs(children) do
            local spec = specs[i]
            local cellWidth = cellWidths[i]
            local childWidth = childWidths[i]
            local childHeight = child.frame:GetHeight() or 26

            local xOff = alignXOffset(cellWidth, childWidth, spec)
            local yOff = alignYOffset(maxHeight, childHeight, spec)

            child.frame:ClearAllPoints()
            child.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", xCursor + xOff, yOff)
            xCursor = xCursor + cellWidth
        end
    end,

    OnWidthSet = function(self)
        self:LayoutChildren()
    end,

    SetText = function() end,
    SetLabel = function() end,
    SetFontObject = function() end,

    SetDisabled = function(self, disabled)
        self._disabled = disabled == true
        if not self.children then return end
        syncDisabledStates(self)
    end,
}

local function Constructor()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetHeight(26)
    frame:SetWidth(300)

    local widget = {
        frame = frame,
        type = Type,
    }
        for method, func in pairs(methods) do
            rawset(widget, method, func)
        end

    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)

local kcdm = KCDM or rawget(_G, "KCDM")
if type(kcdm) == "table" then
    kcdm.KCDMRowMethods = methods
end
