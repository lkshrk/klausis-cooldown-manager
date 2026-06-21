local UI = KCDM.Module("UI")
UI.Glow = UI.Glow or {}

local PROC_GLOW_COLORS = {
    pixel_default = { 0.95, 0.95, 0.95, 0.85 },
    pixel_blue = { 0.30, 0.50, 0.95, 0.85 },
    pixel_red = { 0.95, 0.30, 0.30, 0.85 },
    solid_border = { 0.95, 0.95, 0.95, 0.90 },
}

local AUTOCAST_GLOW_COLORS = {
    autocast_default = { 0.95, 0.95, 0.32, 1.00 },
    autocast_blue = { 0.30, 0.50, 0.95, 1.00 },
    autocast_green = { 0.30, 0.95, 0.30, 1.00 },
}

local function getLibCustomGlow()
    local LibStub = rawget(_G, "LibStub")
    return LibStub and LibStub("LibCustomGlow-1.0", true)
end

function UI.Glow.ApplyProc(iconData, entry, procEffect)
    if type(entry) ~= "table" then
        return
    end

    local LibCustomGlow = getLibCustomGlow()
    if not LibCustomGlow then
        return
    end

    local frame = iconData.frame
    local currentState = frame._acdProcGlowState

    if procEffect == "none" then
        if currentState == true then
            LibCustomGlow.PixelGlow_Stop(frame, "procGlow")
            frame._acdProcGlowState = nil
        end
        return
    end

    local isGlowing = false
    if entry.type == "spell" and entry.id then
        isGlowing = KCDM.Events.IsSpellGlowing(entry.type, entry.id, entry.unit)
    end

    local currentEffect = frame._acdProcGlowEffect
    local effectChanged = currentEffect ~= procEffect

    if isGlowing and (currentState ~= true or effectChanged) then
        if currentState == true then
            LibCustomGlow.PixelGlow_Stop(frame, "procGlow")
        end

        local color = PROC_GLOW_COLORS[procEffect] or PROC_GLOW_COLORS.pixel_default

        if procEffect == "solid_border" then
            LibCustomGlow.PixelGlow_Start(frame, color, 1, 0, nil, 2, 0, 0, false, "procGlow")
        else
            LibCustomGlow.PixelGlow_Start(frame, color, 8, 0.25, nil, 2, 0, 0, false, "procGlow")
        end

        frame._acdProcGlowState = true
        frame._acdProcGlowEffect = procEffect
    elseif not isGlowing and currentState == true then
        LibCustomGlow.PixelGlow_Stop(frame, "procGlow")
        frame._acdProcGlowState = nil
        frame._acdProcGlowEffect = nil
    end
end

function UI.Glow.ApplyAutocast(iconData, entry, autocastEffect)
    local LibCustomGlow = getLibCustomGlow()
    if not LibCustomGlow then
        return
    end

    local allowed, enabled = entry:GetAutocastStatus()
    local frame = iconData.frame
    local currentState = frame._acdAutocastState

    if autocastEffect == "none" then
        if currentState == true then
            LibCustomGlow.AutoCastGlow_Stop(frame, "autocastGlow")
            frame._acdAutocastState = nil
        end
        return
    end

    if entry.unit == "pet" and (allowed == nil or enabled == nil) then
        return
    end

    local currentEffect = frame._acdAutocastEffect
    local effectChanged = currentEffect ~= autocastEffect

    if allowed and enabled and (currentState ~= true or effectChanged) then
        if currentState == true then
            LibCustomGlow.AutoCastGlow_Stop(frame, "autocastGlow")
        end

        local color = AUTOCAST_GLOW_COLORS[autocastEffect] or AUTOCAST_GLOW_COLORS.autocast_default
        LibCustomGlow.AutoCastGlow_Start(frame, color, 4, 0.12, 1.5, 0, 0, "autocastGlow")

        frame._acdAutocastState = true
        frame._acdAutocastEffect = autocastEffect
    elseif (not allowed or not enabled) and currentState == true then
        LibCustomGlow.AutoCastGlow_Stop(frame, "autocastGlow")
        frame._acdAutocastState = nil
        frame._acdAutocastEffect = nil
    end
end

function UI.Glow.StopAll(frame)
    if type(frame) ~= "table" then
        return
    end

    local LibCustomGlow = getLibCustomGlow()
    if not LibCustomGlow then
        return
    end

    LibCustomGlow.PixelGlow_Stop(frame, "procGlow")
    LibCustomGlow.AutoCastGlow_Stop(frame, "autocastGlow")

    frame._acdProcGlowState = nil
    frame._acdAutocastState = nil
    frame._acdProcGlowEffect = nil
    frame._acdAutocastEffect = nil
end

function UI.Glow.Cleanup(iconData)
    if type(iconData) ~= "table" or type(iconData.frame) ~= "table" then
        return
    end

    UI.Glow.StopAll(iconData.frame)
end

KCDM.UI = UI
