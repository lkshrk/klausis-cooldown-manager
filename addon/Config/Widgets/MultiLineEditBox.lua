local LibStub = _G.LibStub
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)

local Type, Version = "KCDMMultiLineEditBox", 2
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local function Constructor()
    local widget = AceGUI:Create("MultiLineEditBox")
    local baseOnAcquire = widget.OnAcquire
    widget.OnAcquire = function(self, ...)
        if baseOnAcquire then
            baseOnAcquire(self, ...)
        end
        self:DisableButton(true)
        -- Fire value change on every keystroke so AceConfig set() stays in sync
        if self.editBox and self.editBox:GetScript("OnTextChanged") then
            local baseHandler = self.editBox:GetScript("OnTextChanged")
            self.editBox:SetScript("OnTextChanged", function(editBox, userInput)
                if baseHandler then baseHandler(editBox, userInput) end
                if userInput then
                    local text = editBox:GetText()
                    text = text and text:match("^%s*(.-)%s*$") or ""
                    self:Fire("OnEnterPressed", text)
                end
            end)
        end
    end
    widget.type = Type
    widget:DisableButton(true)
    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
