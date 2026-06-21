-- luacheck: globals CreateUnitHealPredictionCalculator
local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}
UI.ResourceBar.Absorb = UI.ResourceBar.Absorb or {}

local Secret = KCDM.Secret

local function setAbsorb(frame, _current, max, absorbAmount, config)
    if not frame or not frame.AbsorbBar or not frame.StatusBar then
        return
    end

    local absorb = type(config) == "table" and config or {}
    local mode = absorb.mode or "disabled"

    if mode == "disabled" then
        frame.AbsorbBar:Hide()
        return
    end

    if absorbAmount == nil then
        frame.AbsorbBar:Hide()
        return
    end

    if not Secret.Is(absorbAmount) and absorbAmount <= 0 then
        frame.AbsorbBar:Hide()
        return
    end

    pcall(function()
        frame.AbsorbBar:SetMinMaxValues(0, max)
        frame.AbsorbBar:SetValue(absorbAmount)
    end)

    frame.AbsorbBar:ClearAllPoints()
    frame.AbsorbBar:SetPoint("TOP", frame.StatusBar, "TOP", 0, 0)
    frame.AbsorbBar:SetPoint("BOTTOM", frame.StatusBar, "BOTTOM", 0, 0)

    if mode == "right" then
        frame.AbsorbBar:SetReverseFill(true)
        frame.AbsorbBar:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    else
        frame.AbsorbBar:SetReverseFill(false)
        frame.AbsorbBar:SetPoint("LEFT", frame, "LEFT", 0, 0)
    end

    local color = type(absorb.color) == "table" and absorb.color or { r = 1, g = 1, b = 1, a = 0.7 }
    frame.AbsorbBar:SetStatusBarColor(color.r or 1, color.g or 1, color.b or 1, color.a or 0.8)
    frame.AbsorbBar:SetAlpha(color.a or 0.8)
    frame.AbsorbBar:Show()
end

local function clearAbsorb(frame)
    if frame and frame.AbsorbBar then
        frame.AbsorbBar:Hide()
    end
end

function UI.ResourceBar.Absorb.Set(frame, current, max, absorbAmount, config)
    setAbsorb(frame, current, max, absorbAmount, config)
end

function UI.ResourceBar.Absorb.Clear(frame)
    clearAbsorb(frame)
end
-- === BARTYPE-LEVEL DISPLAY (called from ResourceBar/init.lua) ===
-- setAbsorbForBarType uses UI.ResourceBar._getFrame for frame access.

local function setAbsorbForBarType(barType, _current, max, absorbAmount)
    local f = UI.ResourceBar._getFrame and UI.ResourceBar._getFrame(barType)
    if not f or not f.AbsorbBar or not f.StatusBar then return end

    local config = UI.ResourceBar.GetConfig and UI.ResourceBar.GetConfig(barType) or {}
    local absorb = type(config.absorb) == "table" and config.absorb or {}
    local mode = absorb.mode or "disabled"

    if mode == "disabled" then
        f.AbsorbBar:Hide()
        return
    end

    if absorbAmount == nil then
        f.AbsorbBar:Hide()
        return
    end

    if Secret and not Secret.Is(absorbAmount) and absorbAmount <= 0 then
        f.AbsorbBar:Hide()
        return
    end

    pcall(function()
        f.AbsorbBar:SetMinMaxValues(0, max)
        f.AbsorbBar:SetValue(absorbAmount)
    end)

    f.AbsorbBar:ClearAllPoints()
    f.AbsorbBar:SetPoint("TOP", f.StatusBar, "TOP", 0, 0)
    f.AbsorbBar:SetPoint("BOTTOM", f.StatusBar, "BOTTOM", 0, 0)

    if mode == "right" then
        f.AbsorbBar:SetReverseFill(true)
        f.AbsorbBar:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    else
        f.AbsorbBar:SetReverseFill(false)
        f.AbsorbBar:SetPoint("LEFT", f, "LEFT", 0, 0)
    end

    local color = type(absorb.color) == "table" and absorb.color or { r = 1, g = 1, b = 1, a = 0.7 }
    f.AbsorbBar:SetStatusBarColor(color.r or 1, color.g or 1, color.b or 1, color.a or 0.8)
    f.AbsorbBar:SetAlpha(color.a or 0.8)
    f.AbsorbBar:Show()
end

local function clearAbsorbForBarType(barType)
    local f = UI.ResourceBar._getFrame and UI.ResourceBar._getFrame(barType)
    if f and f.AbsorbBar then
        f.AbsorbBar:Hide()
    end
end

function UI.ResourceBar.SetFrameAbsorbForBar(barType, current, max, absorbAmount)
    setAbsorbForBarType(barType, current, max, absorbAmount)
end

function UI.ResourceBar.ClearFrameAbsorbForBar(barType)
    clearAbsorbForBarType(barType)
end

KCDM.UI = UI
