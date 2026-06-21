-- DB/init.lua — AceDB initialization, schema defaults, core accessors.
-- Group/entry operations: KCDM.DB.Groups (DB/Groups.lua)
-- Config accessors:       KCDM.DB.Config  (DB/Config.lua)

local DB = KCDM.Module("DB")

-- AceDB reference (set during Init)
local aceDB = nil

-- === SCHEMA DEFAULTS ===

local function getCurrentClassFile()
    local _, classFile = UnitClass("player")
    return classFile or "UNKNOWN"
end

function DB.GetCurrentClassFile()
    return getCurrentClassFile()
end

-- Expose for submodules
DB._getCurrentClassFile = getCurrentClassFile

local function createDefaultConfig()
    return {
        iconSize = 35,
        padding = 0,
        zoomedIcons = true,
        outOfRangeAlpha = 0.5,
        notOnTargetColor = { r = 1.0, g = 0.3, b = 0.3, a = 0.8 },
        fontFace = "Fonts\\FRIZQT__.TTF",
        fontSize = 14,
        fontOutline = "OUTLINE",
        periodicTracking = {},
        chargeTracking = {},
        misc = {
            procEffect = "pixel_default",
            autocastEffect = "autocast_default",
        },
        hideOnMount = false,
        hideInVehicle = false,
    }
end

local function createDefaultResourceBarText(mainLabelFormat)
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

local function createDefaultResourceBarConfig(enabled, mainLabelFormat, useClassColor)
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
        text = createDefaultResourceBarText(mainLabelFormat),
    }
    if useClassColor == true then
        config.foregroundColor = { 0.6, 0.2, 0.9, 1.0 }
    end
    return config
end

local function createDefaultCastBarConfig()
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
        visibilityMode = "onCast",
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

local function createDefaultProfile()
    local healthBar = createDefaultResourceBarConfig(false, "currentMax", false)
    healthBar.foregroundColor = { 0.85, 0.2, 0.2, 1.0 }
    healthBar.absorb = {
        mode = "disabled",
        texture = "Stripes",
        color = { r = 1, g = 1, b = 1, a = 0.7 },
        showAmount = false,
    }

    return {
        version = 20,
        locked = true,
        config = createDefaultConfig(),
        primaryResourceBar = createDefaultResourceBarConfig(false, "currentMax", false),
        secondaryResourceBar = createDefaultResourceBarConfig(false, nil, true),
        healthBar = healthBar,
        castBar = createDefaultCastBarConfig(),
        groups = {
            {
                name = "Main",
                visibilityMode = "always",
                anchor = {
                    point = "CENTER",
                    relativeTo = "UIParent",
                    relativePoint = "CENTER",
                    offsetX = 0,
                    offsetY = 0,
                },
                layout = {
                    growthDirection = "RIGHT",
                },
                classEntries = {}
            }
        },
        activeGroupIndex = 1,
        entryOptions = {},
        hideOffspecEntries = false,
    }
end

local function getAceDBDefaults()
    return {
        global = {
            specProfilesEnabled = false,
            specProfileMap = {},
            auraMapping = {},
        },
        profile = createDefaultProfile(),
    }
end

local ensureProfileShape

local function handleProfileChanged(_, _, newProfile)
    local profileName = newProfile
    if profileName == nil and type(aceDB) == "table" then
        local getCurrentProfile = aceDB["GetCurrentProfile"]
        if type(getCurrentProfile) == "function" then
            profileName = getCurrentProfile(aceDB)
        end
    end

    local profile = ensureProfileShape(aceDB and aceDB.profile)
    if type(KCDM.Profile.ValidateProfile) == "function" then
        KCDM.Profile.ValidateProfile(profile)
    end

    if KCDM.DataStore and type(KCDM.DataStore.Clear) == "function" then
        KCDM.DataStore.Clear()
    end
    if KCDM.DataStore and type(KCDM.DataStore.LoadFromDB) == "function" then
        KCDM.DataStore.LoadFromDB()
    end

    print(string.format("|cff00ff00KCDM:|r Loaded profile \"%s\"", profileName or "Default"))
    KCDM.Events.RequestRefresh()

    if KCDM.Config and type(KCDM.Config.RefreshConfigUI) == "function" then
        KCDM.Config.RefreshConfigUI()
    end
end

local function handleProfileDeleted(_, profileName)
    KCDM.Profile.OnProfileDeleted(profileName)
    handleProfileChanged()
end

local function registerProfileCallbacks()
    if type(aceDB) ~= "table" then
        return
    end

    local registerCallback = aceDB["RegisterCallback"]
    if type(registerCallback) ~= "function" then
        return
    end

    registerCallback(aceDB, "OnNewProfile", handleProfileChanged)
    registerCallback(aceDB, "OnProfileChanged", handleProfileChanged)
    registerCallback(aceDB, "OnProfileReset", handleProfileChanged)
    registerCallback(aceDB, "OnProfileDeleted", handleProfileDeleted)
end

ensureProfileShape = function(profile)
    if type(profile) ~= "table" then
        return profile
    end

    profile.config = profile.config or {}
    profile.groups = profile.groups or {}
    profile.activeGroupIndex = profile.activeGroupIndex or 1

    return profile
end

-- Default group structure — used by DB.Init and exposed as DB._createDefaultGroup for Groups.lua
local function createDefaultGroup(name)
    return {
        name = name or "Main",
        anchor = {
            point = "CENTER",
            relativeTo = "UIParent",
            relativePoint = "CENTER",
            offsetX = 0,
            offsetY = 0,
        },
        layout = {
            growthDirection = "RIGHT",
        },
        classEntries = {},
    }
end
DB._createDefaultGroup = createDefaultGroup

-- === INITIALIZATION ===

function DB.Init()
    local LibStub = _G.LibStub
    local AceDB = LibStub("AceDB-3.0", true)

    local hadExistingData = _G.KCDMDB ~= nil

    aceDB = AceDB:New("KCDMDB", getAceDBDefaults(), "Default")
    KCDM.db = aceDB

    local profile = ensureProfileShape(aceDB.profile)
    if not profile.groups or #profile.groups == 0 then
        profile.groups = { createDefaultGroup("Main") }
    end

    registerProfileCallbacks()

    DB.EnsureChargeTrackingConfig()

    return profile, hadExistingData
end

function DB.Get()
    if not aceDB then
        return DB.Init()
    end
    return ensureProfileShape(aceDB.profile)
end

function DB.GetAceDB()
    return aceDB
end

-- === MISC ===

function DB.EnsureChargeTrackingConfig()
    local db = DB.Get()
    if not db or type(db.config) ~= "table" then
        return
    end

    db.config.chargeTracking = type(db.config.chargeTracking) == "table" and db.config.chargeTracking or {}
end



KCDM.DB = DB
