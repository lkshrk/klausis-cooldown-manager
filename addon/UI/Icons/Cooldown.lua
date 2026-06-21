local UI = KCDM.Module("UI")
UI.PrimaryText = UI.PrimaryText or {}
local internal = UI._internal or {}
local Duration = KCDM.Duration
local primaryTextColorCurve = nil

local DEFAULT_SWIPE_COLOR = {
    r = 0,
    g = 0,
    b = 0,
    a = 0.8,
}

local DEFAULT_SWIPE_TEXTURE = nil
local AURA_SWIPE_TEXTURE = "Interface\\Buttons\\WHITE8X8"

local AURA_SWIPE_COLOR = {
    r = 0.88,
    g = 0.88,
    b = 0.88,
    a = 0.49,
}

local AURA_PRIMARY_TEXT_COLOR = {
    r = 1.0,
    g = 0.72,
    b = 0.22,
    a = 1.0,
}

local DEFAULT_PRIMARY_TEXT_COLOR = {
    r = 1,
    g = 1,
    b = 1,
    a = 1,
}

local function makeColor(r, g, b, a)
    if type(_G.CreateColor) == "function" then
        return _G.CreateColor(r, g, b, a)
    end

    return {
        r = r,
        g = g,
        b = b,
        a = a,
    }
end

local function normalizeColor(color)
    if type(color) ~= "table" then
        return
    end

    if type(color.GetRGBA) == "function" then
        local ok, r, g, b, a = pcall(color.GetRGBA, color)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            return { r = r, g = g, b = b, a = type(a) == "number" and a or 1 }
        end
    end

    if type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
        return {
            r = color.r,
            g = color.g,
            b = color.b,
            a = type(color.a) == "number" and color.a or 1,
        }
    end

    return
end

local function getPrimaryTextColorCurve()
    if primaryTextColorCurve ~= nil then
        return primaryTextColorCurve
    end

    local curveUtil = rawget(_G, "C_CurveUtil")
    if type(curveUtil) ~= "table" or type(curveUtil.CreateColorCurve) ~= "function" then
        primaryTextColorCurve = false
        return
    end

    local ok, curve = pcall(curveUtil.CreateColorCurve)
    if not ok or type(curve) ~= "table" then
        primaryTextColorCurve = false
        return
    end

    local curveType = _G.Enum and _G.Enum.LuaCurveType and _G.Enum.LuaCurveType.Linear or nil
    if curveType ~= nil and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, curveType)
    end

    if type(curve.AddPoint) ~= "function" then
        primaryTextColorCurve = false
        return
    end

    pcall(curve.AddPoint, curve, 0.0, makeColor(0.72, 0.05, 0.05, 1))
    pcall(curve.AddPoint, curve, 0.45, makeColor(0.92, 0.4, 0.08, 1))
    pcall(curve.AddPoint, curve, 1.0, makeColor(1.0, 0.9, 0.2, 1))

    primaryTextColorCurve = curve
    return curve
end

local function fetchPrimaryTextRegion(cooldown)
    if type(cooldown) ~= "table" or type(cooldown.GetRegions) ~= "function" then
        return
    end

    local results = { pcall(cooldown.GetRegions, cooldown) }
    if results[1] ~= true then
        return
    end

    for index = 2, #results do
        local region = results[index]
        if type(region) == "table" then
            if type(region.GetObjectType) == "function" then
                local okType, objType = pcall(region.GetObjectType, region)
                if okType and objType == "FontString" then
                    return region
                end
            end
        end
    end
    return
end

local function fetchPrimaryOverlay(iconData)
    if type(iconData) ~= "table" then
        return
    end

    local cooldown = iconData.cooldown
    if type(cooldown) == "table" then
        return fetchPrimaryTextRegion(cooldown)
    end

    return
end

-- === Font resolution ===

local function resolveFontOutline(value)
    if value == true then return "OUTLINE" end
    if value == false then return "" end
    if type(value) == "string" then return value end
    return "OUTLINE"
end

local function resolveFontFace(value)
    local Utils = KCDM.Utils
    if Utils and Utils.ResolveFontPath then
        return Utils.ResolveFontPath(value)
    end
    if type(value) == "string" and value ~= "" then
        return value
    end
    return "Fonts\\FRIZQT__.TTF"
end

-- === Text style resolution ===

local function resolveTextStyle(textConfig, globalConfig, defaults, iconSize, scaleFactor)
    local cfg = type(textConfig) == "table" and textConfig or {}
    local fallbackFace = resolveFontFace(type(globalConfig) == "table" and globalConfig.fontFace or nil)
    local fallbackSize = type(globalConfig) == "table" and globalConfig.fontSize or nil
    if type(fallbackSize) ~= "number" or fallbackSize <= 0 then
        fallbackSize = 14
    end
    local fallbackFlags = resolveFontOutline(type(globalConfig) == "table" and globalConfig.fontOutline or nil)

    local fontFace = type(cfg.fontFace) == "string" and cfg.fontFace ~= ""
        and resolveFontFace(cfg.fontFace) or fallbackFace
    local baseFontSize = type(cfg.fontSize) == "number" and cfg.fontSize > 0 and cfg.fontSize or fallbackSize
    local fontFlags
    if type(cfg.fontFlags) == "string" then
        fontFlags = cfg.fontFlags
    elseif type(cfg.fontFlags) == "boolean" then
        fontFlags = resolveFontOutline(cfg.fontFlags)
    else
        fontFlags = fallbackFlags
    end

    local fontSize = baseFontSize
    if cfg.scaleWithIcon and type(iconSize) == "number" and iconSize > 0 and type(scaleFactor) == "number" then
        fontSize = math.floor(iconSize * scaleFactor)
    end

    local color = cfg.color
    local r = type(color) == "table" and type(color.r) == "number" and color.r or 1
    local g = type(color) == "table" and type(color.g) == "number" and color.g or 1
    local b = type(color) == "table" and type(color.b) == "number" and color.b or 1
    local a = type(color) == "table" and type(color.a) == "number" and color.a or 1

    return {
        fontFace = fontFace,
        fontSize = fontSize,
        fontFlags = fontFlags,
        color = { r = r, g = g, b = b, a = a },
        point = type(cfg.point) == "string" and cfg.point or defaults.point,
        relativePoint = type(cfg.relativePoint) == "string" and cfg.relativePoint or defaults.relativePoint,
        offsetX = type(cfg.offsetX) == "number" and cfg.offsetX or defaults.offsetX,
        offsetY = type(cfg.offsetY) == "number" and cfg.offsetY or defaults.offsetY,
    }
end

function internal.ResolveGroupTextStyles(group, globalConfig, iconSize)
    local text = type(group) == "table" and type(group.text) == "table" and group.text or {}
    return {
        primaryText = resolveTextStyle(text.primaryText, globalConfig, {
            point = "CENTER",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = 0,
        }, iconSize, 0.5),
        altText = resolveTextStyle(text.altText, globalConfig, {
            point = "BOTTOMRIGHT",
            relativePoint = "BOTTOMRIGHT",
            offsetX = 0,
            offsetY = 0,
        }, iconSize, 1 / 3),
        buff = resolveTextStyle(text.buff, globalConfig, {
            point = "CENTER",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = 0,
        }, iconSize, 0.5),
    }
end

function internal.ApplyTextStyle(fontString, ownerFrame, style)
    if type(fontString) ~= "table" or type(style) ~= "table" then
        return
    end
    local Utils = KCDM.Utils
    if Utils and Utils.SafeSetFont then
        Utils.SafeSetFont(fontString, style.fontFace, style.fontSize, style.fontFlags)
    elseif type(fontString.SetFont) == "function" then
        fontString:SetFont(style.fontFace, style.fontSize, style.fontFlags)
    end
    if type(fontString.SetTextColor) == "function" then
        local color = style.color or {}
        fontString._kcdmBaseTextColor = {
            r = color.r or 1,
            g = color.g or 1,
            b = color.b or 1,
            a = color.a or 1,
        }
        fontString:SetTextColor(color.r or 1, color.g or 1, color.b or 1, color.a or 1)
    end
    if type(fontString.ClearAllPoints) == "function" then
        fontString:ClearAllPoints()
    end
    if type(fontString.SetPoint) == "function" then
        fontString:SetPoint(style.point, ownerFrame, style.relativePoint, style.offsetX, style.offsetY)
    end
end

internal.FetchPrimaryTextRegion = fetchPrimaryTextRegion

function UI.PrimaryText.SetText(iconData, parentFrame, style)
    local textRegion = fetchPrimaryOverlay(iconData)
    if textRegion then
        internal.ApplyTextStyle(textRegion, parentFrame, style)
    end
end
internal.SetPrimaryText = UI.PrimaryText.SetText
internal.ApplyPrimaryTextStyle = UI.PrimaryText.SetText

local function setupPrimaryText(cooldown)
    if type(cooldown) ~= "table" then
        return
    end

    if type(cooldown.SetCountdownAbbrevThreshold) == "function" then
        cooldown:SetCountdownAbbrevThreshold(59)
    end

    if type(cooldown.SetCountdownFont) == "function" then
        cooldown:SetCountdownFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    end
end

function UI.PrimaryText.Setup(cooldown)
    if type(cooldown) == "table" then
        setupPrimaryText(cooldown)
    end
end

local function getMaintenanceOverlay(iconData)
    if iconData._maintenanceOverlay then
        return iconData._maintenanceOverlay
    end
    local icon = iconData.icon
    if not icon then return nil end
    local parent = iconData.frame
    if not parent or type(parent.CreateTexture) ~= "function" then return nil end

    local overlay = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    overlay:SetAllPoints(icon)
    overlay:SetColorTexture(
        AURA_SWIPE_COLOR.r, AURA_SWIPE_COLOR.g,
        AURA_SWIPE_COLOR.b, AURA_SWIPE_COLOR.a)
    overlay:Hide()
    iconData._maintenanceOverlay = overlay
    return overlay
end

local function setMaintenanceOverlay(iconData, show)
    if show then
        local overlay = getMaintenanceOverlay(iconData)
        if overlay and type(overlay.Show) == "function" then
            overlay:Show()
        end
    else
        local overlay = iconData._maintenanceOverlay
        if overlay and type(overlay.Hide) == "function" then
            overlay:Hide()
        end
    end
end

local function showDurationObject(cooldown, durationObject)
    if type(cooldown) ~= "table" then
        return
    end

    -- clearIfZero=false: DurationObject may momentarily report IsZero() for
    -- secret-value auras during the first frame after application.
    -- DO NOT call Clear() before re-install. SetCooldownFromDurationObject
    -- cleanly replaces the widget's internal state. A pre-Clear() causes a
    -- one-frame swipe-reset that visually flickers as "flips back to old data".
    if durationObject then
        if type(cooldown.SetCooldownFromDurationObject) == "function" then
            pcall(cooldown.SetCooldownFromDurationObject, cooldown, durationObject, false)
            return
        end
    end

    if type(cooldown.Clear) == "function" then
        cooldown:Clear()
    end
end

local function setCooldownReverse(cooldown, isReverse)
    if type(cooldown) ~= "table" or type(cooldown.SetReverse) ~= "function" then
        return
    end

    cooldown:SetReverse(isReverse == true)
end

local function setCooldownSwipeColor(cooldown, color)
    if type(cooldown) ~= "table" or type(cooldown.SetSwipeColor) ~= "function" then
        return
    end

    local applied = color or DEFAULT_SWIPE_COLOR
    cooldown:SetSwipeColor(applied.r, applied.g, applied.b, applied.a)
end

local function setCooldownSwipeTexture(cooldown, texture, color)
    if type(cooldown) ~= "table" or type(cooldown.SetSwipeTexture) ~= "function" then
        return
    end

    local applied = color or DEFAULT_SWIPE_COLOR
    pcall(cooldown.SetSwipeTexture, cooldown, texture or "", applied.r, applied.g, applied.b, applied.a)
end

local function applyCooldownSwipeStyle(cooldown, texture, color)
    setCooldownSwipeTexture(cooldown, texture, color)
    setCooldownSwipeColor(cooldown, color)
end

local function applyPrimaryTextColor(iconData, durationObject, isAura)
    if type(iconData) ~= "table" then
        return
    end

    local textRegion = fetchPrimaryOverlay(iconData)
    if type(textRegion) ~= "table" or type(textRegion.SetTextColor) ~= "function" then
        return
    end

    local fallback = normalizeColor(textRegion._kcdmBaseTextColor) or DEFAULT_PRIMARY_TEXT_COLOR
    local applied = fallback

    if isAura == true then
        applied = AURA_PRIMARY_TEXT_COLOR
        textRegion:SetTextColor(applied.r, applied.g, applied.b, applied.a)
        return
    end

    if Duration.IsDurationObject(durationObject) then
        local curve = getPrimaryTextColorCurve()
        if curve and type(durationObject.EvaluateRemainingPercent) == "function" then
            local ok, evaluated = pcall(durationObject.EvaluateRemainingPercent, durationObject, curve)
            local normalized = ok and normalizeColor(evaluated) or nil
            if normalized then
                applied = normalized
            end
        end
    end

    textRegion:SetTextColor(applied.r, applied.g, applied.b, applied.a)
end

local function updatePrimaryTextVisibility(iconData)
    if type(iconData) ~= "table" then
        return
    end

    local textRegion = fetchPrimaryOverlay(iconData)
    if type(textRegion) ~= "table" then
        return
    end

    local entry = iconData._acdmentry or (iconData.frame and iconData.frame._acdmentry) or nil
    local shouldHide = type(entry) == "table"
        and entry.type == "item"
        and type(entry.ShouldShowCharges) == "function"
        and entry:ShouldShowCharges() == false

    if shouldHide then
        if type(textRegion.SetText) == "function" then
            textRegion:SetText("")
        end
        if type(textRegion.Hide) == "function" then
            textRegion:Hide()
        end
        return
    end

    if type(textRegion.Show) == "function" then
        textRegion:Show()
    end
end

function UI.PrimaryText.RefreshOverlay(iconData)
    if type(iconData) ~= "table" then
        return
    end
    local isAuraStyling = iconData._isAuraStyling or false
    applyPrimaryTextColor(iconData, nil, isAuraStyling)
end

-- Display gate: for non-maintenance spells, keep last aura result
-- so cooldown-type auras (Havoc) persist across target swap.
-- IMPORTANT: newResult may be the shared scratchAura table reused across all
-- entries in a single refresh pass. Storing a reference would let neighboring
-- entries read each other's stale data. Snapshot essential fields into a
-- per-iconData cache (allocated once, reused on subsequent updates).
local function gateDisplayResult(entry, newResult, iconData)
    local isNewAura = type(newResult) == "table"
        and newResult.ok == true
        and newResult.isAuraTiming == true

    if isNewAura then
        local cache = iconData._lastAuraResult
        if not cache then
            cache = {
                ok = true, isAura = true, isAuraTiming = true,
                isAuraStale = false, cooldownTiming = nil,
                auraTiming = {}, charges = nil,
            }
            iconData._lastAuraResult = cache
        end
        local at = newResult.auraTiming
        local cat = cache.auraTiming
        cat.duration = at and at.duration or nil
        cat.expirationTime = at and at.expirationTime or nil
        cat.applications = at and at.applications or nil
        cat.durationObject = at and at.durationObject or nil
        cat.auraInstanceID = at and at.auraInstanceID or nil
        cat.unit = at and at.unit or nil
        cache.charges = newResult.charges
        return newResult
    end

    if entry and not entry:IsMaintenance() and iconData._lastAuraResult then
        return iconData._lastAuraResult
    end

    iconData._lastAuraResult = nil
    return newResult
end

function UI.PrimaryText.Update(iconData, result)
    if type(iconData) ~= "table" then
        return
    end

    local cooldown = iconData.cooldown
    local entry = iconData._acdmentry

    result = gateDisplayResult(entry, result, iconData)

    local isAuraStyling = type(result) == "table"
        and result.ok == true
        and result.isAuraTiming == true

    if type(result) ~= "table" or result.ok ~= true then
        -- Check if this is a maintenance spell with missing aura → show full
        -- aura swipe overlay to signal "you should reapply this."
        -- result.ok is false here, so result has no aura timing — aura is gone.
        local isMissingMaintenance = entry and entry:IsMaintenance()

        local configSwipeColor = iconData._kcdmSwipeColor or DEFAULT_SWIPE_COLOR

        if isMissingMaintenance then
            showDurationObject(cooldown, nil)
            iconData._displayedInstanceID = nil
            iconData._displayedDurationObject = nil
            setCooldownReverse(cooldown, false)
            applyCooldownSwipeStyle(cooldown, DEFAULT_SWIPE_TEXTURE, configSwipeColor)
            setMaintenanceOverlay(iconData, true)
            applyPrimaryTextColor(iconData, nil, false)
            updatePrimaryTextVisibility(iconData)
            if iconData.unknown then iconData.unknown:Hide() end
        else
            showDurationObject(cooldown, nil)
            iconData._displayedInstanceID = nil
            iconData._displayedDurationObject = nil
            setCooldownReverse(cooldown, false)
            applyCooldownSwipeStyle(cooldown, DEFAULT_SWIPE_TEXTURE, configSwipeColor)
            setMaintenanceOverlay(iconData, false)
            applyPrimaryTextColor(iconData, nil, false)
            updatePrimaryTextVisibility(iconData)
            if iconData.unknown then iconData.unknown:Show() end
        end
        return
    end

    local durationObject
    local displayedInstanceID
    if isAuraStyling and type(result.auraTiming) == "table" then
        -- Aura active: DurationObject fetched on-demand via Entry:GetCooldown → AuraCache.
        -- C_UnitAuras.GetAuraDuration already produced it secret-safe.
        durationObject = result.auraTiming.durationObject
        displayedInstanceID = result.auraTiming.auraInstanceID
    elseif type(result.cooldownTiming) == "table" then
        -- Spell/item cooldown: DurationObject from GetSpellCooldown
        durationObject = result.cooldownTiming.durationObject
    end

    -- Maintenance overlay: show when maintenance spell has no active aura
    -- (cooldown running but aura missing → "reapply when ready").
    -- Hide when aura is active (isAuraStyling=true).
    local showMaintOverlay = not isAuraStyling
        and entry and entry:IsMaintenance()
    setMaintenanceOverlay(iconData, showMaintOverlay)

    setCooldownReverse(cooldown, isAuraStyling)
    applyCooldownSwipeStyle(
        cooldown,
        isAuraStyling and AURA_SWIPE_TEXTURE or DEFAULT_SWIPE_TEXTURE,
        isAuraStyling and AURA_SWIPE_COLOR or (iconData._kcdmSwipeColor or DEFAULT_SWIPE_COLOR)
    )
    iconData._isAuraStyling = isAuraStyling
    iconData._displayedInstanceID = displayedInstanceID
    iconData._displayedDurationObject = durationObject
    showDurationObject(cooldown, durationObject)
    applyPrimaryTextColor(iconData, durationObject, isAuraStyling)
    updatePrimaryTextVisibility(iconData)
    if iconData.unknown then iconData.unknown:Hide() end
end
internal.UpdatePrimaryText = UI.PrimaryText.Update
internal.ApplyPrimaryText = UI.PrimaryText.Update
internal.ReapplyPrimaryTextColor = UI.PrimaryText.RefreshOverlay

UI._internal = internal
KCDM.UI = UI
