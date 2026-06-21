local Events = KCDM.Events
Events.Handlers = Events.Handlers or {}

local CAST_EVENTS = {
    UNIT_SPELLCAST_START = true,
    UNIT_SPELLCAST_SENT = true,
    UNIT_SPELLCAST_STOP = true,
    UNIT_SPELLCAST_SUCCEEDED = true,
    UNIT_SPELLCAST_INTERRUPTED = true,
    UNIT_SPELLCAST_FAILED = true,
    UNIT_SPELLCAST_CHANNEL_START = true,
    UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_SPELLCAST_CHANNEL_UPDATE = true,
}

local COOLDOWN_EVENTS = {
    SPELL_UPDATE_COOLDOWN = true,
    ACTIONBAR_UPDATE_COOLDOWN = true,
    SPELL_UPDATE_CHARGES = true,
    SPELL_DATA_LOAD_RESULT = true,
    SPELLS_CHANGED = true,
    BAG_UPDATE_COOLDOWN = true,
    ITEM_DATA_LOAD_RESULT = true,
    BAG_UPDATE = true,
    PLAYER_EQUIPMENT_CHANGED = true,
    UNIT_PET = true,
    PET_BAR_UPDATE = true,
}

local PLAYER_EVENTS = {
    ACTIVE_TALENT_GROUP_CHANGED = true,
    PLAYER_TALENT_UPDATE = true,
    TRAIT_CONFIG_UPDATED = true,
    TRAIT_CONFIG_CREATED = true,
    PLAYER_SPECIALIZATION_CHANGED = true,
    ACTIVE_PLAYER_SPECIALIZATION_CHANGED = true,
    PLAYER_PVP_TALENT_UPDATE = true,
}

local CAST_EVENT_HANDLERS = {
    UNIT_SPELLCAST_START = "OnUnitSpellcastStart",
    UNIT_SPELLCAST_STOP = "OnUnitSpellcastStop",
    UNIT_SPELLCAST_SUCCEEDED = "OnUnitSpellcastSucceeded",
    UNIT_SPELLCAST_INTERRUPTED = "OnUnitSpellcastInterrupted",
    UNIT_SPELLCAST_FAILED = "OnUnitSpellcastFailed",
    UNIT_SPELLCAST_CHANNEL_START = "OnUnitSpellcastChannelStart",
    UNIT_SPELLCAST_CHANNEL_STOP = "OnUnitSpellcastChannelStop",
    UNIT_SPELLCAST_CHANNEL_UPDATE = "OnUnitSpellcastChannelUpdate",
}

local select = select

local function handleCastEvent(eventName, ...)
    local unit = select(1, ...)

    if unit ~= "player" then
        return
    end

    local resourceBar = KCDM.UI.ResourceBar
    local resourceBarEnabled = false
    if resourceBar then
        if resourceBar.IsAnyEnabled then
            resourceBarEnabled = resourceBar.IsAnyEnabled() == true
        elseif resourceBar.IsEnabled then
            resourceBarEnabled = resourceBar.IsEnabled() == true
        end
    end

    if resourceBarEnabled then
        local prediction = resourceBar.Prediction
        if prediction and prediction.OnEvent then
            prediction.OnEvent(eventName, ...)
        end
    end

    local castBar = KCDM.UI.CastBar
    if castBar then
        local handlerName = CAST_EVENT_HANDLERS[eventName]
        if handlerName and castBar[handlerName] then
            castBar[handlerName](...)
        end
    end
end

local function handleCooldownEvent(eventName, ...)
    local Cooldown = Events.Cooldown
    if not Cooldown then return end

    if Cooldown.OnSpellUpdate(eventName, ...) then
        return
    end

    if Cooldown.OnItemUpdate(eventName, ...) then
        return
    end
end

function Events.OnEvent(_, eventName, ...)
    if eventName == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
        local spellID = ...
        Events.Player.SetGlowState(spellID, true)
        return
    end

    if eventName == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        local spellID = ...
        Events.Player.SetGlowState(spellID, false)
        return
    end

    if eventName == "PLAYER_REGEN_ENABLED" then
        Events.Player.OnCombatEnded()
    end

    -- Reload-during-combat / world load: native UNIT_AURA isFullUpdate timing
    -- relative to PLAYER_LOGIN handler registration is fragile. Drive an
    -- explicit secret-safe filter-string requery so DoTs already on the
    -- target before /reload re-populate without waiting for an addedAura.
    if eventName == "PLAYER_ENTERING_WORLD" then
        if KCDM.AuraEventHandler
            and type(KCDM.AuraEventHandler.RequeryAllTrackedUnits) == "function" then
            KCDM.AuraEventHandler.RequeryAllTrackedUnits()
        end
        Events.Player.ScanGlowState()
        Events.RequestRefresh()
        return
    end

    if eventName == "UNIT_PET" then
        Events.Player.OnPetChanged()
        return
    end

    if PLAYER_EVENTS[eventName] then
        if eventName == "PLAYER_SPECIALIZATION_CHANGED" then
            Events.Player.OnSpecializationChanged(...)
        else
            Events.Player.OnTalentChanged()
        end
    end

    if eventName == "LEARNED_SPELL_IN_SKILL_LINE" then
        local spellID = ...
        if type(spellID) == "number" then
            local spellIndex = KCDM.SpellIndex:Instance()
            if spellIndex and spellIndex.OnSpellLearned then
                spellIndex:OnSpellLearned(spellID)
            end
        end
        return
    end

    if eventName == "UNIT_ENTERED_VEHICLE" or eventName == "UNIT_EXITED_VEHICLE" then
        local unit = ...
        if unit == "player" then
            Events.RequestRefresh()
        end
        return
    end

    if eventName == "PLAYER_REGEN_DISABLED"
        or eventName == "PLAYER_REGEN_ENABLED"
        or eventName == "PLAYER_MOUNT_DISPLAY_CHANGED" then
        Events.RequestRefresh()
        return
    end

    if eventName == "PLAYER_TARGET_CHANGED" then
        if KCDM.AuraEventHandler
            and type(KCDM.AuraEventHandler.OnTargetChanged) == "function" then
            KCDM.AuraEventHandler.OnTargetChanged()
        end
        Events.RequestRefresh()
        return
    end

    if eventName == "PLAYER_FOCUS_CHANGED" then
        Events.RequestRefresh()
        return
    end

    if eventName == "NAME_PLATE_UNIT_ADDED" then
        local unit = ...
        if KCDM.AuraEventHandler
            and type(KCDM.AuraEventHandler.OnNamePlateAdded) == "function" then
            KCDM.AuraEventHandler.OnNamePlateAdded(unit)
        end
        Events.RequestRefresh()
        return
    end

    if eventName == "NAME_PLATE_UNIT_REMOVED" then
        local unit = ...
        if KCDM.AuraEventHandler
            and type(KCDM.AuraEventHandler.OnNamePlateRemoved) == "function" then
            KCDM.AuraEventHandler.OnNamePlateRemoved(unit)
        end
        Events.RequestRefresh()
        return
    end

    if eventName == "UNIT_AURA" then
        local unit, updateInfo = ...
        -- Discovery pass: establish castSpellId→auraSpellId mappings from pendingCasts.
        -- Must run before AuraEventHandler so reverse-lookups are available when applying.
        KCDM.AuraMapping.OnUnitAura(unit, updateInfo)
        -- AuraEventHandler updates AuraCache and calls RequestRefresh internally.
        KCDM.AuraEventHandler.OnUnitAura(unit, updateInfo)
        return
    end

    if eventName == "UNIT_POWER_UPDATE" or eventName == "UNIT_MAXPOWER" or eventName == "RUNE_POWER_UPDATE"
        or eventName == "UNIT_HEALTH" or eventName == "UNIT_MAXHEALTH" or eventName == "UNIT_HEAL_PREDICTION"
        or eventName == "UNIT_ABSORB_AMOUNT_CHANGED"
    then
        local unit = ...
        if unit == "player" then
            local resourceBar = KCDM.UI and KCDM.UI.ResourceBar
            local prediction = resourceBar and resourceBar.Prediction
            if prediction and prediction.OnEvent and (
                eventName == "UNIT_POWER_UPDATE"
                or eventName == "UNIT_HEALTH"
                or eventName == "UNIT_MAXHEALTH"
                or eventName == "UNIT_HEAL_PREDICTION"
                or eventName == "UNIT_ABSORB_AMOUNT_CHANGED"
            ) then
                prediction.OnEvent(eventName, ...)
            end
            Events.RequestRefresh()
        end
        return
    end

    if CAST_EVENTS[eventName] then
        if eventName == "UNIT_SPELLCAST_SENT" then
            local sentUnit = select(1, ...)
            local sentSpellID = select(4, ...)
            if sentUnit == "player"
                and KCDM.AuraEventHandler
                and type(KCDM.AuraEventHandler.OnSpellCastSent) == "function" then
                KCDM.AuraEventHandler.OnSpellCastSent(sentSpellID)
            end
            return
        end
        -- AuraMapping gets UNIT_SPELLCAST_SUCCEEDED first to track pending casts
        if eventName == "UNIT_SPELLCAST_SUCCEEDED" then
            local unit = select(1, ...)
            local castGUID = select(2, ...)
            local castSpellID = select(3, ...)
            if KCDM.AuraMapping and type(KCDM.AuraMapping.OnSpellCastSucceeded) == "function" then
                KCDM.AuraMapping.OnSpellCastSucceeded(unit, castGUID, castSpellID)
            end
            if unit == "player" and KCDM.CDMBridge then
                if type(castSpellID) == "number" then
                    KCDM.CDMBridge.SetCastPending(castSpellID)
                end
            end
        end
        handleCastEvent(eventName, ...)
        return
    end

    if COOLDOWN_EVENTS[eventName] then
        handleCooldownEvent(eventName, ...)
    end

    Events.RequestRefresh()
end

function Events.UpdateAllEntries()
    if Events.Cooldown then
        Events.Cooldown.UpdateAll()
    end
end

Events._onBucketEvent = handleCooldownEvent

local function updatePeriodicTracking()
    local profile = KCDM.DB.Get()
    if not profile or not profile.config or not profile.config.periodicTracking then
        return
    end

    local dataStore = KCDM.DataStore
    if not dataStore then return end

    for _, item in ipairs(profile.config.periodicTracking) do
        if item.type and item.id then
            local key = KCDM.Entry.ComposeKey(item.type, item.id, item.unit)
            local entry = dataStore.Get(key)
            if entry then
                local api = KCDM.ApiService
                if item.type == "spell" then
                    local result = api.GetSpellCooldown(item.id)
                    if result and result.ok then
            local timing = result.cooldownTiming or result
            entry:UpdateCooldown(timing.startTime, timing.duration, timing.modRate or 1)
                        if result.charges then
                            entry:UpdateCharges(result.charges.current)
                        else
                            entry:UpdateCharges(api.GetSpellCharges(item.id))
                        end
                    end
                elseif item.type == "item" then
                    local result = KCDM.Query.GetItemCooldown(item.id)
                    if result and result.ok then
                local timing = result.cooldownTiming or result.auraTiming or result
                entry:UpdateCooldown(timing.startTime, timing.duration, timing.modRate or 1)
                        if result.charges then
                            entry:UpdateCharges(result.charges.current)
                        end
                    end
                end
            end
        end
    end

    Events.RequestRefresh()
end

Events._updatePeriodicTracking = updatePeriodicTracking

Events.IsSpellGlowing = function(...) return Events.Player.IsSpellGlowing(...) end
Events.SetGlowState = function(...) return Events.Player.SetGlowState(...) end

return Events.Handlers
