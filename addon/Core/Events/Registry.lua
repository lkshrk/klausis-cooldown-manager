local Events = KCDM.Module("Events")

local LibStub = rawget(_G, "LibStub")
local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
local AceTimer = LibStub and LibStub("AceTimer-3.0", true)
local AceBucket = LibStub and LibStub("AceBucket-3.0", true)

local eventHost = KCDM._eventHost or {}
if AceEvent and type(eventHost.RegisterEvent) ~= "function" then
    AceEvent:Embed(eventHost)
end
if AceTimer and type(eventHost.ScheduleTimer) ~= "function" then
    AceTimer:Embed(eventHost)
end
if AceBucket and type(eventHost.RegisterBucketEvent) ~= "function" then
    AceBucket:Embed(eventHost)
end
KCDM._eventHost = eventHost
Events._eventHost = eventHost

local BUCKET_EVENTS = {
    "SPELL_UPDATE_COOLDOWN",
    "SPELL_UPDATE_CHARGES",
    "ACTIONBAR_UPDATE_COOLDOWN",
    "BAG_UPDATE_COOLDOWN",
    "PLAYER_EQUIPMENT_CHANGED",
    "UNIT_PET",
    "PET_BAR_UPDATE",
    "SPELLS_CHANGED",
    "ITEM_DATA_LOAD_RESULT",
    "SPELL_DATA_LOAD_RESULT",
    "BAG_UPDATE",
}

local DIRECT_EVENTS = {
    "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_ENABLED",
    "ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_TALENT_UPDATE",
    "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_PVP_TALENT_UPDATE",
    "TRAIT_CONFIG_UPDATED",
    "TRAIT_CONFIG_CREATED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED",
    "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_MOUNT_DISPLAY_CHANGED",
    "UNIT_ENTERED_VEHICLE",
    "UNIT_EXITED_VEHICLE",
    "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",
    "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
    "UNIT_AURA",
    "UNIT_POWER_UPDATE",
    "UNIT_MAXPOWER",
    "UNIT_HEALTH",
    "UNIT_MAXHEALTH",
    "UNIT_HEAL_PREDICTION",
    "UNIT_ABSORB_AMOUNT_CHANGED",
    "RUNE_POWER_UPDATE",
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_SENT",
    "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "LEARNED_SPELL_IN_SKILL_LINE",
}

local refreshQueued = false
local runtimeBucketHandles = {}
local runtimeEventsRegistered = false
local periodicTrackingTimer = nil
local PERIODIC_UPDATE_INTERVAL = 0.5

function Events.RegisterSpellIcon(spellID, iconData)
    return spellID, iconData
end

function Events.UnregisterSpellIcon(spellID)
    return spellID
end

local function clearRuntimeBuckets()
    if type(eventHost.UnregisterBucket) == "function" then
        for _, handle in ipairs(runtimeBucketHandles) do
            eventHost:UnregisterBucket(handle)
        end
    end
    runtimeBucketHandles = {}
end

local function runRefresh()
    refreshQueued = false
    local ui = KCDM.UI
    if type(ui) ~= "table" or type(ui.Refresh) ~= "function" then return end
    ui.Refresh()
end

local function scheduledRefresh()
    local ok = pcall(runRefresh)
    if not ok then
        refreshQueued = false
    end
end

function Events.RequestRefresh()
    if refreshQueued then return end
    refreshQueued = true

    if type(eventHost.ScheduleTimer) == "function" then
        local ok = pcall(eventHost.ScheduleTimer, eventHost, scheduledRefresh, 0)
        if ok then return end
    end

    local timerApi = rawget(_G, "C_Timer")
    if type(timerApi) == "table" and type(timerApi.After) == "function" then
        local ok = pcall(timerApi.After, 0, scheduledRefresh)
        if ok then return end
    end

    scheduledRefresh()
end

local function onBucketEvent(eventName, ...)
    local handler = Events._onBucketEvent
    if handler then
        handler(eventName, ...)
    end
    Events.RequestRefresh()
end

-- Register all direct events on the frame. This is the primary registration
-- path. AceEvent on a plain table registers but never fires callbacks.
local function registerFrameRuntimeEvents(frame)
    for _, event in ipairs(DIRECT_EVENTS) do
        frame:RegisterEvent(event)
    end
end

function Events.RegisterRuntimeEvents(frame)
    if runtimeEventsRegistered then
        return
    end

    -- Always register direct events on the frame — guaranteed to work.
    if type(frame) == "table" and type(frame.RegisterEvent) == "function" then
        registerFrameRuntimeEvents(frame)
    end

    -- Use AceBucket for bucketed events if available (0.05s aggregation)
    if type(eventHost.RegisterBucketEvent) == "function" then
        clearRuntimeBuckets()
        for _, eventName in ipairs(BUCKET_EVENTS) do
            local handle = eventHost:RegisterBucketEvent(eventName, 0.05, onBucketEvent)
            runtimeBucketHandles[#runtimeBucketHandles + 1] = handle
        end
    elseif type(frame) == "table" and type(frame.RegisterEvent) == "function" then
        -- No AceBucket: register bucket events on frame as direct events
        for _, event in ipairs(BUCKET_EVENTS) do
            frame:RegisterEvent(event)
        end
    end

    runtimeEventsRegistered = true
end

function Events.StartPeriodicTrackingUpdates()
    if periodicTrackingTimer then return end

    if AceTimer and type(eventHost.ScheduleRepeatingTimer) == "function" then
        periodicTrackingTimer = eventHost:ScheduleRepeatingTimer(function()
            local fn = Events._updatePeriodicTracking
            if fn then fn() end
        end, PERIODIC_UPDATE_INTERVAL)
    end
end

function Events.StopPeriodicTrackingUpdates()
    if not periodicTrackingTimer then return end

    if AceTimer and type(eventHost.CancelTimer) == "function" then
        eventHost:CancelTimer(periodicTrackingTimer)
        periodicTrackingTimer = nil
    end
end

KCDM.Events = Events
