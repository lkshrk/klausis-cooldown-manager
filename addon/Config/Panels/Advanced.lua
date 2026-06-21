local Config = KCDM.Module("Config")
local internal = Config._internal or {}
local Utils = KCDM.Utils

local function getChargeTracking()
    local db = internal.GetDB()
    db.config = db.config or {}
    db.config.chargeTracking = db.config.chargeTracking or {}
    return db.config.chargeTracking
end

-- Hide any autocomplete entry that is the current source, or that would
-- create a cycle when mapped as target for that source. Entries.WouldChargeTrackingCreateCycle
-- handles the full chain walk (A→B→A, A→B→C→A, etc.).
function internal.FilterChargeTargetResults(results)
    if type(results) ~= "table" then return results end
    local src = internal._selectedChargeSource
    if type(src) ~= "table" then return results end
    local sourceKey = KCDM.Entry.ComposeKey(src.type, src.id, src.unit)
    if type(sourceKey) ~= "string" then return results end

    local mappings = getChargeTracking()
    local filtered = {}
    for _, r in ipairs(results) do
        if type(r) == "table" and r.id and r.type then
            local rKey = KCDM.Entry.ComposeKey(r.type, r.id, r.unit)
            if rKey ~= sourceKey
                and not KCDM.Entry.WouldChargeTrackingCreateCycle(mappings, sourceKey, rKey)
            then
                filtered[#filtered + 1] = r
            end
        end
    end
    return filtered
end

-- Dropdown-filtered search for the target autocomplete: drops the source
-- spell and any entry that would form a cycle.
function internal.SearchChargeTargetCooldowns(searchText, limit)
    local results = KCDM.Autocomplete.searchCooldowns(searchText, limit)
    return internal.FilterChargeTargetResults(results)
end

local function parseEntryKey(entryKey)
    return KCDM.Entry.Parse(entryKey)
end

local function createEntryKey(entryType, id, unit)
    return KCDM.Entry.ComposeKey(entryType, id, unit)
end

local function getEntryName(entryType, entryID)
    if type(entryID) ~= "number" or entryID <= 0 then return "" end
    if entryType == "item" then
        local itemName = Utils.GetItemInfo(entryID)
        return itemName or string.format("item:%d", entryID)
    end
    local spellName = Utils.GetSpellInfo(entryID)
    return spellName or string.format("%s:%d", entryType or "spell", entryID)
end

local function buildChargeTrackingRow(args, sourceKey, source, target, index)
    local order = index * 10
    local key = "chargeTracking" .. index

    args[key .. "Row"] = {
        type = "description",
        name = "",
        order = order,
        width = "full",
        dialogControl = "KCDMRow",
        arg = {
            {
                type = "Label",
                width = 0.43,
                text = internal.FormatEntryLabel(source),
            },
            {
                type = "Label",
                width = 0.43,
                text = internal.FormatEntryLabel(target),
            },
            {
                type = "IconButton",
                width = 0.14,
                icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
                iconSize = 18,
                confirm = true,
                confirmText = internal.t("CONFIG_REMOVE_CHARGE_TRACKING_CONFIRM"),
                onClick = function()
                    getChargeTracking()[sourceKey] = nil
                    internal.RequestRefresh()
                    internal.RefreshConfigUI()
                end,
            },
        },
    }
end

local function getPeriodicTracking()
    local db = internal.GetDB()
    db.config = db.config or {}
    db.config.periodicTracking = db.config.periodicTracking or {}
    return db.config.periodicTracking
end

local function getAllTrackedCooldowns()
    local tempList = {}
    local db = internal.GetDB()

    local alreadyTracked = {}
    if db and db.config and db.config.periodicTracking then
        for _, item in ipairs(db.config.periodicTracking) do
            alreadyTracked[(item.unit or "player") .. ":" .. item.type .. ":" .. item.id] = true
        end
    end

    if db and db.groups then
        for index, _ in ipairs(db.groups) do
            local entries = KCDM.DB.Groups.GetEntries and KCDM.DB.Groups.GetEntries(index) or {}
            for _, entry in ipairs(entries) do
                if entry.type and entry.id then
                    local unit = entry.unit or "player"
                    local key = unit .. ":" .. entry.type .. ":" .. entry.id

                    if not alreadyTracked[key] then
                        local name = entry.name

                        if not name and type(Utils.GetSpellInfo) == "function" then
                            name = Utils.GetSpellInfo(entry.id)
                        end
                        if not name then
                            name = entry.type .. ":" .. entry.id
                        end

                        local icon = nil
                        if type(Utils.GetSpellIcon) == "function" then
                            icon = Utils.GetSpellIcon(entry.id)
                        end

                        table.insert(tempList, {
                            key = createEntryKey(entry.type, entry.id, unit),
                            name = name,
                            icon = icon,
                            displayType = entry.type,
                            id = entry.id,
                            unit = unit,
                        })
                    end
                end
            end
        end
    end

    -- Sort alphabetically by name
    table.sort(tempList, function(a, b) return a.name < b.name end)

    -- Build final entries with icons AND sorting array
    local entries = {}
    local sorting = {}
    for _, item in ipairs(tempList) do
        local iconTag = item.icon and ("|T" .. tostring(item.icon) .. ":14:14:0:0|t ") or ""
        entries[item.key] = iconTag .. item.name .. " |cff808080(" .. item.displayType .. ":" .. item.id .. ")|r"
        table.insert(sorting, item.key)
    end

    return entries, sorting
end

local function addPeriodicTracking(key)
    if type(key) ~= "string" then return end

    local entryType, idStr, unit = key:match("^([^:]+):([^:]+):([^:]+)$")
    if not entryType or not idStr then return end

    local id = tonumber(idStr)
    if not id then return end

    local pt = getPeriodicTracking()
    for _, item in ipairs(pt) do
        if item.type == entryType and item.id == id and (item.unit or "player") == (unit or "player") then
            return
        end
    end

    table.insert(pt, {type = entryType, id = id, unit = unit or "player"})
end

local function removePeriodicTracking(index)
    local pt = getPeriodicTracking()
    table.remove(pt, index)
end

local function buildPeriodicTrackingRow(args, entry, index)
    local order = index * 10
    local key = "periodic" .. index

    args[key .. "Row"] = {
        type = "description",
        name = "",
        order = order,
        width = "full",
        dialogControl = "KCDMRow",
        arg = {
            {
                type = "Label",
                width = 0.86,
                text = internal.FormatEntryLabel(entry),
            },
            {
                type = "IconButton",
                width = 0.14,
                icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
                iconSize = 18,
                confirm = true,
                confirmText = internal.t("CONFIG_REMOVE_PERIODIC_TRACKING_CONFIRM"),
                onClick = function()
                    removePeriodicTracking(index)
                    internal.RequestRefresh()
                    internal.RefreshConfigUI()
                end,
            },
        },
    }
end

function internal.BuildAdvancedArgs()
    internal._selectedChargeSource = nil
    internal._selectedChargeTarget = nil

    local chargeTracking = getChargeTracking()

    local merged = {}

    for sourceKey, targetKey in pairs(chargeTracking) do
        local sourceType, sourceID, sourceUnit = parseEntryKey(sourceKey)
        local targetType, targetID, targetUnit = parseEntryKey(targetKey)
        if sourceType and sourceID and targetType and targetID then
            local normalizedSource = createEntryKey(sourceType, sourceID, sourceUnit)
            local normalizedTarget = createEntryKey(targetType, targetID, targetUnit)
            merged[normalizedSource] = normalizedTarget
        end
    end

    local entries = {}
    for sourceKey, targetKey in pairs(merged) do
        local sourceType, sourceID, sourceUnit = parseEntryKey(sourceKey)
        local targetType, targetID, targetUnit = parseEntryKey(targetKey)
        if sourceType and sourceID and targetType and targetID then
            local isUserConfigured = chargeTracking[sourceKey] == targetKey
            if isUserConfigured then
                entries[#entries + 1] = {
                    sourceKey = sourceKey,
                    source = {
                        type = sourceType,
                        id = sourceID,
                        unit = sourceUnit,
                    },
                    target = {
                        key = targetKey,
                        type = targetType,
                        id = targetID,
                        unit = targetUnit,
                    },
                    name = getEntryName(sourceType, sourceID),
                }
            end
        end
    end
    table.sort(entries, function(a, b) return a.name < b.name end)

    local chargeTrackingListArgs = {}
    local count = 0

    for _, entry in ipairs(entries) do
        count = count + 1
        buildChargeTrackingRow(chargeTrackingListArgs, entry.sourceKey, entry.source, entry.target, count)
    end

    if count == 0 then
        chargeTrackingListArgs.noChargeTracking = {
            type = "description",
            name = "|cff808080" .. internal.t("CONFIG_CHARGE_TRACKING_EMPTY") .. "|r",
            order = 100,
            fontSize = "small",
        }
    end

    local periodicListArgs = {}
    local pt = getPeriodicTracking()
    local ptCount = 0

    for index, entry in ipairs(pt) do
        local displayName = nil

        local dsEntry = KCDM.DataStore.Get(KCDM.Entry.ComposeKey(entry.type, entry.id, entry.unit))
        if dsEntry and dsEntry.name then
            displayName = dsEntry.name
        end

        if not displayName and type(Utils.GetSpellInfo) == "function" then
            displayName = Utils.GetSpellInfo(entry.id)
        end

        entry.name = displayName or (entry.type .. ":" .. entry.id)
        entry._origIndex = index
        ptCount = ptCount + 1
    end

    table.sort(pt, function(a, b) return (a.name or "") < (b.name or "") end)

    for _, entry in ipairs(pt) do
        buildPeriodicTrackingRow(periodicListArgs, entry, entry._origIndex)
    end

    if ptCount == 0 then
        periodicListArgs.noTracking = {
            type = "description",
            name = "|cff808080" .. internal.t("CONFIG_PERIODIC_TRACKING_EMPTY") .. "|r",
            order = 100,
            fontSize = "small",
        }
    end

    local args = {
        chargeTrackingGroup = {
            type = "group",
            name = internal.t("CONFIG_CHARGE_TRACKING_GROUP"),
            order = 0,
            inline = true,
            args = {
                intro = {
                    type = "description",
                    name = internal.t("CONFIG_CHARGE_TRACKING_DESC"),
                    order = 0,
                    fontSize = "medium",
                },
                addChargeRow = {
                    type = "description",
                    name = "",
                    dialogControl = "KCDMRow",
                    order = 1,
                    width = "full",
                    arg = {
                        {
                            type = "Widget",
                            widgetType = internal.AUTOCOMPLETE_CHARGE_SOURCE_CONTROL_TYPE,
                            width = 0.40,
                        },
                        {
                            type = "Widget",
                            widgetType = internal.AUTOCOMPLETE_CHARGE_TARGET_CONTROL_TYPE,
                            width = 0.40,
                        },
                        {
                            type = "Button",
                            width = 0.20,
                            alignY = "bottom",
                            text = internal.t("CONFIG_ADD_BTN"),
                            onClick = function()
                                local sourceSelection = internal._selectedChargeSource
                                local targetSelection = internal._selectedChargeTarget
                                if type(sourceSelection) ~= "table" or type(targetSelection) ~= "table" then
                                    return
                                end

                                local sourceKey = createEntryKey(
                                    sourceSelection.type,
                                    sourceSelection.id,
                                    sourceSelection.unit
                                )
                                local targetKey = createEntryKey(
                                    targetSelection.type,
                                    targetSelection.id,
                                    targetSelection.unit
                                )
                                if not sourceKey or not targetKey then
                                    return
                                end

                                local chargeMap = getChargeTracking()
                                if sourceKey == targetKey then
                                    Utils.ShowFeedback(
                                        internal.t("CONFIG_CHARGE_TRACKING_SELF_ERROR"),
                                        true
                                    )
                                    return
                                end
                                if KCDM.Entry.WouldChargeTrackingCreateCycle(chargeMap, sourceKey, targetKey) then
                                    Utils.ShowFeedback(
                                        internal.t("CONFIG_CHARGE_TRACKING_CYCLE_ERROR"),
                                        true
                                    )
                                    return
                                end

                                chargeMap[sourceKey] = targetKey
                                internal._selectedChargeSource = nil
                                internal._selectedChargeTarget = nil
                                internal.RequestRefresh()
                                internal.RefreshConfigUI()
                            end,
                        },
                    },
                },
                addProcBtn = {
                    type = "execute",
                    name = internal.t("CONFIG_ADD_BTN"),
                    hidden = true,
                    func = function()
                        local sourceSelection = internal._selectedChargeSource
                        local targetSelection = internal._selectedChargeTarget
                        if type(sourceSelection) ~= "table" or type(targetSelection) ~= "table" then
                            return
                        end

                        local sourceKey = createEntryKey(sourceSelection.type, sourceSelection.id, sourceSelection.unit)
                        local targetKey = createEntryKey(targetSelection.type, targetSelection.id, targetSelection.unit)
                        if not sourceKey or not targetKey then
                            return
                        end

                        local chargeMap = getChargeTracking()
                        if sourceKey == targetKey then
                            Utils.ShowFeedback(internal.t("CONFIG_CHARGE_TRACKING_SELF_ERROR"), true)
                            return
                        end
                        if KCDM.Entry.WouldChargeTrackingCreateCycle(chargeMap, sourceKey, targetKey) then
                            Utils.ShowFeedback(internal.t("CONFIG_CHARGE_TRACKING_CYCLE_ERROR"), true)
                            return
                        end

                        chargeMap[sourceKey] = targetKey
                        internal._selectedChargeSource = nil
                        internal._selectedChargeTarget = nil
                        internal.RequestRefresh()
                        internal.RefreshConfigUI()
                    end,
                },
                listGroup = {
                    type = "group",
                    name = internal.t("CONFIG_CHARGE_TRACKING_BOX_TITLE"),
                    order = 10,
                    inline = true,
                    args = chargeTrackingListArgs,
                },
            },
        },
        periodicTrackingGroup = {
            type = "group",
            name = internal.t("CONFIG_PERIODIC_TRACKING_GROUP"),
            order = 100,
            inline = true,
            args = {
                intro = {
                    type = "description",
                    name = internal.t("CONFIG_PERIODIC_TRACKING_DESC"),
                    order = 0,
                    fontSize = "medium",
                },
                periodicAddRow = {
                    type = "description",
                    name = "",
                    dialogControl = "KCDMRow",
                    order = 1,
                    width = "full",
                    arg = {
                        {
                            type = "Dropdown",
                            width = 0.80,
                            alignY = "bottom",
                            label = internal.t("CONFIG_PERIODIC_TRACKING_LABEL"),
                            values = function()
                                local trackedEntries = getAllTrackedCooldowns()
                                return trackedEntries
                            end,
                            sorting = function()
                                local _, sorting = getAllTrackedCooldowns()
                                return sorting
                            end,
                            get = function()
                                return internal._selectedPeriodicCooldown
                            end,
                            set = function(value)
                                internal._selectedPeriodicCooldown = value
                            end,
                        },
                        {
                            type = "Button",
                            width = 0.20,
                            alignY = "bottom",
                            text = internal.t("CONFIG_ADD_BTN"),
                            onClick = function()
                                if internal._selectedPeriodicCooldown then
                                    addPeriodicTracking(internal._selectedPeriodicCooldown)
                                    internal._selectedPeriodicCooldown = nil
                                    internal.RequestRefresh()
                                    internal.RefreshConfigUI()
                                end
                            end,
                        },
                    },
                },
                listGroup = {
                    type = "group",
                    name = internal.t("CONFIG_PERIODIC_TRACKING_BOX_TITLE"),
                    order = 10,
                    inline = true,
                    args = periodicListArgs,
                },
            },
        },
    }

    return args
end

Config._internal = internal
KCDM.Config = Config
