-- Profile/Defaults.lua — Profile default schema factories.
-- Exposed as internal.Defaults for use by Validation.lua.

local internal = KCDM.Module("ProfileInternal")
local Defaults = internal.Defaults or {}

function Defaults.ResourceBarText(mainLabelFormat)
    local text = {
        main = {
            point = "CENTER",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = 0,
        },
        additional = {
            labelFormat = "none",
            point = "RIGHT",
            relativePoint = "RIGHT",
            offsetX = -6,
            offsetY = 0,
        },
    }
    if mainLabelFormat ~= nil then
        text.main.labelFormat = mainLabelFormat
    end
    return text
end

function Defaults.CastBar()
    return {
        enabled = false,
        width = 200,
        height = 30,
        matchAnchorWidth = false,
        showIcon = true,
        showSpellName = true,
        showCastTime = true,
        backgroundColor = { 0.1, 0.1, 0.1, 0.8 },
        barColor = { 0.6, 0.2, 0.9, 1.0 },
        borderWidth = 1,
        borderColor = { 0, 0, 0, 1 },
        useClassColor = true,
        visibilityMode = "always",
        texture = "Solid",
        anchor = {
            point = "CENTER",
            relativeTo = "UIParent",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = -100,
        },
        frameStrata = "MEDIUM",
        text = {
            fontFace = "Fonts\\FRIZQT__.TTF",
            fontSize = 12,
            fontFlags = "OUTLINE",
            scaleWithIcon = false,
            color = { r = 1, g = 1, b = 1, a = 1 },
            spellName = {
                point = "LEFT",
                relativePoint = "LEFT",
                offsetX = 5,
                offsetY = 0,
            },
            castTime = {
                point = "RIGHT",
                relativePoint = "RIGHT",
                offsetX = -5,
                offsetY = 0,
            },
        },
    }
end

function Defaults.ResourceBar(enabled, mainLabelFormat, useClassColor, foregroundColor, absorbConfig, options)
    options = type(options) == "table" and options or {}
    local config = {
        enabled = enabled == true,
        showPrediction = true,
        matchAnchorWidth = false,
        width = 200,
        height = 20,
        backgroundColor = { 0.1, 0.1, 0.1, 0.8 },
        borderWidth = 1,
        borderColor = { 0, 0, 0, 1 },
        useClassColor = useClassColor == true,
        visibilityMode = "always",
        texture = "Solid",
        anchor = {
            point = "CENTER",
            relativeTo = "UIParent",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = -50,
        },
        frameStrata = "MEDIUM",
        reverseFill = options.reverseFill == true,
        separators = {
            mode = options.separatorMode or "none",
            step = type(options.separatorStep) == "number" and options.separatorStep or 20,
            values = type(options.separatorValues) == "table" and options.separatorValues or {},
        },
        text = Defaults.ResourceBarText(mainLabelFormat),
    }
    if type(foregroundColor) == "table" then
        config.foregroundColor = foregroundColor
    elseif useClassColor == true then
        config.foregroundColor = { 0.6, 0.2, 0.9, 1.0 }
    end
    if type(absorbConfig) == "table" then
        config.absorb = absorbConfig
    end
    return config
end

internal.Defaults = Defaults
