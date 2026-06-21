local UI = KCDM.Module("UI")
UI.CastBar = UI.CastBar or {}
local Utils = KCDM.Utils
local Duration = KCDM.Duration

local frame = nil
local castData = {
    isCasting = false,
    isChanneling = false,
    spellName = "",
    spellID = nil,
    icon = nil,
    startTime = 0,
    endTime = 0,
    duration = nil,
    castID = nil,
}

local DEFAULT_WIDTH = 200
local DEFAULT_HEIGHT = 30
local DEFAULT_BG_COLOR = { 0.1, 0.1, 0.1, 0.8 }
local DEFAULT_BAR_COLOR = { 0.6, 0.2, 0.9, 1.0 }
local DEFAULT_BORDER_WIDTH = 1
local DEFAULT_BORDER_COLOR = { 0, 0, 0, 1 }
local DEFAULT_TEXTURE = "Interface\\Buttons\\WHITE8x8"

local function resolveTexturePath(textureName)
    if textureName == "Solid" then
        return DEFAULT_TEXTURE
    end
    if Utils and Utils.ResolveTexturePath then
        return Utils.ResolveTexturePath(textureName)
    end
    return DEFAULT_TEXTURE
end

local function getIconSize(height, borderWidth)
    return (height or DEFAULT_HEIGHT) + 2 * (borderWidth or DEFAULT_BORDER_WIDTH)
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

local function createFrame()
    local f = CreateFrame("Frame", "KCDM_CastBar", UIParent, "BackdropTemplate")
    local initialIconSize = getIconSize(DEFAULT_HEIGHT, DEFAULT_BORDER_WIDTH)
    f:SetSize(DEFAULT_WIDTH + initialIconSize + 4, math.max(DEFAULT_HEIGHT, initialIconSize))
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop(getBackdrop(DEFAULT_BORDER_WIDTH))
    f:SetBackdropBorderColor(
        DEFAULT_BORDER_COLOR[1],
        DEFAULT_BORDER_COLOR[2],
        DEFAULT_BORDER_COLOR[3],
        DEFAULT_BORDER_COLOR[4]
    )
    f:SetBackdropColor(DEFAULT_BG_COLOR[1], DEFAULT_BG_COLOR[2], DEFAULT_BG_COLOR[3], DEFAULT_BG_COLOR[4])
    f:SetAlpha(0)
    f:Show()

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(initialIconSize, initialIconSize)
    icon:SetPoint("LEFT", f, "LEFT", DEFAULT_BORDER_WIDTH, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.Icon = icon

    local statusBar = CreateFrame("StatusBar", nil, f)
    statusBar:SetPoint("LEFT", icon, "RIGHT", 2, 0)
    statusBar:SetPoint("TOP", f, "TOP", 0, -DEFAULT_BORDER_WIDTH)
    statusBar:SetPoint("BOTTOM", f, "BOTTOM", 0, DEFAULT_BORDER_WIDTH)
    statusBar:SetPoint("RIGHT", f, "RIGHT", -DEFAULT_BORDER_WIDTH, 0)
    statusBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    statusBar:SetMinMaxValues(0, 1)
    statusBar:SetValue(0)
    statusBar:SetStatusBarColor(DEFAULT_BAR_COLOR[1], DEFAULT_BAR_COLOR[2], DEFAULT_BAR_COLOR[3], DEFAULT_BAR_COLOR[4])
    f.StatusBar = statusBar

    local spark = statusBar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetWidth(16)
    spark:SetHeight(statusBar:GetHeight() * 1.5)
    spark:SetPoint("CENTER", statusBar, "LEFT", 0, 0)
    spark:Hide()
    f.Spark = spark

    local spellNameText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    spellNameText:SetPoint("LEFT", statusBar, "LEFT", 5, 0)
    spellNameText:SetJustifyH("LEFT")
    spellNameText:SetText("")
    f.SpellNameText = spellNameText

    local castTimeText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    castTimeText:SetPoint("RIGHT", statusBar, "RIGHT", -5, 0)
    castTimeText:SetJustifyH("RIGHT")
    castTimeText:SetText("")
    f.CastTimeText = castTimeText

    f._acdmcBDragEnabled = false
    Utils.SetupDraggableFrame(f, {
        dragStateKey = "_acdmcBDragging",
        isEnabled = function(self)
            return self._acdmcBDragEnabled == true
        end,
        isLocked = function()
            return KCDM.DB.Get() and KCDM.DB.Get().locked == true
        end,
        onDragStop = function(_, point, relativeTo, relativePoint, x, y)
            local db = KCDM.DB.Get()
            if not (db and type(db.castBar) == "table") then
                return
            end

            local anchor = Utils.BuildAnchorFromPoint(
                point,
                relativeTo,
                relativePoint,
                x,
                y,
                db.castBar.anchor
            )

            if anchor then
                db.castBar.anchor = anchor
            end
        end,
    })

    frame = f
    return f
end

local function getFrame()
    if not frame then
        return createFrame()
    end
    return frame
end
-- Expose for diagnostic access
UI.CastBar._getFrame = getFrame

local function isCreated()
    return frame ~= nil
end

local function show()
    local f = getFrame()
    if f then
        f:Show()
    end
end

local function hide()
    if frame then
        frame:Hide()
        castData.isCasting = false
        castData.isChanneling = false
    end
end

local function isShown()
    return frame and frame:IsShown()
end

local function setSize(width, height)
    local f = getFrame()
    if not f then return end

    local config = UI.CastBar.GetConfig()
    local showIcon = config.showIcon
    local borderWidth = config.borderWidth or DEFAULT_BORDER_WIDTH
    local iconSize = getIconSize(height, borderWidth)
    local actualHeight = math.max(height, showIcon and iconSize or height)
    local actualWidth = width

    f:SetSize(actualWidth, actualHeight)

    if f.Icon then
        if showIcon then
            f.Icon:SetSize(iconSize, iconSize)
            f.Icon:Show()
        else
            f.Icon:Hide()
        end
    end

    if f.Icon then
        f.Icon:ClearAllPoints()
        f.Icon:SetPoint("LEFT", f, "LEFT", borderWidth, 0)
    end

    if f.StatusBar then
        f.StatusBar:ClearAllPoints()
        if showIcon then
            f.StatusBar:SetPoint("LEFT", f.Icon, "RIGHT", 2, 0)
        else
            f.StatusBar:SetPoint("LEFT", f, "LEFT", borderWidth, 0)
        end
        f.StatusBar:SetPoint("TOP", f, "TOP", 0, -borderWidth)
        f.StatusBar:SetPoint("BOTTOM", f, "BOTTOM", 0, borderWidth)
        f.StatusBar:SetPoint("RIGHT", f, "RIGHT", -borderWidth, 0)
    end

    if f.Spark then
        f.Spark:SetHeight(actualHeight * 1.5)
    end
end

local function setBackgroundColor(r, g, b, a)
    local f = getFrame()
    if f then
        f:SetBackdropColor(r, g, b, a or 0.8)
    end
end

local function setBarColor(r, g, b, a)
    local f = getFrame()
    if f and f.StatusBar then
        f.StatusBar:SetStatusBarColor(r, g, b, a or 1)
    end
end

local function setTexture(textureName)
    local texturePath = resolveTexturePath(textureName)
    local f = getFrame()
    if f and f.StatusBar then
        f.StatusBar:SetStatusBarTexture(texturePath)
    end
end

local function setFrameStrata(strata)
    local f = getFrame()
    if f then
        f:SetFrameStrata(strata)
    end
end

local function setBorderWidth(width)
    local f = getFrame()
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

local function setBorderColor(r, g, b, a)
    local f = getFrame()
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

local function setAnchor(anchor)
    local f = getFrame()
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

local function setTextFont(fontFace, fontSize, fontFlags)
    local f = getFrame()
    if not f then return end

    if Utils and Utils.SafeSetFont then
        Utils.SafeSetFont(f.SpellNameText, fontFace, fontSize, fontFlags)
        Utils.SafeSetFont(f.CastTimeText, fontFace, fontSize, fontFlags)
    else
        if f.SpellNameText then
            f.SpellNameText:SetFont(fontFace, fontSize, fontFlags)
        end
        if f.CastTimeText then
            f.CastTimeText:SetFont(fontFace, fontSize, fontFlags)
        end
    end
end

local function setTextColor(r, g, b, a)
    local f = getFrame()
    if not f then return end

    if f.SpellNameText then
        f.SpellNameText:SetTextColor(r, g, b, a)
    end
    if f.CastTimeText then
        f.CastTimeText:SetTextColor(r, g, b, a)
    end
end

local function setSpellNameVisible(visible)
    local f = getFrame()
    if f and f.SpellNameText then
        if visible then
            f.SpellNameText:Show()
        else
            f.SpellNameText:Hide()
        end
    end
end

local function setCastTimeVisible(visible)
    local f = getFrame()
    if f and f.CastTimeText then
        if visible then
            f.CastTimeText:Show()
        else
            f.CastTimeText:Hide()
        end
    end
end

local function setIconVisible(visible)
    local f = getFrame()
    if f and f.Icon then
        if visible then
            f.Icon:Show()
        else
            f.Icon:Hide()
        end
    end
end

local function applyDurationToStatusBar(statusBar, durationObject, isChanneling)
    if not statusBar or not Duration.IsDurationObject or not Duration.IsDurationObject(durationObject) then
        return false
    end

    local timerDirection = Enum and Enum.StatusBarTimerDirection
    local direction = nil
    if type(timerDirection) == "table" then
        direction = isChanneling and timerDirection.RemainingTime or timerDirection.ElapsedTime
    end

    if type(statusBar.SetTimerDuration) == "function" then
        local ok = pcall(statusBar.SetTimerDuration, statusBar, durationObject, nil, direction)
        if ok then
            return true
        end
    end

    return false
end

local function updateSpark(self)
    if not self or not self.Spark or not self.StatusBar then
        return
    end

    local getStatusBarTexture = self.StatusBar.GetStatusBarTexture
    if type(getStatusBarTexture) ~= "function" then
        self.Spark:Hide()
        return
    end

    local texture = getStatusBarTexture(self.StatusBar)
    if not texture then
        self.Spark:Hide()
        return
    end

    self.Spark:ClearAllPoints()
    self.Spark:SetPoint("CENTER", texture, "RIGHT", 0, 0)
    self.Spark:Show()
end

local function updateCastTimeText(fontString, durationObject)
    if not fontString or not Duration.IsDurationObject or not Duration.IsDurationObject(durationObject) then
        return false
    end

    local getRemainingDuration = durationObject.GetRemainingDuration
    if type(getRemainingDuration) ~= "function" then
        return false
    end

    local ok, remaining = pcall(getRemainingDuration, durationObject)
    if not ok or remaining == nil then
        return false
    end

    if type(fontString.SetFormattedText) == "function" then
        local formattedOk = pcall(fontString.SetFormattedText, fontString, "%.1f", remaining)
        if formattedOk then
            return true
        end
    end

    fontString:SetText(remaining)
    return true
end

local castBarElapsed = 0
local CAST_BAR_UPDATE_INTERVAL = 0.04

local function onCastBarUpdate(self, dt)
    if not castData.isCasting and not castData.isChanneling then
        return
    end

    castBarElapsed = castBarElapsed + dt
    if castBarElapsed < CAST_BAR_UPDATE_INTERVAL then return end
    castBarElapsed = 0

    updateSpark(self)

    if self.CastTimeText and self.CastTimeText:IsShown() then
        updateCastTimeText(self.CastTimeText, castData.duration)
    end
end

local function updateDuration(durationObject, isChanneling)
    local f = getFrame()
    if not f then
        return
    end

    castData.duration = durationObject
    castData.isChanneling = isChanneling == true
    castData.isCasting = not castData.isChanneling

    if f.StatusBar then
        applyDurationToStatusBar(f.StatusBar, durationObject, castData.isChanneling)
    end

    if f.CastTimeText and f.CastTimeText:IsShown() then
        updateCastTimeText(f.CastTimeText, durationObject)
    end

    updateSpark(f)
end

local function startCast(spellName, spellID, icon, durationObject, castID, isChanneling)
    local f = getFrame()
    if not f then
        return
    end

    castData.isCasting = not isChanneling
    castData.isChanneling = isChanneling
    castData.spellName = spellName or ""
    castData.spellID = spellID
    castData.icon = icon
    castData.startTime = 0
    castData.endTime = 0
    castData.duration = durationObject
    castData.castID = castID

    local config = UI.CastBar.GetConfig()

    if f.Icon then
        f.Icon:SetTexture(icon)
        if config.showIcon ~= false then
            f.Icon:Show()
        else
            f.Icon:Hide()
        end
    end

    if f.SpellNameText then
        f.SpellNameText:SetText(spellName)
        if config.showSpellName ~= false then
            f.SpellNameText:Show()
        else
            f.SpellNameText:Hide()
        end
    end

    if f.CastTimeText then
        f.CastTimeText:SetText("")
        if config.showCastTime ~= false then
            f.CastTimeText:Show()
            updateCastTimeText(f.CastTimeText, durationObject)
        else
            f.CastTimeText:Hide()
        end
    end

    if f.StatusBar then
        applyDurationToStatusBar(f.StatusBar, durationObject, isChanneling)
    end

    updateSpark(f)

    f:SetScript("OnUpdate", onCastBarUpdate)
    f:Show()
end

local function clearCastVisuals()
    local f = getFrame()
    if f then
        f:SetScript("OnUpdate", nil)
        if f.Icon then f.Icon:Hide() end
        if f.SpellNameText then f.SpellNameText:SetText("") end
        if f.CastTimeText then f.CastTimeText:SetText("") end
        if f.Spark then f.Spark:Hide() end
        if f.StatusBar then
            if type(f.StatusBar.SetTimerDuration) == "function" then
                local zeroDur = Duration.CreateZero()
                if zeroDur then
                    pcall(f.StatusBar.SetTimerDuration, f.StatusBar, zeroDur)
                end
            end
            f.StatusBar:SetValue(0)
        end
    end
    castData.isCasting = false
    castData.isChanneling = false
    castData.duration = nil
end

local function stopCast(castID)
    if castData.isChanneling then
        return false
    end

    if castID and castData.castID and castID ~= castData.castID then
        return false
    end

    clearCastVisuals()
    return true
end

local function getClassColor()
    local _, className = UnitClass("player")
    if not className then
        return DEFAULT_BAR_COLOR
    end
    local raidColors = rawget(_G, "RAID_CLASS_COLORS")
    if type(raidColors) ~= "table" then
        return DEFAULT_BAR_COLOR
    end
    local color = raidColors[className]
    if type(color) ~= "table" then
        return DEFAULT_BAR_COLOR
    end
    return { color.r or 1, color.g or 1, color.b or 1, 1 }
end

local function applyAppearance(config)
    config = config or {}
    local f = getFrame()

    local width = config.width or DEFAULT_WIDTH
    local height = config.height or DEFAULT_HEIGHT
    local bg = config.backgroundColor or DEFAULT_BG_COLOR
    local bar = config.barColor or DEFAULT_BAR_COLOR
    local strata = config.frameStrata or "MEDIUM"

    if config.useClassColor then
        bar = getClassColor()
    end

    local borderWidth = config.borderWidth or DEFAULT_BORDER_WIDTH
    local borderColor = config.borderColor or DEFAULT_BORDER_COLOR

    if config.matchAnchorWidth and config.anchor then
        local parentWidth = getParentFrameWidth(config.anchor)
        if parentWidth then
            width = parentWidth
        end
    end

    setSize(width, height)
    setFrameStrata(strata)
    setBorderWidth(borderWidth)
    if borderWidth and borderWidth > 0 then
        setBorderColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
    end
    setBackgroundColor(bg[1], bg[2], bg[3], bg[4] or 0.8)
    setBarColor(bar[1], bar[2], bar[3], bar[4] or 1)
    setTexture(config.texture)

    if config.text then
        local textConfig = config.text
        local fontSize = textConfig.fontSize or 12
        if textConfig.scaleWithIcon then
            local iconSize = getIconSize(height, borderWidth)
            fontSize = math.floor(iconSize * 0.5)
        end
        setTextFont(textConfig.fontFace or "Fonts\\FRIZQT__.TTF", fontSize, textConfig.fontFlags or "OUTLINE")
        setTextColor(
            textConfig.color and textConfig.color.r or 1,
            textConfig.color and textConfig.color.g or 1,
            textConfig.color and textConfig.color.b or 1,
            textConfig.color and textConfig.color.a or 1
        )

        if f.SpellNameText and f.StatusBar then
            local sn = textConfig.spellName or {}
            f.SpellNameText:ClearAllPoints()
            f.SpellNameText:SetPoint(
                sn.point or "LEFT",
                f.StatusBar,
                sn.relativePoint or "LEFT",
                sn.offsetX or 5,
                sn.offsetY or 0
            )
        end

        if f.CastTimeText and f.StatusBar then
            local ct = textConfig.castTime or {}
            f.CastTimeText:ClearAllPoints()
            f.CastTimeText:SetPoint(
                ct.point or "RIGHT",
                f.StatusBar,
                ct.relativePoint or "RIGHT",
                ct.offsetX or -5,
                ct.offsetY or 0
            )
        end
    end

    setSpellNameVisible(config.showSpellName ~= false)
    setCastTimeVisible(config.showCastTime ~= false)
    setIconVisible(config.showIcon ~= false)
end

function UI.CastBar.GetFrame()
    return getFrame()
end

function UI.CastBar.IsFrameCreated()
    return isCreated()
end

function UI.CastBar.ShowFrame()
    show()
end

function UI.CastBar.HideFrame()
    hide()
end

function UI.CastBar.IsFrameShown()
    return isShown()
end

function UI.CastBar.SetFrameDragEnabled(enabled)
    local f = getFrame()
    if f then
        f._acdmcBDragEnabled = enabled == true
    end
end

function UI.CastBar.SetFrameSize(width, height)
    setSize(width, height)
end

function UI.CastBar.SetFrameBackgroundColor(r, g, b, a)
    setBackgroundColor(r, g, b, a)
end

function UI.CastBar.SetFrameBarColor(r, g, b, a)
    setBarColor(r, g, b, a)
end

function UI.CastBar.SetFrameAnchor(anchor)
    setAnchor(anchor)
end

function UI.CastBar.SetFrameStrata(strata)
    setFrameStrata(strata)
end

function UI.CastBar.SetFrameBorderWidth(width)
    setBorderWidth(width)
end

function UI.CastBar.SetFrameBorderColor(r, g, b, a)
    setBorderColor(r, g, b, a)
end

function UI.CastBar.SetFrameTextFont(fontFace, fontSize, fontFlags)
    setTextFont(fontFace, fontSize, fontFlags)
end

function UI.CastBar.SetFrameTextColor(r, g, b, a)
    setTextColor(r, g, b, a)
end

function UI.CastBar.SetSpellNameVisible(visible)
    setSpellNameVisible(visible)
end

function UI.CastBar.SetCastTimeVisible(visible)
    setCastTimeVisible(visible)
end

function UI.CastBar.SetIconVisible(visible)
    setIconVisible(visible)
end

function UI.CastBar.UpdateDuration(durationObject, isChanneling)
    updateDuration(durationObject, isChanneling)
end

function UI.CastBar.StartCast(spellName, spellID, icon, durationObject, castID, isChanneling)
    startCast(spellName, spellID, icon, durationObject, castID, isChanneling)
end

function UI.CastBar.StopCast(castID)
    return stopCast(castID)
end

function UI.CastBar.StopChannel()
    clearCastVisuals()
end

function UI.CastBar.IsCasting()
    return castData.isCasting
end

function UI.CastBar.IsChanneling()
    return castData.isChanneling
end

function UI.CastBar.ApplyFrameAppearance(config)
    applyAppearance(config)
end
