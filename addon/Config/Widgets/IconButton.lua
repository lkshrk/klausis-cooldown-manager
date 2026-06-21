local LibStub = _G.LibStub
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)

local Type, Version = "KCDMIconButton", 2
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local CreateFrame, UIParent = _G.CreateFrame, _G.UIParent

local function Button_OnClick(frame, ...)
    AceGUI:ClearFocus()
    frame.obj:Fire("OnClick", ...)
end

local function Control_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function Control_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local methods = {
    OnAcquire = function(self)
        self:SetDisabled(false)
        self:SetWidth(22)
        self:SetHeight(22)
        self.icon:SetAlpha(1)
        self.icon:SetDesaturated(false)
        self.icon:SetTexture(nil)
    end,

    SetDisabled = function(self, disabled)
        self.disabled = disabled == true
        if self.disabled then
            self.frame:Disable()
            self.icon:SetAlpha(0.35)
            self.icon:SetDesaturated(true)
        else
            self.frame:Enable()
            self.icon:SetAlpha(1)
            self.icon:SetDesaturated(false)
        end
    end,

    SetIcon = function(self, iconPath, iconSize)
        local size = iconSize or 18
        self.icon:SetTexture(iconPath)
        self.icon:SetSize(size, size)
        self.frame:SetSize(size + 4, size + 4)
    end,

    SetText = function() end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    frame:SetSize(22, 22)
    frame:EnableMouse(true)
    frame:SetScript("OnClick", Button_OnClick)
    frame:SetScript("OnEnter", Control_OnEnter)
    frame:SetScript("OnLeave", Control_OnLeave)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(18, 18)

    local widget = {
        frame = frame,
        icon = icon,
        type = Type,
    }
    frame.obj = widget

    for method, func in pairs(methods) do
        rawset(widget, method, func)
    end

    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
