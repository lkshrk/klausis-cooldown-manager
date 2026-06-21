local DataStore = KCDM.Module("DataStore")

local type = type
local pairs = pairs
local ipairs = ipairs
local next = next
local format = string.format
local tostring = tostring

local runtimeEntries = {}
local spellIdIndex = {}
local Utils = KCDM.Utils

local typeIndex = {}

-- Protected fields (set via Entry methods, not DataStore.Set).
local DURATION_FIELDS = {
    expirationTime    = true,
    duration          = true,
    modRate           = true,
    pendingIntent     = true,
}

local function cloneTable(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = cloneTable(v)
    end
    return out
end

local function normalizeEntryKey(entryKey)
    if type(entryKey) ~= "string" then
        return
    end
    local entryType, id, unit = KCDM.Entry.Parse(entryKey)
    if not entryType or not id then
        return entryKey
    end
    return DataStore.CreateKey(entryType, id, unit)
end

local function addToSpellIdIndex(entryType, id, key, entry)
    if type(id) ~= "number" then
        return
    end
    if entryType ~= "spell" and entryType ~= "item" then
        return
    end
    local index = spellIdIndex[id]
    if not index then
        index = {}
        spellIdIndex[id] = index
    end
    index[key] = entry
end

local function removeFromSpellIdIndex(id, key)
    if type(id) ~= "number" then
        return
    end
    local index = spellIdIndex[id]
    if index then
        index[key] = nil
        if next(index) == nil then
            spellIdIndex[id] = nil
        end
    end
end

local function addToTypeIndex(entryType, key, entry)
    if type(entryType) ~= "string" then
        return
    end
    local index = typeIndex[entryType]
    if not index then
        index = {}
        typeIndex[entryType] = index
    end
    index[key] = entry
end

local function removeFromTypeIndex(entryType, key)
    if type(entryType) ~= "string" then
        return
    end
    local index = typeIndex[entryType]
    if index then
        index[key] = nil
        if next(index) == nil then
            typeIndex[entryType] = nil
        end
    end
end

local function getDB()
    if type(KCDM.DB) ~= "table" then
        return
    end
    return KCDM.DB
end

local function getProfile()
    local db = getDB()
    if type(db) ~= "table" or type(db.Get) ~= "function" then
        return
    end
    return db.Get()
end

local function getDBGroups()
    local profile = getProfile()
    if type(profile) == "table" then
        profile.groups = profile.groups or {}
        return profile.groups
    end

    local db = getDB()
    if type(db) == "table" and type(db.Groups) == "table" and type(db.Groups.GetAll) == "function" then
        local groups = db.Groups.GetAll()
        if type(groups) == "table" then
            return groups
        end
    end

    return
end

local function isGroupNameTaken(name)
    local dbGroups = getDBGroups()
    if type(dbGroups) ~= "table" then
        return false
    end

    for index, dbGroup in ipairs(dbGroups) do
        if type(dbGroup) == "table" then
            local groupName = Utils.NormalizeGroupName(dbGroup.name, index)
            if groupName == name then
                return true
            end
        end
    end

    return false
end

local function ensureUniqueGroupName(name)
    if not isGroupNameTaken(name) then
        return name
    end

    local suffix = 2
    local candidate = name .. "_" .. tostring(suffix)
    while isGroupNameTaken(candidate) do
        suffix = suffix + 1
        candidate = name .. "_" .. tostring(suffix)
    end

    return candidate
end

local function requestRefresh()
    KCDM.Events.RequestRefresh()
end

local function getDBGroupIndexByName(name)
    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.GetAll) ~= "function" then
        return
    end

    local dbGroups = db.Groups.GetAll()
    if type(dbGroups) ~= "table" then
        return
    end

    local targetName = Utils.NormalizeGroupName(name, 1)
    for index, dbGroup in ipairs(dbGroups) do
        if type(dbGroup) == "table" then
            local groupName = Utils.NormalizeGroupName(dbGroup.name, index)
            if groupName == targetName then
                return index
            end
        end
    end

    return
end

local function createRuntimeEntry(entryType, id, unit)
    local runtime = KCDM.Entry.New(entryType, id)
    runtime:SetKey(unit)
    return runtime
end

local function ensureGroupEntryKeys(group)
    if type(group) ~= "table" then
        return {}
    end
    return KCDM.DB.Groups.GetEntryKeys(group)
end

local function findPersistedEntryByKey(entryKey)
    local dbGroups = getDBGroups()
    if type(dbGroups) ~= "table" then
        return
    end

    for groupIndex, group in ipairs(dbGroups) do
        local entryKeys = ensureGroupEntryKeys(group)
        for entryIndex, key in ipairs(entryKeys) do
            if key == entryKey then
                return key, group, entryIndex, groupIndex
            end
        end
    end

    return
end

function DataStore.Get(key)
    if type(key) ~= "string" then
        return
    end

    key = normalizeEntryKey(key)
    if type(key) ~= "string" then
        return
    end

    local persistedKey = findPersistedEntryByKey(key)
    local runtimeEntry = runtimeEntries[key]

    if type(persistedKey) == "string" then
        local entryType, id, unit = KCDM.Entry.Parse(key)
        if type(runtimeEntry) ~= "table" then
            runtimeEntry = createRuntimeEntry(entryType, id, unit)
        end
        if type(runtimeEntry) ~= "table" then
            return
        end
        runtimeEntry.type = entryType
        runtimeEntry.id = id
        runtimeEntry.unit = unit
        runtimeEntries[key] = runtimeEntry
        return runtimeEntry
    end

    return runtimeEntry
end

function DataStore.Set(key, data)
    if type(key) ~= "string" then
        return
    end

    key = normalizeEntryKey(key)
    if type(key) ~= "string" then
        return
    end

    if type(data) == "table" then
        local entryType, id, unit = KCDM.Entry.Parse(key)
        local runtimeEntry = runtimeEntries[key]
        if type(runtimeEntry) ~= "table" then
            runtimeEntry = createRuntimeEntry(entryType or data.type, id or data.id, unit or data.unit)
        end
        if type(runtimeEntry) ~= "table" then
            return
        end
        runtimeEntry.type = entryType or data.type
        runtimeEntry.id = id or data.id
        runtimeEntry.unit = unit or data.unit or "player"

        for field, value in pairs(data) do
            local isReservedField = field == "type" or field == "id" or field == "unit"
            local isDurationField = DURATION_FIELDS[field]
            if not isReservedField and not isDurationField and type(value) ~= "function" then
                runtimeEntry[field] = value
            end
        end

        runtimeEntries[key] = runtimeEntry
    end
end

function DataStore.Remove(key)
    key = normalizeEntryKey(key)
    if type(key) ~= "string" then
        return
    end

    local entry = runtimeEntries[key]
    if entry then
        removeFromSpellIdIndex(entry.id, key)
        removeFromTypeIndex(entry.type, key)
    end

    runtimeEntries[key] = nil

    local dbGroups = getDBGroups()
    if type(dbGroups) ~= "table" then
        return
    end

    for _, group in ipairs(dbGroups) do
        local entryKeys = ensureGroupEntryKeys(group)
        for idx = #entryKeys, 1, -1 do
            if entryKeys[idx] == key then
                table.remove(entryKeys, idx)
            end
        end
    end
end

function DataStore.GetOrCreate(entryType, id, unit)
    local key = DataStore.CreateKey(entryType, id, unit)
    local entry = DataStore.Get(key)
    if entry then
        return entry
    end

    entry = createRuntimeEntry(entryType, id, unit)
    runtimeEntries[key] = entry
    addToSpellIdIndex(entryType, id, key, entry)
    addToTypeIndex(entryType, key, entry)
    return entry
end

function DataStore.GetAll()
    local allEntries = {}

    local dbGroups = getDBGroups()
    if type(dbGroups) == "table" then
        for _, group in ipairs(dbGroups) do
            local entryKeys = ensureGroupEntryKeys(group)
            for _, entryKey in ipairs(entryKeys) do
                allEntries[entryKey] = DataStore.Get(entryKey)
            end
        end
    end

    for key, entry in pairs(runtimeEntries) do
        if allEntries[key] == nil then
            allEntries[key] = entry
        end
    end

    return allEntries
end

local EMPTY = {}

function DataStore.GetEntriesBySpellID(spellID)
    if type(spellID) ~= "number" then
        return EMPTY
    end
    return spellIdIndex[spellID] or EMPTY
end

function DataStore.GetEntriesByType(entryType)
    if type(entryType) ~= "string" then
        return EMPTY
    end
    return typeIndex[entryType] or EMPTY
end

function DataStore.RebuildSpellIdIndex()
    spellIdIndex = {}
    for key, entry in pairs(runtimeEntries) do
        if type(entry) == "table" and type(entry.id) == "number" and type(entry.type) == "string" then
            addToSpellIdIndex(entry.type, entry.id, key, entry)
        end
    end
    local dbGroups = getDBGroups()
    if type(dbGroups) == "table" then
        for _, group in ipairs(dbGroups) do
            local entryKeys = ensureGroupEntryKeys(group)
            for _, entryKey in ipairs(entryKeys) do
                local entry = DataStore.Get(entryKey)
                if entry and type(entry.id) == "number" and type(entry.type) == "string" then
                    addToSpellIdIndex(entry.type, entry.id, entryKey, entry)
                end
            end
        end
    end

    typeIndex = {}
    for key, entry in pairs(runtimeEntries) do
        if type(entry) == "table" and type(entry.type) == "string" then
            addToTypeIndex(entry.type, key, entry)
        end
    end
end

function DataStore.Clear()
    runtimeEntries = {}
    spellIdIndex = {}
    typeIndex = {}
end

function DataStore.CreateKey(entryType, id, unit)
    return format("%s:%s:%s", entryType, id, unit or "player")
end

function DataStore.AddGroup(name, config)
    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Create) ~= "function" then
        return
    end

    local dbGroups = type(db.Groups.GetAll) == "function" and db.Groups.GetAll() or {}
    local fallbackIndex = type(dbGroups) == "table" and (#dbGroups + 1) or 1
    local normalizedName = Utils.NormalizeGroupName(name, fallbackIndex)
    normalizedName = ensureUniqueGroupName(normalizedName)

    local groupIndex = db.Groups.Create(normalizedName)
    if type(groupIndex) ~= "number" then
        return
    end

    local dbGroup = type(db.Groups.Get) == "function" and db.Groups.Get(groupIndex) or nil
    if type(dbGroup) == "table" and type(config) == "table" then
        local sourceConfig = cloneTable(config)
        local anchorConfig = sourceConfig.anchor
        local visibilityMode = sourceConfig.visibilityMode
        if visibilityMode == nil then
            visibilityMode = sourceConfig.visibility
        end

        sourceConfig.anchor = nil
        sourceConfig.visibility = nil
        sourceConfig.visibilityMode = nil

        for key, value in pairs(sourceConfig) do
            if key ~= "name" and key ~= "entries" and key ~= "entryKeys" and key ~= "classEntries" then
                dbGroup[key] = cloneTable(value)
            end
        end

        if type(anchorConfig) == "table" then
            dbGroup.anchor = cloneTable(anchorConfig)
        end

        if visibilityMode ~= nil then
            dbGroup.visibilityMode = visibilityMode
        end
    end

    requestRefresh()
    return dbGroup
end

function DataStore.CreateGroup(name, config)
    local group = DataStore.AddGroup(name, config)
    if type(group) ~= "table" then
        return
    end

    local groupIndex = getDBGroupIndexByName(group.name)
    return groupIndex
end

function DataStore.RemoveGroup(name)
    local db = KCDM.DB
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Delete) ~= "function" then
        return false, "Database unavailable"
    end

    local groupIndex = getDBGroupIndexByName(name)
    if not groupIndex then
        return false, "Invalid group"
    end

    local anchorKey = "GROUP:" .. name
    local groups = db.Groups.GetAll()
    if type(groups) == "table" then
        for i, group in ipairs(groups) do
            if type(group) == "table" and type(group.anchor) == "table" and group.anchor.parentKey == anchorKey then
                local UI = KCDM.UI
                if UI then
                    local containers = UI.Containers or UI._internal or {}
                    local getFrame = containers.GetGroupFrame or UI.GetGroupFrame
                    if type(getFrame) == "function" then
                        local container = getFrame(i, group)
                        if container and container.GetCenter then
                            local cx, cy = container:GetCenter()
                            if cx and cy then
                                local parentCX, parentCY = UIParent:GetCenter()
                                group.anchor.point = "CENTER"
                                group.anchor.parentKey = "SCREEN_CENTER"
                                group.anchor.relativeTo = "UIParent"
                                group.anchor.relativePoint = "CENTER"
                                group.anchor.offsetX = math.floor(cx - parentCX + 0.5)
                                group.anchor.offsetY = math.floor(cy - parentCY + 0.5)
                            end
                        end
                    end
                end
            end
        end
    end

    local success, err = db.Groups.Delete(groupIndex)
    if not success then
        return false, err
    end

    KCDM.UI.CleanupGroup(groupIndex)

    KCDM.UI.ReindexGroups(groupIndex)

    requestRefresh()
    return true
end

function DataStore.RenameGroup(oldName, newName)
    local db = KCDM.DB
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Rename) ~= "function" then
        return false
    end

    local groupIndex = getDBGroupIndexByName(oldName)
    if not groupIndex then
        return false
    end

    local oldNormalizedName = Utils.NormalizeGroupName(oldName, groupIndex)
    local normalizedNewName = Utils.NormalizeGroupName(newName, groupIndex)

    if oldNormalizedName ~= normalizedNewName and isGroupNameTaken(normalizedNewName) then
        normalizedNewName = ensureUniqueGroupName(normalizedNewName)
    end

    local ok = db.Groups.Rename(groupIndex, normalizedNewName)
    if not ok then
        return false
    end

    requestRefresh()
    return true
end

function DataStore.GetGroup(name)
    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Get) ~= "function" then
        return
    end

    if type(name) == "number" then
        return db.Groups.Get(name)
    end

    local index = getDBGroupIndexByName(name)
    if not index then
        return
    end

    return db.Groups.Get(index)
end

function DataStore.GetGroups()
    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.GetAll) ~= "function" then
        return {}
    end

    return db.Groups.GetAll()
end

function DataStore.AddEntryToGroup(entryKey, groupName, _)
    if type(entryKey) ~= "string" then
        return false
    end

    entryKey = normalizeEntryKey(entryKey)
    if type(entryKey) ~= "string" then
        return false
    end

    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Get) ~= "function" then
        return false
    end

    local groupIndex = getDBGroupIndexByName(groupName)
    if not groupIndex then
        return false
    end

    local group = db.Groups.Get(groupIndex)
    if type(group) ~= "table" then
        return false
    end

    local entryType, id, unit = KCDM.Entry.Parse(entryKey)
    if not entryType or not id then
        return false
    end

    group.entryKeys = ensureGroupEntryKeys(group)
    local normalizedKey = DataStore.CreateKey(entryType, id, unit)

    -- Groups.AddEntry may pre-insert the key before calling us, so dedup only
    -- gates the table.insert — index/runtime population must run regardless.
    local alreadyInGroup = false
    for _, existing in ipairs(group.entryKeys) do
        if existing == normalizedKey then
            alreadyInGroup = true
            break
        end
    end

    if not alreadyInGroup then
        table.insert(group.entryKeys, normalizedKey)
    end

    if runtimeEntries[normalizedKey] == nil then
        runtimeEntries[normalizedKey] = createRuntimeEntry(entryType, id, unit)
        -- Auto-classify displayMode at runtime. Not persisted.
        runtimeEntries[normalizedKey].displayMode = DataStore.ClassifyDisplayMode(entryType, id)
    end

    addToTypeIndex(entryType, normalizedKey, runtimeEntries[normalizedKey])
    addToSpellIdIndex(entryType, id, normalizedKey, runtimeEntries[normalizedKey])

    return true
end

function DataStore.RemoveEntryFromGroup(entryKey, groupName)
    if type(entryKey) ~= "string" then
        return false
    end

    entryKey = normalizeEntryKey(entryKey)
    if type(entryKey) ~= "string" then
        return false
    end

    local db = getDB()
    if type(db) ~= "table" or type(db.Groups) ~= "table" or type(db.Groups.Get) ~= "function" then
        return false
    end

    local groupIndex = getDBGroupIndexByName(groupName)
    if not groupIndex then
        return false
    end

    local group = db.Groups.Get(groupIndex)
    if type(group) ~= "table" then
        return false
    end

    local entryKeys = ensureGroupEntryKeys(group)

    for idx = #entryKeys, 1, -1 do
        if entryKeys[idx] == entryKey then
            table.remove(entryKeys, idx)
            if not findPersistedEntryByKey(entryKey) then
                local eType = KCDM.Entry.Parse(entryKey)
                removeFromTypeIndex(eType, entryKey)
                runtimeEntries[entryKey] = nil
            end
            return true
        end
    end

    return false
end

-- Classify a spell's display mode using CooldownViewer + spell API.
-- hasAura + not selfAura + not CC → "maintenance" (DoT/debuff upkeep).
-- Everything else → "cooldown".
function DataStore.ClassifyDisplayMode(entryType, spellID)
    if entryType == "item" then return "cooldown" end

    local CDMBridge = KCDM.CDMBridge
    if not CDMBridge then return "cooldown" end
    if not CDMBridge.SpellHasAura(spellID) then return "cooldown" end
    if CDMBridge.IsSpellSelfAura(spellID) then return "cooldown" end

    local C_Spell = _G.C_Spell
    if type(C_Spell) == "table" and type(C_Spell.IsSpellCrowdControl) == "function" then
        local ok, isCC = pcall(C_Spell.IsSpellCrowdControl, spellID)
        if ok and isCC then return "cooldown" end
    end

    return "maintenance"
end

function DataStore.LoadFromDB()
    local dbGroups = getDBGroups()
    if type(dbGroups) ~= "table" then
        return true
    end

    for _, group in ipairs(dbGroups) do
        local entryKeys = ensureGroupEntryKeys(group)
        for _, entryKey in ipairs(entryKeys) do
            local entryType, id, unit = KCDM.Entry.Parse(entryKey)
            if type(entryKey) == "string" and entryType and id then
                local entry = runtimeEntries[entryKey] or createRuntimeEntry(entryType, id, unit)
                entry.displayMode = DataStore.ClassifyDisplayMode(entryType, id)
                runtimeEntries[entryKey] = entry
            end
        end
    end

    DataStore.RebuildSpellIdIndex()
    return true
end

function DataStore.PopulateFromDB()
    return DataStore.LoadFromDB()
end

-- Reclassify displayMode for all runtime entries. Call after
-- CDMBridge.PopulateAuraInfo so CDM data is available. Runtime-only, never
-- persisted; slash-command overrides survive until this is called.
function DataStore.ClassifyAllEntries()
    for _, entry in pairs(runtimeEntries) do
        entry.displayMode = DataStore.ClassifyDisplayMode(entry.type, entry.id)
    end
end

KCDM.DataStore = DataStore
