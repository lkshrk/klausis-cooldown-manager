local Events = KCDM.Events
Events.Cooldown = Events.Cooldown or {}

local pooledUpdateTable = {}

local function getDataStore()
    return KCDM.DataStore
end

local function isPeriodicallyTracked(entryType, id, unit)
    local profile = KCDM.DB.Get()
    if not profile or not profile.config or not profile.config.periodicTracking then
        return false
    end
    for _, item in ipairs(profile.config.periodicTracking) do
        if item.type == entryType and item.id == id and (item.unit or "player") == (unit or "player") then
            return true
        end
    end
    return false
end

function Events.Cooldown.UpdateEntries(entryType, idsTable, unitFilter)
    local dataStore = getDataStore()
    if not dataStore then
        return
    end

    local entriesToUpdate = pooledUpdateTable
    for key in pairs(entriesToUpdate) do
        entriesToUpdate[key] = nil
    end

    if type(idsTable) == "table" then
        for id in pairs(idsTable) do
            local indexedEntries = dataStore.GetEntriesBySpellID(id)
            for key, entry in pairs(indexedEntries) do
                if type(entry) == "table" and entry.type == entryType then
                    local matchesUnit = not unitFilter or entry.unit == unitFilter
                    if matchesUnit then
                        entriesToUpdate[key] = entry
                    end
                end
            end
        end

        -- Reverse chargeTracking propagation: a target's SPELL_UPDATE_CHARGES
        -- fires only for the target's spellID, but the source icon displays
        -- the target's count via Entry:GetCharges() → ResolveChargeTrackingKey.
        -- Without this scan, source.self.charges stays stale after the target
        -- burns a charge (or never gets populated if source has no own charges).
        local db = KCDM.DB and KCDM.DB.Get and KCDM.DB.Get()
        local chargeTracking = db and db.config and db.config.chargeTracking
        if type(chargeTracking) == "table" then
            local Entry = KCDM.Entry
            for sourceKey, targetKey in pairs(chargeTracking) do
                local targetType, targetID = Entry.Parse(targetKey)
                if targetType == entryType and targetID and idsTable[targetID] then
                    local sourceType = Entry.Parse(sourceKey)
                    if sourceType == entryType and not entriesToUpdate[sourceKey] then
                        local sourceEntry = dataStore.Get(sourceKey)
                        if type(sourceEntry) == "table" then
                            local matchesUnit = not unitFilter or sourceEntry.unit == unitFilter
                            if matchesUnit then
                                entriesToUpdate[sourceKey] = sourceEntry
                            end
                        end
                    end
                end
            end
        end
    else
        local typeEntries = dataStore.GetEntriesByType(entryType)
        for key, entry in pairs(typeEntries) do
            if type(entry) == "table" then
                local matchesUnit = not unitFilter or entry.unit == unitFilter
                if matchesUnit then
                    entriesToUpdate[key] = entry
                end
            end
        end
    end

    for _, entry in pairs(entriesToUpdate) do
        local id = entry.id

        if not isPeriodicallyTracked(entryType, id, entry.unit) then
            local result = entry:GetCooldown()
            if result and result.ok then
                local timing = result.cooldownTiming or result
                entry:UpdateCooldown(timing.startTime, timing.duration, timing.modRate or 1)
            end
            local charges = entry:GetCharges()
            entry:UpdateCharges(charges)
        end
    end
end

function Events.Cooldown.UpdateAll()
    Events.Cooldown.UpdateEntries("spell", nil)
    Events.Cooldown.UpdateEntries("item", nil)
end

function Events.Cooldown.OnSpellUpdate(eventName, batchedIds)
    if eventName == "SPELL_UPDATE_COOLDOWN"
        or eventName == "ACTIONBAR_UPDATE_COOLDOWN"
        or eventName == "SPELL_UPDATE_CHARGES"
        or eventName == "SPELL_DATA_LOAD_RESULT"
    then
        Events.Cooldown.UpdateEntries("spell", batchedIds)
        return true
    end

    if eventName == "SPELLS_CHANGED" then
        Events.Cooldown.UpdateEntries("spell", batchedIds)
        return true
    end

    return false
end

function Events.Cooldown.OnItemUpdate(eventName, batchedIds)
    if eventName == "BAG_UPDATE_COOLDOWN" then
        Events.Cooldown.UpdateEntries("item", nil)
        return true
    end

    if eventName == "ITEM_DATA_LOAD_RESULT" then
        Events.Cooldown.UpdateEntries("item", batchedIds)
        return true
    end

    if eventName == "BAG_UPDATE" or eventName == "PLAYER_EQUIPMENT_CHANGED" then
        Events.Cooldown.UpdateEntries("item", nil)
        local spellIndex = KCDM.SpellIndex:Instance()
        spellIndex.OnBagsChanged(spellIndex)
        return true
    end

    if eventName == "UNIT_PET" then
        Events.Cooldown.UpdateEntries("spell", nil, "pet")
        return true
    end

    if eventName == "PET_BAR_UPDATE" then
        Events.Cooldown.UpdateEntries("spell", nil, "pet")
        local spellIndex = KCDM.SpellIndex:Instance()
        spellIndex.OnPetChanged(spellIndex)
        return true
    end

    return false
end

return Events.Cooldown
