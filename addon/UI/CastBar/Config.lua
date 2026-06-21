local UI = KCDM.Module("UI")
UI.CastBar = UI.CastBar or {}

local DEFAULTS = {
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

local function getDB()
    local db = KCDM.DB.Get()
    if not db then return nil end
    db.castBar = db.castBar or {}
    return db.castBar
end

local function getConfig()
    local config = getDB()
    if not config then return DEFAULTS end

    config.enabled = config.enabled or DEFAULTS.enabled
    config.width = config.width or DEFAULTS.width
    config.height = config.height or DEFAULTS.height
    config.matchAnchorWidth = config.matchAnchorWidth == true
    config.showIcon = config.showIcon ~= false
    config.showSpellName = config.showSpellName ~= false
    config.showCastTime = config.showCastTime ~= false
    config.backgroundColor = config.backgroundColor or DEFAULTS.backgroundColor
    config.barColor = config.barColor or DEFAULTS.barColor
    config.borderWidth = config.borderWidth ~= nil and config.borderWidth or DEFAULTS.borderWidth
    config.borderColor = config.borderColor or DEFAULTS.borderColor
    config.useClassColor = config.useClassColor == true
    config.visibilityMode = config.visibilityMode or DEFAULTS.visibilityMode
    config.texture = config.texture or DEFAULTS.texture
    config.anchor = config.anchor or DEFAULTS.anchor
    config.frameStrata = config.frameStrata or DEFAULTS.frameStrata
    config.text = type(config.text) == "table" and config.text or {}
    config.text.fontFace = config.text.fontFace or DEFAULTS.text.fontFace
    config.text.fontSize = config.text.fontSize or DEFAULTS.text.fontSize
    config.text.fontFlags = config.text.fontFlags or DEFAULTS.text.fontFlags
    config.text.scaleWithIcon = config.text.scaleWithIcon == true
    config.text.color = type(config.text.color) == "table" and config.text.color or DEFAULTS.text.color
    config.text.spellName = type(config.text.spellName) == "table" and config.text.spellName or {}
    config.text.spellName.point = config.text.spellName.point or DEFAULTS.text.spellName.point
    config.text.spellName.relativePoint = config.text.spellName.relativePoint or DEFAULTS.text.spellName.relativePoint
    config.text.spellName.offsetX = config.text.spellName.offsetX or DEFAULTS.text.spellName.offsetX
    config.text.spellName.offsetY = config.text.spellName.offsetY or DEFAULTS.text.spellName.offsetY
    config.text.castTime = type(config.text.castTime) == "table" and config.text.castTime or {}
    config.text.castTime.point = config.text.castTime.point or DEFAULTS.text.castTime.point
    config.text.castTime.relativePoint = config.text.castTime.relativePoint or DEFAULTS.text.castTime.relativePoint
    config.text.castTime.offsetX = config.text.castTime.offsetX or DEFAULTS.text.castTime.offsetX
    config.text.castTime.offsetY = config.text.castTime.offsetY or DEFAULTS.text.castTime.offsetY

    return config
end

local function isEnabled()
    local config = getConfig()
    return config.enabled == true
end

local function setEnabled(enabled)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.enabled = enabled
end

local function setSize(width, height)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.width = width
    db.castBar.height = height
end

local function setMatchAnchorWidth(match)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.matchAnchorWidth = match
end

local function setShowIcon(show)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.showIcon = show
end

local function setShowSpellName(show)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.showSpellName = show
end

local function setShowCastTime(show)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.showCastTime = show
end

local function setBackgroundColor(r, g, b, a)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.backgroundColor = { r, g, b, a or 0.8 }
end

local function setBarColor(r, g, b, a)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.barColor = { r, g, b, a or 1 }
end

local function setAnchor(anchor)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.anchor = anchor
end

local function setFrameStrata(strata)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.frameStrata = strata
end

local function setBorderWidth(width)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.borderWidth = width
end

local function setBorderColor(r, g, b, a)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.borderColor = { r, g, b, a or 1 }
end

local function setUseClassColor(use)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.useClassColor = use
end

local function setVisibilityMode(mode)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.visibilityMode = mode
end

local function setTexture(texture)
    local db = KCDM.DB.Get()
    if not db then return end
    db.castBar = db.castBar or {}
    db.castBar.texture = texture
end

function UI.CastBar.GetConfig()
    return getConfig()
end

function UI.CastBar.IsEnabled()
    return isEnabled()
end

function UI.CastBar.SetEnabled(enabled)
    setEnabled(enabled)
end

function UI.CastBar.SetConfigSize(width, height)
    setSize(width, height)
end

function UI.CastBar.SetMatchAnchorWidth(match)
    setMatchAnchorWidth(match)
end

function UI.CastBar.SetShowIcon(show)
    setShowIcon(show)
end

function UI.CastBar.SetShowSpellName(show)
    setShowSpellName(show)
end

function UI.CastBar.SetShowCastTime(show)
    setShowCastTime(show)
end

function UI.CastBar.SetConfigBackgroundColor(r, g, b, a)
    setBackgroundColor(r, g, b, a)
end

function UI.CastBar.SetConfigBarColor(r, g, b, a)
    setBarColor(r, g, b, a)
end

function UI.CastBar.SetConfigAnchor(anchor)
    setAnchor(anchor)
end

function UI.CastBar.SetConfigFrameStrata(strata)
    setFrameStrata(strata)
end

function UI.CastBar.SetConfigBorderWidth(width)
    setBorderWidth(width)
end

function UI.CastBar.SetConfigBorderColor(r, g, b, a)
    setBorderColor(r, g, b, a)
end

function UI.CastBar.SetConfigUseClassColor(use)
    setUseClassColor(use)
end

function UI.CastBar.SetConfigVisibilityMode(mode)
    setVisibilityMode(mode)
end

function UI.CastBar.SetConfigTexture(texture)
    setTexture(texture)
end
