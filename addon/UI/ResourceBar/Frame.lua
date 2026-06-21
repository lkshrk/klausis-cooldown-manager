local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}
-- luacheck: globals UnitHealth UnitPowerType
local Utils = KCDM.Utils
local L = KCDM.L or {}

local BAR_PRIMARY = "primary"
local BAR_SECONDARY = "secondary"
local BAR_HEALTH = "health"

local VALID_BAR_TYPES = {
    [BAR_PRIMARY] = true,
    [BAR_SECONDARY] = true,
    [BAR_HEALTH] = true,
}

local FRAME_NAMES = {
    [BAR_PRIMARY] = "KCDM_PrimaryResourceBar",
    [BAR_SECONDARY] = "KCDM_ResourceBar",
    [BAR_HEALTH] = "KCDM_HealthBar",
}

local DRAG_STATE_KEYS = {
    [BAR_PRIMARY] = "_acdmpprbDragging",
    [BAR_SECONDARY] = "_acdmrbDragging",
    [BAR_HEALTH] = "_acdmhbDragging",
}

local frames = {
    [BAR_PRIMARY] = nil,
    [BAR_SECONDARY] = nil,
    [BAR_HEALTH] = nil,
}
-- Expose for sibling files (Labels.lua, Appearance.lua)
UI.ResourceBar._frames = frames
UI.ResourceBar._getFrame = function(barType) return frames[barType] end

local DEFAULT_WIDTH = 200
local DEFAULT_HEIGHT = 20
local DEFAULT_FG_COLOR = { 0.6, 0.2, 0.9, 1.0 }
local DEFAULT_BG_COLOR = { 0.1, 0.1, 0.1, 0.8 }
local DEFAULT_BORDER_WIDTH = 1
local DEFAULT_BORDER_COLOR = { 0, 0, 0, 1 }
local DEFAULT_TEXTURE = "Interface\\Buttons\\WHITE8x8"

local function normalizeBarType(barType)
    if VALID_BAR_TYPES[barType] then
        return barType
    end
    return BAR_SECONDARY
end

local function getBarDbKey(barType)
    local keyFromConfig = UI.ResourceBar.GetBarDBKey and UI.ResourceBar.GetBarDBKey(barType)
    if keyFromConfig then
        return keyFromConfig
    end
    if barType == BAR_PRIMARY then
        return "primaryResourceBar"
    elseif barType == BAR_HEALTH then
        return "healthBar"
    end
    return "secondaryResourceBar"
end

local function resolveTexturePath(textureName)
    if textureName == L.CONFIG_TEXTURE_SOLID then
        return DEFAULT_TEXTURE
    end
    if Utils and Utils.ResolveTexturePath then
        return Utils.ResolveTexturePath(textureName)
    end
    return DEFAULT_TEXTURE
end

local function getBackdrop(borderWidth)
    borderWidth = borderWidth or DEFAULT_BORDER_WIDTH
    return {
        bgFile = "Interface\\Buttons\\WHITE8x8",
        tile = false,
        tileSize = 0,
        edgeFile = borderWidth > 0 and "Interface\\Buttons\\WHITE8x8" or nil,
        edgeSize = borderWidth,
        insets = { left = borderWidth, right = borderWidth, top = borderWidth, bottom = borderWidth }
    }
end

local function createFrame(barType)
    barType = normalizeBarType(barType)

    local f = CreateFrame("Frame", FRAME_NAMES[barType], UIParent, "BackdropTemplate")
    f:SetSize(DEFAULT_WIDTH, DEFAULT_HEIGHT)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop(getBackdrop(DEFAULT_BORDER_WIDTH))
    f:SetBackdropColor(DEFAULT_BG_COLOR[1], DEFAULT_BG_COLOR[2], DEFAULT_BG_COLOR[3], DEFAULT_BG_COLOR[4])
    f:SetBackdropBorderColor(
        DEFAULT_BORDER_COLOR[1],
        DEFAULT_BORDER_COLOR[2],
        DEFAULT_BORDER_COLOR[3],
        DEFAULT_BORDER_COLOR[4]
    )
    f:SetAlpha(0)
    f:Show()

    local statusBar = CreateFrame("StatusBar", nil, f)
    statusBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    statusBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    statusBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    statusBar:SetMinMaxValues(0, 1)
    statusBar:SetValue(0)

    f.StatusBar = statusBar

    local predictionBar = CreateFrame("StatusBar", nil, f)
    predictionBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    predictionBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    predictionBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    predictionBar:SetMinMaxValues(0, 1)
    predictionBar:SetValue(0)
    predictionBar:SetStatusBarColor(1, 1, 1, 0.5)
    predictionBar:SetFrameLevel(statusBar:GetFrameLevel() + 1)
    predictionBar:Hide()

    f.PredictionBar = predictionBar

    local absorbBar = CreateFrame("StatusBar", nil, f)
    absorbBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    absorbBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    absorbBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    absorbBar:SetMinMaxValues(0, 1)
    absorbBar:SetValue(0)
    absorbBar:SetFrameLevel(statusBar:GetFrameLevel() + 2)
    absorbBar:Hide()

    f.AbsorbBar = absorbBar

    local overhealGlow = f:CreateTexture(nil, "OVERLAY")
    overhealGlow:SetTexture("Interface\\Buttons\\WHITE8x8")
    overhealGlow:SetPoint("TOPRIGHT", f.StatusBar, "TOPRIGHT", 0, 0)
    overhealGlow:SetPoint("BOTTOMRIGHT", f.StatusBar, "BOTTOMRIGHT", 0, 0)
    overhealGlow:SetWidth(6)
    overhealGlow:Hide()
    f.OverhealGlow = overhealGlow

    local separatorLayer = CreateFrame("Frame", nil, f)
    separatorLayer:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    separatorLayer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    separatorLayer:SetFrameLevel(statusBar:GetFrameLevel() + 2)
    f.SeparatorLayer = separatorLayer

    f.Separators = {}

    local mainText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mainText:SetPoint("CENTER", statusBar, "CENTER", 0, 0)
    mainText:SetText("")
    f.MainText = mainText
    f.Text = mainText

    local additionalText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    additionalText:SetPoint("RIGHT", statusBar, "RIGHT", -6, 0)
    additionalText:SetJustifyH("RIGHT")
    additionalText:SetText("")
    f.AdditionalText = additionalText

    f._acdmrbDragEnabled = false
    Utils.SetupDraggableFrame(f, {
        dragStateKey = DRAG_STATE_KEYS[barType],
        isEnabled = function(self)
            return self._acdmrbDragEnabled == true
        end,
        isLocked = function()
            return KCDM.DB.Get() and KCDM.DB.Get().locked == true
        end,
        onDragStop = function(_, point, relativeTo, relativePoint, x, y)
            local db = KCDM.DB.Get()
            if not db then
                return
            end

            local key = getBarDbKey(barType)
            db[key] = db[key] or {}

            local anchor = Utils.BuildAnchorFromPoint(
                point,
                relativeTo,
                relativePoint,
                x,
                y,
                db[key].anchor
            )

            if anchor then
                db[key].anchor = anchor
            end
        end,
    })

    frames[barType] = f
    return f
end

local function getFrame(barType)
    barType = normalizeBarType(barType)
    if not frames[barType] then
        return createFrame(barType)
    end
    return frames[barType]
end

local function isCreated(barType)
    barType = normalizeBarType(barType)
    return frames[barType] ~= nil
end

local function hide(barType)
    barType = normalizeBarType(barType)
    local f = frames[barType]
    if type(f) == "table" and type(f.Hide) == "function" then
        f:Hide()
    end
end

local function isShown(barType)
    barType = normalizeBarType(barType)
    local f = frames[barType]
    if type(f) == "table" and type(f.IsShown) == "function" then
        return f:IsShown()
    end
    return false
end

local function setSize(barType, width, height)
    local f = getFrame(barType)
    if f then
        f:SetSize(width, height)
        local sb = f.StatusBar
        if sb then
            sb:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
            sb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        end

        if UI.ResourceBar.UpdateSeparatorsForBar then
            UI.ResourceBar.UpdateSeparatorsForBar(barType)
        end
    end
end

local function clearSeparatorsForBar(barType)
    local f = getFrame(barType)
    if not f or type(f.Separators) ~= "table" then
        return
    end

    for _, separator in ipairs(f.Separators) do
        if separator then
            separator:Hide()
        end
    end
end

local function computeSeparatorRatios(separators, max)
    if type(separators) ~= "table" then return {} end
    local mode = separators.mode or "none"
    if mode == "none" then return {} end

    local ratios = {}

    if mode == "percent" then
        local step = type(separators.step) == "number" and separators.step or 20
        if step <= 0 or step >= 100 then return {} end
        local p = step
        while p < 100 do
            ratios[#ratios + 1] = p / 100
            p = p + step
        end
        return ratios
    end

    if mode == "absolute" then
        if type(max) ~= "number" or max <= 0 then return {} end
        local values = separators.values
        if type(values) ~= "table" then return {} end
        for _, v in ipairs(values) do
            if type(v) == "number" and v > 0 and v < max then
                ratios[#ratios + 1] = v / max
            end
        end
        return ratios
    end

    return {}
end

local function updateSeparatorsForBar(barType, max)
    local f = getFrame(barType)
    if not f or not f.StatusBar then
        return
    end

    local config = UI.ResourceBar.GetConfig and UI.ResourceBar.GetConfig(barType) or {}
    local borderWidth = config.borderWidth or DEFAULT_BORDER_WIDTH
    local borderColor = config.borderColor or DEFAULT_BORDER_COLOR
    local reverseFill = config.reverseFill == true

    local width = f.StatusBar:GetWidth()
    if not width or width <= 0 then
        clearSeparatorsForBar(barType)
        return
    end

    local ratios = computeSeparatorRatios(config.separators, max)
    f.Separators = f.Separators or {}

    for i, ratio in ipairs(ratios) do
        local separator = f.Separators[i]
        if not separator then
            local separatorParent = f.SeparatorLayer or f
            separator = separatorParent:CreateTexture(nil, "OVERLAY")
            separator:SetTexture("Interface\\Buttons\\WHITE8x8")
            f.Separators[i] = separator
        end

        separator:ClearAllPoints()
        separator:SetColorTexture(
            borderColor[1] or 0,
            borderColor[2] or 0,
            borderColor[3] or 0,
            borderColor[4] or 1
        )
        separator:SetWidth(borderWidth > 0 and borderWidth or 1)
        separator:SetPoint("TOP", f, "TOP", 0, 0)
        separator:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
        -- With reverseFill, the filled portion grows from right → mirror separator offsets.
        local effectiveRatio = reverseFill and (1 - ratio) or ratio
        separator:SetPoint("LEFT", f.StatusBar, "LEFT", width * effectiveRatio, 0)
        separator:Show()
    end

    for i = #ratios + 1, #f.Separators do
        local separator = f.Separators[i]
        if separator then
            separator:Hide()
        end
    end
end

local function setForegroundColor(barType, r, g, b, a)
    local f = getFrame(barType)
    if f and f.StatusBar then
        f.StatusBar:SetStatusBarColor(r, g, b, a or 1)
    end
end

local function setReverseFill(barType, reverse)
    local f = getFrame(barType)
    if not f then return end
    local flag = reverse == true
    local bars = { f.StatusBar, f.PredictionBar, f.AbsorbBar }
    for _, bar in ipairs(bars) do
        if bar and type(bar.SetReverseFill) == "function" then
            pcall(bar.SetReverseFill, bar, flag)
        end
    end
end

local function setTexture(barType, textureName)
    local texturePath = resolveTexturePath(textureName)
    local f = getFrame(barType)
    if f then
        if f.StatusBar then
            f.StatusBar:SetStatusBarTexture(texturePath)
        end
        if f.PredictionBar then
            f.PredictionBar:SetStatusBarTexture(texturePath)
        end
    end
end

local function setAbsorbTexture(barType, textureName)
    local texturePath = resolveTexturePath(textureName)
    local f = getFrame(barType)
    if f and f.AbsorbBar then
        f.AbsorbBar:SetStatusBarTexture(texturePath)
    end
end

local function setBackgroundColor(barType, r, g, b, a)
    local f = getFrame(barType)
    if f then
        f:SetBackdropColor(r, g, b, a or 0.8)
    end
end

local function setFrameStrata(barType, strata)
    local f = getFrame(barType)
    if f then
        f:SetFrameStrata(strata)
    end
end

local function setBorderWidth(barType, width)
    local f = getFrame(barType)
    if not f then return end

    width = width or DEFAULT_BORDER_WIDTH
    local backdrop = getBackdrop(width)
    f:SetBackdrop(backdrop)

    local r, g, b, a = f:GetBackdropColor()
    f:SetBackdropColor(r, g, b, a)
    local br, bg, bb, ba = f:GetBackdropBorderColor()
    if width > 0 then
        f:SetBackdropBorderColor(br, bg, bb, ba)
    end
end

local function setBorderColor(barType, r, g, b, a)
    local f = getFrame(barType)
    if f then
        f:SetBackdropBorderColor(r, g, b, a or 1)
    end
end

local function resolveParentFrame(anchor)
    if not anchor or not anchor.parentKey then
        return "UIParent"
    end

    local parentKey = anchor.parentKey

    if parentKey == "SCREEN_CENTER" then
        return "UIParent"
    end

    local targetGroupName = parentKey:match("^GROUP:(.+)$")
    if targetGroupName then
        local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
        for i, grp in ipairs(groups) do
            if grp.name == targetGroupName then
                local kcdmUI = KCDM.UI
                local containers = kcdmUI.Containers or kcdmUI._internal or {}
                local getGroupFrame = containers.GetGroupFrame
                if type(getGroupFrame) == "function" then
                    local groupFrame = getGroupFrame(i, grp)
                    if groupFrame then
                        return groupFrame
                    end
                end
                break
            end
        end
    end

    local frameName = parentKey:match("^FRAME:(.+)$")
    if frameName and type(rawget(_G, frameName)) == "table" then
        return _G[frameName]
    end

    return "UIParent"
end

local function getParentFrameWidth(anchor)
    if not anchor or not anchor.parentKey then
        return
    end

    local parentKey = anchor.parentKey
    if parentKey == "SCREEN_CENTER" then
        return
    end

    local targetGroupName = parentKey:match("^GROUP:(.+)$")
    if targetGroupName then
        local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
        for i, grp in ipairs(groups) do
            if grp.name == targetGroupName then
                local kcdmUI = KCDM.UI
                local containers = kcdmUI.Containers or kcdmUI._internal or {}
                local getGroupFrame = containers.GetGroupFrame
                if type(getGroupFrame) == "function" then
                    local groupFrame = getGroupFrame(i, grp)
                    if groupFrame then
                        return groupFrame:GetWidth()
                    end
                end
                break
            end
        end
    end

    local frameName = parentKey:match("^FRAME:(.+)$")
    if frameName then
        local f = rawget(_G, frameName)
        if type(f) == "table" and type(f.GetWidth) == "function" then
            return f:GetWidth()
        end
    end

    return
end

local function setAnchor(barType, anchor)
    local f = getFrame(barType)
    if not f then return end

    local parentFrame = resolveParentFrame(anchor)

    f:ClearAllPoints()
    f:SetPoint(
        anchor.point or "CENTER",
        parentFrame,
        anchor.relativePoint or "CENTER",
        anchor.offsetX or 0,
        anchor.offsetY or 0
    )
end

local function setPowerValues(barType, current, max)
    local f = getFrame(barType)
    if not f or not f.StatusBar then return end

    local minMaxValue = max
    if minMaxValue == nil then
        minMaxValue = 1
    end

    pcall(function()
        f.StatusBar:SetMinMaxValues(0, minMaxValue)
    end)

    -- Skip StatusBar:SetValue when prediction is active — "cost" prediction
    -- sets StatusBar to the predicted (lower) value and PredictionBar to the
    -- current value.  Overwriting StatusBar here would collapse the gap.
    local predictionActive = f.PredictionBar and f.PredictionBar:IsShown()
    if not predictionActive then
        pcall(function()
            f.StatusBar:SetValue(current or 0)
        end)
    end

    updateSeparatorsForBar(barType, max)
end

local function getClassColor()
    local _, className = UnitClass("player")
    if not className then
        return DEFAULT_FG_COLOR
    end
    local raidColors = rawget(_G, "RAID_CLASS_COLORS")
    if type(raidColors) ~= "table" then
        return DEFAULT_FG_COLOR
    end
    local color = raidColors[className]
    if type(color) ~= "table" then
        return DEFAULT_FG_COLOR
    end
    return { color.r or 1, color.g or 1, color.b or 1, 1 }
end

local function getPowerTypeColor(barType)
    local normalized = normalizeBarType(barType)
    if normalized == BAR_HEALTH then
        local healthColor = rawget(_G, "GREEN_FONT_COLOR")
        if type(healthColor) == "table" and type(healthColor.GetRGBA) == "function" then
            local r, g, b, a = healthColor:GetRGBA()
            return { r or 0.098, g or 1, b or 0.098, a or 1 }
        end
        return { 0.098, 1, 0.098, 1 }
    end

    if normalized ~= BAR_PRIMARY or type(UnitPowerType) ~= "function" then
        return DEFAULT_FG_COLOR
    end

    local _, powerToken, altR, altG, altB = UnitPowerType("player")
    local powerColors = rawget(_G, "PowerBarColor")
    local info = type(powerColors) == "table" and powerToken and powerColors[powerToken] or nil
    if type(info) == "table" and type(info.r) == "number" and type(info.g) == "number" and type(info.b) == "number" then
        return { info.r, info.g, info.b, 1 }
    end

    if type(altR) == "number" and type(altG) == "number" and type(altB) == "number" then
        return { altR, altG, altB, 1 }
    end

    return DEFAULT_FG_COLOR
end

local function applyAppearance(barType, config)
    config = config or {}

    local width = config.width or DEFAULT_WIDTH
    local height = config.height or DEFAULT_HEIGHT
    local fg = config.foregroundColor
    local bg = config.backgroundColor or DEFAULT_BG_COLOR
    local strata = config.frameStrata or "MEDIUM"
    local borderWidth = config.borderWidth
    local borderColor = config.borderColor or DEFAULT_BORDER_COLOR

    if config.useClassColor then
        fg = getClassColor()
    elseif fg == nil then
        fg = getPowerTypeColor(barType)
    end

    fg = fg or DEFAULT_FG_COLOR

    if config.matchAnchorWidth and config.anchor then
        local parentWidth = getParentFrameWidth(config.anchor)
        if parentWidth then
            width = parentWidth
        end
    end

    setSize(barType, width, height)
    setFrameStrata(barType, strata)
    setBorderWidth(barType, borderWidth)
    if borderWidth and borderWidth > 0 then
        setBorderColor(barType, borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
    end
    setBackgroundColor(barType, bg[1], bg[2], bg[3], bg[4] or 0.8)
    setForegroundColor(barType, fg[1], fg[2], fg[3], fg[4] or 1)
    setReverseFill(barType, config.reverseFill)
    setTexture(barType, config.texture)
    if barType == BAR_HEALTH and type(config.absorb) == "table" then
        setAbsorbTexture(barType, config.absorb.texture)
    else
        UI.ResourceBar.ClearFrameAbsorbForBar(barType)
    end
    if UI.ResourceBar._applyTextAppearance then
        UI.ResourceBar._applyTextAppearance(barType, config.text)
    end
end

function UI.ResourceBar.GetFrameForBar(barType)
    return getFrame(barType)
end

function UI.ResourceBar.IsFrameCreatedForBar(barType)
    return isCreated(barType)
end

function UI.ResourceBar.ShowFrameForBar(barType)
    local f = getFrame(barType)
    if f then
        f:Show()
    end
end

function UI.ResourceBar.HideFrameForBar(barType)
    hide(barType)
end

function UI.ResourceBar.IsFrameShownForBar(barType)
    return isShown(barType)
end

function UI.ResourceBar.SetFrameDragEnabledForBar(barType, enabled)
    local f = getFrame(barType)
    if f then
        f._acdmrbDragEnabled = enabled == true
    end
end

function UI.ResourceBar.SetFrameSizeForBar(barType, width, height)
    setSize(barType, width, height)
end

function UI.ResourceBar.SetFrameForegroundColorForBar(barType, r, g, b, a)
    setForegroundColor(barType, r, g, b, a)
end

function UI.ResourceBar.SetFrameBackgroundColorForBar(barType, r, g, b, a)
    setBackgroundColor(barType, r, g, b, a)
end

function UI.ResourceBar.SetFrameAnchorForBar(barType, anchor)
    setAnchor(barType, anchor)
end

function UI.ResourceBar.SetFrameStrataForBar(barType, strata)
    setFrameStrata(barType, strata)
end

function UI.ResourceBar.SetFrameBorderWidthForBar(barType, width)
    setBorderWidth(barType, width)
end

function UI.ResourceBar.SetFrameBorderColorForBar(barType, r, g, b, a)
    setBorderColor(barType, r, g, b, a)
end

function UI.ResourceBar.SetFramePowerValuesForBar(barType, current, max)
    setPowerValues(barType, current, max)
end

function UI.ResourceBar.ApplyFrameAppearanceForBar(barType, config)
    applyAppearance(barType, config)
end

function UI.ResourceBar.GetFrame()
    return getFrame(BAR_SECONDARY)
end

function UI.ResourceBar.IsFrameCreated()
    return isCreated(BAR_SECONDARY)
end

function UI.ResourceBar.ShowFrame()
    UI.ResourceBar.ShowFrameForBar(BAR_SECONDARY)
end

function UI.ResourceBar.HideFrame()
    UI.ResourceBar.HideFrameForBar(BAR_SECONDARY)
end

function UI.ResourceBar.IsFrameShown()
    return isShown(BAR_SECONDARY)
end

function UI.ResourceBar.SetFrameDragEnabled(enabled)
    UI.ResourceBar.SetFrameDragEnabledForBar(BAR_SECONDARY, enabled)
end

function UI.ResourceBar.SetFrameSize(width, height)
    UI.ResourceBar.SetFrameSizeForBar(BAR_SECONDARY, width, height)
end

function UI.ResourceBar.SetFrameForegroundColor(r, g, b, a)
    UI.ResourceBar.SetFrameForegroundColorForBar(BAR_SECONDARY, r, g, b, a)
end

function UI.ResourceBar.SetFrameBackgroundColor(r, g, b, a)
    UI.ResourceBar.SetFrameBackgroundColorForBar(BAR_SECONDARY, r, g, b, a)
end

function UI.ResourceBar.SetFrameAnchor(anchor)
    UI.ResourceBar.SetFrameAnchorForBar(BAR_SECONDARY, anchor)
end

function UI.ResourceBar.SetFrameStrata(strata)
    UI.ResourceBar.SetFrameStrataForBar(BAR_SECONDARY, strata)
end

function UI.ResourceBar.SetFrameBorderWidth(width)
    UI.ResourceBar.SetFrameBorderWidthForBar(BAR_SECONDARY, width)
end

function UI.ResourceBar.SetFrameBorderColor(r, g, b, a)
    UI.ResourceBar.SetFrameBorderColorForBar(BAR_SECONDARY, r, g, b, a)
end

function UI.ResourceBar.SetFramePowerValues(current, max)
    UI.ResourceBar.SetFramePowerValuesForBar(BAR_SECONDARY, current, max)
end

function UI.ResourceBar.ApplyFrameAppearance(config)
    UI.ResourceBar.ApplyFrameAppearanceForBar(BAR_SECONDARY, config)
end

function UI.ResourceBar.UpdateSeparatorsForBar(barType)
    barType = normalizeBarType(barType)
    local powerType = UI.ResourceBar.DetectPowerForBar and UI.ResourceBar.DetectPowerForBar(barType)
    if not powerType then
        clearSeparatorsForBar(barType)
        return
    end

    local _, max = UI.ResourceBar.GetCurrentPowerValues(powerType)
    updateSeparatorsForBar(barType, max)
end

function UI.ResourceBar.ClearSeparatorsForBar(barType)
    clearSeparatorsForBar(normalizeBarType(barType))
end

function UI.ResourceBar.UpdateSeparators()
    UI.ResourceBar.UpdateSeparatorsForBar(BAR_PRIMARY)
    UI.ResourceBar.UpdateSeparatorsForBar(BAR_SECONDARY)
    UI.ResourceBar.UpdateSeparatorsForBar(BAR_HEALTH)
end

function UI.ResourceBar.ClearSeparators()
    clearSeparatorsForBar(BAR_SECONDARY)
end
