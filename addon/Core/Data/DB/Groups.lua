-- DB/Groups.lua — Group and entry CRUD operations.
-- Exposed as KCDM.DB.Groups.*

local DB = KCDM.Module("DB")
local Utils = KCDM.Utils
local Groups = DB.Groups or {}
DB.Groups = Groups

-- === PRIVATE HELPERS ===

local function getCurrentClassFile()
    return DB._getCurrentClassFile and DB._getCurrentClassFile() or "UNKNOWN"
end

local function ensureGroupEntryKeys(group)
    if type(group) ~= "table" then
        return {}
    end

    if type(group.entries) == "table" then
        local migrated = type(group.entryKeys) == "table" and group.entryKeys or {}
        for _, entry in ipairs(group.entries) do
            if type(entry) == "table" and entry.type ~= nil and entry.id ~= nil then
                local key = KCDM.Entry.ComposeKey(entry.type, entry.id, entry.unit)
                local existing = {}
                for _, k in ipairs(migrated) do existing[k] = true end
                if not existing[key] then
                    migrated[#migrated + 1] = key
                end
            end
        end
        group.entryKeys = migrated
        group.entries = nil
    end

    if type(group.entryKeys) == "table" then
        group.classEntries = group.classEntries or {}
        group.classEntries[getCurrentClassFile()] = group.entryKeys
        group.entryKeys = nil
    end

    group.classEntries = group.classEntries or {}
    group.classEntries[getCurrentClassFile()] = group.classEntries[getCurrentClassFile()] or {}

    return group.classEntries[getCurrentClassFile()]
end

local function normalizeGroupIndex(index, defaultValue)
    local normalized = tonumber(index)
    if normalized == nil then
        return defaultValue
    end
    return normalized
end

local function normalizeReorderIndexes(fromIndex, toIndex)
    local normalizedFrom = tonumber(fromIndex)
    local normalizedTo = tonumber(toIndex)
    if not Utils.IsPositiveInteger(normalizedFrom) or not Utils.IsPositiveInteger(normalizedTo) then
        return nil, nil
    end
    return normalizedFrom, normalizedTo
end

local function resolveGroupName(group, groupIndex)
    local groupName = type(group) == "table" and group.name or nil
    if type(groupName) ~= "string" or groupName == "" then
        return "Group" .. tostring(groupIndex)
    end
    return groupName
end

local function adjustActiveGroupAfterDelete(db, removedIndex)
    if db.activeGroupIndex > #db.groups then
        db.activeGroupIndex = #db.groups
    elseif db.activeGroupIndex == removedIndex then
        db.activeGroupIndex = 1
    end
end

local function adjustActiveGroupAfterMove(db, fromIndex, toIndex)
    if db.activeGroupIndex == fromIndex then
        db.activeGroupIndex = toIndex
    elseif fromIndex < db.activeGroupIndex and toIndex >= db.activeGroupIndex then
        db.activeGroupIndex = db.activeGroupIndex - 1
    elseif fromIndex > db.activeGroupIndex and toIndex <= db.activeGroupIndex then
        db.activeGroupIndex = db.activeGroupIndex + 1
    end
end

local function normalizeEntryType(entryType)
    local normalizedType = string.lower(entryType)
    if normalizedType ~= "spell" and normalizedType ~= "item" then
        return
    end
    return normalizedType
end

local function normalizeEntryUnit(_, unit)
    return unit or "player"
end

local function resolveEntryKeyForRemoval(removedKey, removedEntry)
    if type(removedEntry) == "table" and type(removedEntry.GetKey) == "function" then
        return removedEntry.key
    end
    return removedKey
end

local function isValidEntryIndex(entryKeys, entryIndex)
    return Utils.IsPositiveInteger(entryIndex) and entryIndex <= #entryKeys
end

local function getGroupAndEntryKeys(groupIndex)
    local group = Groups.Get(groupIndex)
    if not group then
        return nil, nil
    end
    return group, ensureGroupEntryKeys(group)
end

local function isNoopMove(fromIndex, toIndex)
    return fromIndex == toIndex
end

local function reconstructEntryFromKey(entryKey)
    local entryType, id, unit = KCDM.Entry.Parse(entryKey)
    if not entryType or not id then
        return
    end

    if entryType == "pet" then
        entryType = "spell"
        unit = "pet"
    end

    local entry = KCDM.Entry.New(entryType, id)
    entry.unit = unit or "player"
    return entry
end

-- === GROUP OPERATIONS ===

function Groups.GetAll()
    local db = DB.Get()
    return db.groups or {}
end

function Groups.Get(index)
    local groups = Groups.GetAll()
    index = normalizeGroupIndex(index, 1)
    return groups[index]
end

function Groups.IsGroupCDMSyncEnabled()
    return false
end

function Groups.GetActive()
    local db = DB.Get()
    local groups = db.groups
    if type(groups) ~= "table" then
        return
    end
    return groups[db.activeGroupIndex or 1]
end

function Groups.SetActive(index)
    local db = DB.Get()
    local groups = db.groups
    index = normalizeGroupIndex(index, 1)
    if index >= 1 and index <= #groups then
        db.activeGroupIndex = index
        return true
    end
    return false
end

function Groups.Create(name)
    local db = DB.Get()
    local groups = db.groups
    name = Utils.NormalizeGroupName(name, #groups + 1)

    local newGroup = DB._createDefaultGroup(name)

    -- Position below the last group's actual frame position
    local UI = KCDM.UI
    local containers = UI and UI._internal and UI._internal.groupContainers
    local lastFrame = type(containers) == "table" and containers[#groups]
    if type(lastFrame) == "table" and type(lastFrame.GetCenter) == "function" then
        local cx, cy = lastFrame:GetCenter()
        if type(cx) == "number" and type(cy) == "number" then
            local uiParent = rawget(_G, "UIParent")
            local parentCX, parentCY = 0, 0
            if type(uiParent) == "table" and type(uiParent.GetCenter) == "function" then
                parentCX, parentCY = uiParent:GetCenter()
            end
            newGroup.anchor = newGroup.anchor or {}
            newGroup.anchor.point = "CENTER"
            newGroup.anchor.relativeTo = "UIParent"
            newGroup.anchor.relativePoint = "CENTER"
            newGroup.anchor.offsetX = cx - (parentCX or 0)
            newGroup.anchor.offsetY = (cy - (parentCY or 0)) - 20
        end
    end

    table.insert(groups, newGroup)
    return #groups
end

function Groups.Delete(index)
    local db = DB.Get()
    local groups = db.groups
    index = normalizeGroupIndex(index)

    if #groups <= 1 then
        return false, "Cannot delete the last group"
    end

    if index and index >= 1 and index <= #groups then
        table.remove(groups, index)
        adjustActiveGroupAfterDelete(db, index)
        return true
    end

    return false, "Invalid group index"
end

function Groups.Rename(index, newName)
    local group = Groups.Get(index)
    if not group then return false end

    newName = Utils.Trim(newName)
    if newName == "" then newName = nil end
    if newName == nil then return false end

    group.name = newName
    return true
end

function Groups.Move(fromIndex, toIndex)
    local db = DB.Get()
    local groups = db.groups
    fromIndex, toIndex = normalizeReorderIndexes(fromIndex, toIndex)

    if not fromIndex or not toIndex then return false end
    if fromIndex < 1 or fromIndex > #groups then return false end
    if toIndex < 1 or toIndex > #groups then return false end
    if isNoopMove(fromIndex, toIndex) then return true end

    local group = table.remove(groups, fromIndex)
    table.insert(groups, toIndex, group)
    adjustActiveGroupAfterMove(db, fromIndex, toIndex)

    return true
end

function Groups.GetEntryKeys(group)
    return ensureGroupEntryKeys(group)
end

-- === ENTRY OPERATIONS ===

function Groups.GetEntries(groupIndex)
    local group, entryKeys = getGroupAndEntryKeys(groupIndex)
    if type(group) ~= "table" or type(entryKeys) ~= "table" then
        return {}
    end

    local entries = {}
    local dataStore = KCDM.DataStore

    for _, entryKey in ipairs(entryKeys) do
        local entry = dataStore.Get(entryKey)

        if type(entry) ~= "table" then
            entry = reconstructEntryFromKey(entryKey)
        end

        if type(entry) == "table" then
            entries[#entries + 1] = entry
        end
    end

    return entries
end

function Groups.AddEntry(groupIndex, entryType, id, unit)
    local group, entryKeys = getGroupAndEntryKeys(groupIndex)
    if type(group) ~= "table" or type(entryKeys) ~= "table" then
        return false
    end
    if type(entryType) ~= "string" then
        return false
    end
    if not Utils.IsPositiveInteger(id) then
        return false
    end

    local normalizedType = normalizeEntryType(entryType)
    if normalizedType == nil then
        return false
    end

    local normalizedUnit = normalizeEntryUnit(normalizedType, unit)
    local key = KCDM.Entry.ComposeKey(normalizedType, id, normalizedUnit)

    for _, existing in ipairs(entryKeys) do
        if existing == key then
            return false
        end
    end

    table.insert(entryKeys, key)
    if type(KCDM.DataStore) == "table" then
        local groupName = resolveGroupName(group, groupIndex)
        KCDM.DataStore.AddEntryToGroup(key, groupName)
    end

    return true
end

function Groups.RemoveEntry(groupIndex, entryIndex)
    local group, entryKeys = getGroupAndEntryKeys(groupIndex)
    if type(group) ~= "table" or type(entryKeys) ~= "table" then
        return
    end

    if not isValidEntryIndex(entryKeys, entryIndex) then
        return
    end

    local removedKey = entryKeys[entryIndex]
    table.remove(entryKeys, entryIndex)

    local removedEntry = KCDM.DataStore.Get(removedKey)
    local groupName = resolveGroupName(group, groupIndex)
    local entryKey = resolveEntryKeyForRemoval(removedKey, removedEntry)
    KCDM.DataStore.RemoveEntryFromGroup(entryKey, groupName)
    return removedEntry
end

function Groups.MoveEntry(groupIndex, fromIndex, toIndex)
    local group, entryKeys = getGroupAndEntryKeys(groupIndex)
    if type(group) ~= "table" or type(entryKeys) ~= "table" then
        return false
    end

    fromIndex, toIndex = normalizeReorderIndexes(fromIndex, toIndex)
    if not fromIndex or not toIndex then
        return false
    end

    if fromIndex < 1 or fromIndex > #entryKeys then return false end
    if toIndex < 1 or toIndex > #entryKeys then return false end
    if isNoopMove(fromIndex, toIndex) then return true end

    local entryKey = table.remove(entryKeys, fromIndex)
    table.insert(entryKeys, math.floor(toIndex), entryKey)
    return true
end

-- === VISIBILITY ===

function Groups.GetVisibilityMode(groupIndex)
    return KCDM.DB.Config.GetEffective(groupIndex, "visibilityMode", nil, nil, "always")
end

function Groups.SetVisibilityMode(groupIndex, mode)
    return KCDM.DB.Config.SetValue(groupIndex, "visibilityMode", mode, nil, nil, "always")
end

KCDM.DB = DB
