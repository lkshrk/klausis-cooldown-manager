local M = {}

local frame = require("tests.mocks.frame")
local c_spell = require("tests.mocks.c_spell")
local c_item = require("tests.mocks.c_item")
local c_container = require("tests.mocks.c_container")
local c_timer = require("tests.mocks.c_timer")
local c_spellbook = require("tests.mocks.c_spellbook")
local settings = require("tests.mocks.settings")
local globals = require("tests.mocks.globals")
local libsharedmedia = require("tests.mocks.libsharedmedia")
local c_duration_util = require("tests.mocks.c_duration_util")
local function setupCombat()
    rawset(_G, "InCombatLockdown", function()
        return false
    end)
end

local function setupTime(state)
    if state.currentTime == nil then
        state.currentTime = 0
    end
    rawset(_G, "GetTime", function()
        return state.currentTime
    end)
end

M.createdFrames = {}
M.createFrameCount = 0
M.currentTime = 0
M.spellCooldowns = {}
M.spellCharges = {}
M.spellNames = {}
M.spellTextures = {}
M.spellAutoCast = {}
M.itemCooldowns = {}
M.itemIcons = {}
M.itemCounts = {}
M.itemNames = {}
M.itemSpells = {}
M.containerBags = {}
M.inventoryItems = {}
M.numPetSpells = nil
M.petNameToken = nil
M.spellBookItems = {}
M.spellBookItemsByBank = {}
M.spellKnown = {}
M.baseSpellOverrides = {}
M.timerCalls = {}
M.timerRunCallbacksImmediately = false
M.auras = {}

function M.setTime(t)
    M.currentTime = t
end

function M.advanceTime(dt)
    M.currentTime = M.currentTime + dt
end

function M.setup()
    M.createdFrames = {}
    M.createFrameCount = 0
    M.currentTime = 0
    M.spellCooldowns = {}
    M.spellCharges = {}
    M.spellNames = {}
    M.spellTextures = {}
    M.spellAutoCast = {}
    M.itemCooldowns = {}
    M.itemIcons = {}
    M.itemCounts = {}
    M.itemNames = {}
    M.itemSpells = {}
    M.containerBags = {}
    M.inventoryItems = {}
    M.itemDefaultCooldown = nil
    M.spellDefaultCooldown = nil
    M.spellDefaultCharges = nil
    M.numPetSpells = nil
    M.petNameToken = nil
    M.spellBookItems = {}
    M.spellBookItemsByBank = {}
    M.spellKnown = {}
    M.baseSpellOverrides = {}
    M.timerCalls = {}
    M.timerRunCallbacksImmediately = false

    globals.setup(M)
    _G.classFile = "WARRIOR"
    frame.setup(M)
    c_spell.setup(M)
    c_item.setup(M)
    c_container.setup(M)
    c_timer.setup(M)
    c_spellbook.setup(M)
    settings.setup(M)
    setupCombat()
    setupTime(M)
    libsharedmedia.setup()
    c_duration_util.setup()
end

function M.reset()
    M.setup()
end

function M.teardown()
end

M.makeFrame = frame.makeFrame
M.makeSecretNumber = frame.makeSecretNumber
M.isSecretNumber = frame.isSecretNumber

-- Helper: Override C_UnitAuras API for testing
function M.override_aura_api(overrides)
    overrides = overrides or {}
    if overrides.getDataByInstanceID then
        rawset(_G.C_UnitAuras, "GetAuraDataByAuraInstanceID", overrides.getDataByInstanceID)
    end
    if overrides.getUnitAuraBySpellID then
        rawset(_G.C_UnitAuras, "GetUnitAuraBySpellID", overrides.getUnitAuraBySpellID)
    end
end

-- Helper: Setup UnitGUID mappings
function M.setup_unit_guid(guidMap)
    guidMap = guidMap or {}
    for unit, guid in pairs(guidMap) do
        _G.unitGuids[unit] = guid
    end
end

-- Helper: Override C_NamePlate for target → nameplate resolution
-- mapping = { target = "nameplate4" } means GetNamePlateForUnit("target")
-- returns a frame-like table with namePlateUnitToken = "nameplate4"
function M.override_nameplate(mapping)
    mapping = mapping or {}
    _G.C_NamePlate.GetNamePlateForUnit = function(unit)
        local npUnit = mapping[unit]
        if npUnit then
            return { namePlateUnitToken = npUnit }
        end
        return nil
    end
end

-- Helper: Set up aura scan data for GetAuraDataByIndex
-- unitAuras = { ["nameplate4"] = { [1] = auraData1, [2] = auraData2 }, ... }
-- GetAuraDataByIndex(unit, index, filter) returns unitAuras[unit][index] or nil
function M.override_aura_scan(unitAuras)
    unitAuras = unitAuras or {}
    _G.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
        local auras = unitAuras[unit]
        if not auras then return nil end
        return auras[index] or nil
    end
end

-- Helper: Set up GetAuraDuration mock returning a distinguishable sentinel
-- durations = { ["nameplate4"] = { [instanceID] = durationObj }, ... }
function M.override_aura_duration(durations)
    durations = durations or {}
    _G.C_UnitAuras.GetAuraDuration = function(unit, auraInstanceID)
        local unitDurs = durations[unit]
        if not unitDurs then return nil end
        return unitDurs[auraInstanceID] or nil
    end
end

-- Helper: Make a mock DurationObject (table with type marker)
function M.makeDurationObject(id)
    return { _mockDurationObject = true, _id = id or 0 }
end

M.setup()

return M
