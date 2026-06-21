-- luacheck: globals UnitCastingDuration UnitChannelDuration
local UI = KCDM.Module("UI")
UI.CastBar = UI.CastBar or {}
local internal = UI._internal or {}
local Visibility = KCDM.Visibility
local Utils = KCDM.Utils

local isCasting = false
local castEndTimer = nil

local function clearCastEndTimer()
    if castEndTimer then
        castEndTimer:Cancel()
        castEndTimer = nil
    end
end

local function clearCastState()
    clearCastEndTimer()
    isCasting = false
    UI.CastBar.Refresh()
end

local function shouldShow()
    if not UI.CastBar.IsEnabled() then
        return false
    end

    local db = KCDM.DB.Get()
    if db and db.locked == false then
        return true
    end

    local config = UI.CastBar.GetConfig()
    local visibilityMode = config.visibilityMode or "always"

    if visibilityMode == "never" then
        return false
    end

    if visibilityMode == "onCast" then
        return isCasting
    end

    return true
end

function UI.CastBar.SyncCastBarMouseState()
    if not UI.CastBar.IsFrameCreated() then
        return false
    end

    local f = UI.CastBar.GetFrame()
    if type(f) ~= "table" then
        return false
    end

    local isEnabled = UI.CastBar.IsEnabled() == true
    UI.CastBar.SetFrameDragEnabled(isEnabled)

    local db = KCDM.DB.Get()
    local enableMouse = isEnabled and not (db and db.locked == true)
    Utils.SyncDraggableFrameMouseState(f, enableMouse)

    return enableMouse
end

local blizzardCastBarSuspended = false

-- NOTE: PlayerCastingBarFrame is Edit Mode managed in 12.0+. Calling Hide()
-- triggers a hooked HideBase() which is a protected function and taints at
-- any time (ADDON_ACTION_BLOCKED). Alpha/scale are non-secure and safe.
local function disableBlizzardCastBar()
    local blizzCastBar = rawget(_G, "PlayerCastingBarFrame")
    if type(blizzCastBar) ~= "table" or blizzardCastBarSuspended then
        return
    end

    blizzCastBar._acdSavedOnEvent = blizzCastBar:GetScript("OnEvent")
    blizzCastBar._acdSavedShow = blizzCastBar.Show
    blizzCastBar._acdSavedAlpha = blizzCastBar:GetAlpha()

    blizzCastBar:UnregisterAllEvents()
    blizzCastBar:SetScript("OnEvent", nil)
    blizzCastBar:SetAlpha(0)

    blizzCastBar.Show = function() end

    blizzardCastBarSuspended = true
end

local function enableBlizzardCastBar()
    local blizzCastBar = rawget(_G, "PlayerCastingBarFrame")
    if type(blizzCastBar) ~= "table" or not blizzardCastBarSuspended then
        return
    end

    blizzCastBar.Show = blizzCastBar._acdSavedShow

    if blizzCastBar._acdSavedOnEvent then
        blizzCastBar:SetScript("OnEvent", blizzCastBar._acdSavedOnEvent)
    end

    if blizzCastBar._acdSavedAlpha ~= nil then
        blizzCastBar:SetAlpha(blizzCastBar._acdSavedAlpha)
    end

    blizzCastBar._acdSavedOnEvent = nil
    blizzCastBar._acdSavedShow = nil
    blizzCastBar._acdSavedAlpha = nil

    blizzardCastBarSuspended = false
end

function UI.CastBar.Init()
    UI.CastBar.GetFrame()
    UI.CastBar.SyncCastBarMouseState()
    if UI.CastBar.IsEnabled() then
        disableBlizzardCastBar()
    end
end

function UI.CastBar.RefreshLayout()
    local config = UI.CastBar.GetConfig()

    UI.CastBar.SetFrameAnchor(config.anchor)
    UI.CastBar.ApplyFrameAppearance(config)

    return UI.CastBar.GetFrame(), config
end

function UI.CastBar.ApplyVisibility(f, config)
    if not f then
        return
    end

    local db = KCDM.DB.Get()
    local forceVisible = db and db.locked == false

    if not UI.CastBar.IsEnabled() then
        UI.CastBar.HideFrame()
        enableBlizzardCastBar()
        return
    end

    if not forceVisible and config.visibilityMode == "never" then
        UI.CastBar.HideFrame()
        enableBlizzardCastBar()
        return
    end

    if not forceVisible and config.visibilityMode == "onCast" and not isCasting then
        UI.CastBar.HideFrame()
        enableBlizzardCastBar()
        return
    end

    f:SetAlpha(1)
    f:Show()
    disableBlizzardCastBar()

    if isCasting then
        if f.Icon and config.showIcon ~= false then
            f.Icon:Show()
        end
        if f.Spark then
            f.Spark:Show()
        end
    else
        if f.Icon then
            f.Icon:Hide()
        end
        if f.SpellNameText then
            f.SpellNameText:SetText("")
        end
        if f.CastTimeText then
            f.CastTimeText:SetText("")
        end
        if f.Spark then
            f.Spark:Hide()
        end
        if f.StatusBar then
            f.StatusBar:SetValue(0)
        end
    end
end

function UI.CastBar.Refresh()
    UI.CastBar.SyncCastBarMouseState()
    local f, config = UI.CastBar.RefreshLayout()
    UI.CastBar.ApplyVisibility(f, config)
end

function UI.CastBar.Update()
    UI.CastBar.Refresh()
end

function UI.CastBar.Show()
    if shouldShow() then
        UI.CastBar.Refresh()
    end
end

function UI.CastBar.Hide()
    UI.CastBar.HideFrame()
    enableBlizzardCastBar()
end

function UI.CastBar.Enable(enabled)
    UI.CastBar.SetEnabled(enabled)

    if enabled then
        UI.CastBar.Refresh()
    else
        UI.CastBar.Hide()
        enableBlizzardCastBar()
    end

    if KCDM.Events and KCDM.Events.RequestRefresh then
        KCDM.Events.RequestRefresh()
    end
end

function UI.CastBar.SetSize(width, height)
    UI.CastBar.SetConfigSize(width, height)
    UI.CastBar.SetFrameSize(width, height)
end

function UI.CastBar.SetBackgroundColor(r, g, b, a)
    UI.CastBar.SetConfigBackgroundColor(r, g, b, a)
    UI.CastBar.SetFrameBackgroundColor(r, g, b, a)
end

function UI.CastBar.SetBarColor(r, g, b, a)
    UI.CastBar.SetConfigBarColor(r, g, b, a)
    UI.CastBar.SetFrameBarColor(r, g, b, a)
end

function UI.CastBar.SetAnchor(anchor)
    UI.CastBar.SetConfigAnchor(anchor)
    UI.CastBar.SetFrameAnchor(anchor)
end

function UI.CastBar.SetShowIcon(show)
    UI.CastBar.SetConfigShowIcon(show)
    UI.CastBar.SetIconVisible(show)
    UI.CastBar.Refresh()
end

function UI.CastBar.SetShowSpellName(show)
    UI.CastBar.SetConfigShowSpellName(show)
    UI.CastBar.SetSpellNameVisible(show)
end

function UI.CastBar.SetShowCastTime(show)
    UI.CastBar.SetConfigShowCastTime(show)
    UI.CastBar.SetCastTimeVisible(show)
end

function UI.CastBar.SetTextFont(fontFace, fontSize, fontFlags)
    local config = UI.CastBar.GetConfig()
    local textConfig = config.text or {}
    textConfig.fontFace = fontFace
    textConfig.fontSize = fontSize
    textConfig.fontFlags = fontFlags
    UI.CastBar.SetFrameTextFont(fontFace, fontSize, fontFlags)
end

function UI.CastBar.SetTextColor(r, g, b, a)
    UI.CastBar.SetFrameTextColor(r, g, b, a)
end

function UI.CastBar.OnUnitSpellcastStart(unit, castID, spellID)
    if unit ~= "player" then
        return
    end

    if not UI.CastBar.IsEnabled() then
        return
    end

    local config = UI.CastBar.GetConfig()
    local visibilityMode = config.visibilityMode or "always"

    if visibilityMode ~= "onCast" and not Visibility.CheckMode(visibilityMode) then
        return
    end

    local name, _, texture, _, _, _, castID2, _, spellID2 = UnitCastingInfo(unit)
    local durationObject = type(UnitCastingDuration) == "function" and UnitCastingDuration(unit) or nil
    if not name then
        return
    end

    if not config.showSpellName and not config.showCastTime and not config.showIcon then
        return
    end

    clearCastEndTimer()
    isCasting = true
    UI.CastBar.StartCast(name, spellID2 or spellID, texture, durationObject, castID2 or castID, false)
end

function UI.CastBar.OnUnitSpellcastStop(unit, castID)
    if unit ~= "player" then
        return
    end

    if UI.CastBar.IsChanneling() then
        return
    end

    if UI.CastBar.StopCast(castID, false) then
        clearCastState()
    end
end

function UI.CastBar.OnUnitSpellcastSucceeded(unit, castID)
    if unit ~= "player" then
        return
    end

    if UI.CastBar.IsChanneling() then
        return
    end

    if UI.CastBar.StopCast(castID, false) then
        clearCastState()
    end
end

function UI.CastBar.OnUnitSpellcastInterrupted(unit, castID)
    if unit ~= "player" then
        return
    end

    if UI.CastBar.IsChanneling() then
        return
    end

    if UI.CastBar.StopCast(castID, true) then
        clearCastState()
    end
end

function UI.CastBar.OnUnitSpellcastFailed(unit, castID)
    if unit ~= "player" then
        return
    end

    if UI.CastBar.IsChanneling() then
        return
    end

    if UI.CastBar.StopCast(castID, true) then
        clearCastState()
    end
end

function UI.CastBar.OnUnitSpellcastChannelStart(unit, spellID)
    if unit ~= "player" then
        return
    end

    if not UI.CastBar.IsEnabled() then
        return
    end

    local config = UI.CastBar.GetConfig()
    local visibilityMode = config.visibilityMode or "always"

    if visibilityMode ~= "onCast" and not Visibility.CheckMode(visibilityMode) then
        return
    end

    local name, _, texture = UnitChannelInfo(unit)
    local durationObject = type(UnitChannelDuration) == "function" and UnitChannelDuration(unit) or nil
    if not name then
        return
    end

    if not config.showSpellName and not config.showCastTime and not config.showIcon then
        return
    end

    clearCastEndTimer()
    isCasting = true
    UI.CastBar.StartCast(name, spellID, texture, durationObject, nil, true)
end

function UI.CastBar.OnUnitSpellcastChannelStop(unit)
    if unit ~= "player" then
        return
    end

    UI.CastBar.StopChannel()
    clearCastState()
end

function UI.CastBar.OnUnitSpellcastChannelUpdate(unit)
    if unit ~= "player" then
        return
    end

    if not isCasting then
        return
    end

    if not UI.CastBar.IsEnabled() then
        return
    end

    local f = UI.CastBar.GetFrame()
    if not f then
        return
    end

    local name = UnitChannelInfo(unit)
    if not name then
        return
    end

    if UI.CastBar.UpdateDuration and type(UnitChannelDuration) == "function" then
        UI.CastBar.UpdateDuration(UnitChannelDuration(unit), true)
    end
end

internal.RefreshCastBar = UI.CastBar.Refresh
internal.RefreshCastBarLayout = UI.CastBar.RefreshLayout
internal.ApplyCastBarVisibility = UI.CastBar.ApplyVisibility
internal.InitCastBar = UI.CastBar.Init
internal.SyncCastBarMouseState = UI.CastBar.SyncCastBarMouseState

UI._internal = internal
KCDM.UI = UI
