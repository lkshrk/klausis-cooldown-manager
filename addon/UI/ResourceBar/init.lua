-- luacheck: globals UnitGetTotalAbsorbs
local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}
local internal = UI._internal or {}
local Visibility = KCDM.Visibility
local Utils = KCDM.Utils

local BAR_PRIMARY = "primary"
local BAR_SECONDARY = "secondary"
local BAR_HEALTH = "health"
local BAR_KEYS = { BAR_PRIMARY, BAR_SECONDARY, BAR_HEALTH }

local function shouldShowForBar(barType)
    if not UI.ResourceBar.IsEnabled(barType) then
        return false
    end

    local db = KCDM.DB.Get()
    if db and db.locked == false then
        return true
    end

    local config = UI.ResourceBar.GetConfig(barType)
    if not Visibility.CheckMode(config.visibilityMode) then
        return false
    end

    local isMounted, inVehicle = Visibility.IsMountedOrInVehicle()
    local globalConfig = db and db.config or {}
    if (isMounted and globalConfig.hideOnMount) or (inVehicle and globalConfig.hideInVehicle) then
        return false
    end

    local powerType = UI.ResourceBar.DetectPowerForBar and UI.ResourceBar.DetectPowerForBar(barType)
    if not powerType then
        return false
    end

    return true
end

function UI.ResourceBar.SyncResourceBarMouseState()
    local db = KCDM.DB.Get()
    local hasAnyEnabled = UI.ResourceBar.IsAnyEnabled and UI.ResourceBar.IsAnyEnabled() or false
    local enableMouse = hasAnyEnabled and not (db and db.locked == true)

    for _, barType in ipairs(BAR_KEYS) do
        if UI.ResourceBar.IsFrameCreatedForBar(barType) then
            local f = UI.ResourceBar.GetFrameForBar(barType)
            if type(f) == "table" then
                local isEnabled = UI.ResourceBar.IsEnabled(barType) == true
                UI.ResourceBar.SetFrameDragEnabledForBar(barType, isEnabled)
                Utils.SyncDraggableFrameMouseState(f, isEnabled and enableMouse)
            end
        end
    end

    return enableMouse
end

local function updatePowerValuesForBar(barType, textConfig)
    if not UI.ResourceBar.IsFrameCreatedForBar(barType) then
        return false
    end

    local powerType = UI.ResourceBar.DetectPowerForBar and UI.ResourceBar.DetectPowerForBar(barType)
    if not powerType then
        return false
    end

    local current, max = UI.ResourceBar.GetCurrentPowerValues(powerType)

    UI.ResourceBar.SetFramePowerValuesForBar(barType, current, max)

    if barType == BAR_HEALTH then
        local absorbs = type(UnitGetTotalAbsorbs) == "function" and UnitGetTotalAbsorbs("player") or nil
        if UI.ResourceBar.SetFrameAbsorbForBar then
            UI.ResourceBar.SetFrameAbsorbForBar(barType, current, max, absorbs)
        end

        if UI.ResourceBar.SetFrameLabelsForBar then
            UI.ResourceBar.SetFrameLabelsForBar(barType, current, max, powerType, textConfig, absorbs)
        elseif UI.ResourceBar.SetFrameLabelForBar then
            local mainFormat = type(textConfig) == "table"
                and type(textConfig.main) == "table"
                and textConfig.main.labelFormat
                or "currentMax"
            UI.ResourceBar.SetFrameLabelForBar(barType, current, max, mainFormat, powerType)
        end
    elseif UI.ResourceBar.ClearFrameAbsorbForBar then
        UI.ResourceBar.ClearFrameAbsorbForBar(barType)
    end

    if barType ~= BAR_HEALTH and UI.ResourceBar.SetFrameLabelsForBar then
        UI.ResourceBar.SetFrameLabelsForBar(barType, current, max, powerType, textConfig)
    elseif barType ~= BAR_HEALTH and UI.ResourceBar.SetFrameLabelForBar then
        local mainFormat = type(textConfig) == "table"
            and type(textConfig.main) == "table"
            and textConfig.main.labelFormat
            or "currentMax"
        UI.ResourceBar.SetFrameLabelForBar(barType, current, max, mainFormat, powerType)
    end

    return true
end

function UI.ResourceBar.Init()
    for _, barType in ipairs(BAR_KEYS) do
        UI.ResourceBar.GetFrameForBar(barType)
    end
    UI.ResourceBar.SyncResourceBarMouseState()
end

function UI.ResourceBar.RefreshLayout()
    local ready = {}

    for _, barType in ipairs(BAR_KEYS) do
        local config = UI.ResourceBar.GetConfig(barType)
        UI.ResourceBar.SetFrameAnchorForBar(barType, config.anchor)
        UI.ResourceBar.ApplyFrameAppearanceForBar(barType, config)
        ready[barType] = updatePowerValuesForBar(barType, config.text)
    end

    return ready
end

function UI.ResourceBar.ApplyVisibility(layoutReady)
    for _, barType in ipairs(BAR_KEYS) do
        local barLayoutReady = type(layoutReady) == "table" and layoutReady[barType] or layoutReady
        local db = KCDM.DB.Get()
        local forceVisible = db and db.locked == false

        if not UI.ResourceBar.IsEnabled(barType) then
            UI.ResourceBar.HideFrameForBar(barType)
        elseif not forceVisible and (not shouldShowForBar(barType) or barLayoutReady == false) then
            UI.ResourceBar.HideFrameForBar(barType)
        else
            local f = UI.ResourceBar.GetFrameForBar(barType)
            if f then
                f:SetAlpha(1)
                f:Show()
            end
        end
    end
end

function UI.ResourceBar.Refresh()
    UI.ResourceBar.SyncResourceBarMouseState()
    local layoutReady = UI.ResourceBar.RefreshLayout()
    UI.ResourceBar.ApplyVisibility(layoutReady)
end

function UI.ResourceBar.Update()
    UI.ResourceBar.Refresh()
end

function UI.ResourceBar.Show()
    UI.ResourceBar.Refresh()
end

function UI.ResourceBar.Hide()
    for _, barType in ipairs(BAR_KEYS) do
        UI.ResourceBar.HideFrameForBar(barType)
    end
end

function UI.ResourceBar.EnableBar(barType, enabled)
    UI.ResourceBar.SetBarEnabled(barType, enabled)

    if enabled then
        UI.ResourceBar.Refresh()
    else
        UI.ResourceBar.HideFrameForBar(barType)
    end

    if KCDM.Events and KCDM.Events.RequestRefresh then
        KCDM.Events.RequestRefresh()
    end
end

function UI.ResourceBar.Enable(enabled)
    UI.ResourceBar.EnableBar(BAR_SECONDARY, enabled)
end

function UI.ResourceBar.SetSize(width, height)
    UI.ResourceBar.SetConfigSize(width, height, BAR_SECONDARY)
    UI.ResourceBar.SetFrameSizeForBar(BAR_SECONDARY, width, height)
end

function UI.ResourceBar.SetForegroundColor(r, g, b, a)
    UI.ResourceBar.SetConfigForegroundColor(r, g, b, a, BAR_SECONDARY)
    UI.ResourceBar.SetFrameForegroundColorForBar(BAR_SECONDARY, r, g, b, a)
end

function UI.ResourceBar.SetBackgroundColor(r, g, b, a)
    UI.ResourceBar.SetConfigBackgroundColor(r, g, b, a, BAR_SECONDARY)
    UI.ResourceBar.SetFrameBackgroundColorForBar(BAR_SECONDARY, r, g, b, a)
end

function UI.ResourceBar.SetAnchor(anchor)
    UI.ResourceBar.SetConfigAnchor(anchor, BAR_SECONDARY)
    UI.ResourceBar.SetFrameAnchorForBar(BAR_SECONDARY, anchor)
end

internal.RefreshResourceBar = UI.ResourceBar.Refresh
internal.RefreshResourceBarLayout = UI.ResourceBar.RefreshLayout
internal.ApplyResourceBarVisibility = UI.ResourceBar.ApplyVisibility
internal.InitResourceBar = UI.ResourceBar.Init
internal.SyncResourceBarMouseState = UI.ResourceBar.SyncResourceBarMouseState
