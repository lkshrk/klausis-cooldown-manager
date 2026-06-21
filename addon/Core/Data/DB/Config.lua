-- DB/Config.lua — Group config accessors (effective value resolution with global fallback).
-- Exposed as KCDM.DB.Config.*

local DB = KCDM.Module("DB")
local Config = DB.Config or {}
DB.Config = Config

-- === PRIVATE HELPERS ===

local function getNestedGroupConfig(group, key)
    local value = group[key]
    if type(value) == "table" then
        return value
    end
    local nestedConfig = {}
    group[key] = nestedConfig
    return nestedConfig
end

local function getGlobalConfigFallback(globalConfig, key, subKey, leafKey, fallbackDefault)
    local globalValue = fallbackDefault
    if subKey == nil then
        if globalConfig[key] ~= nil then
            globalValue = globalConfig[key]
        end
    elseif leafKey == nil then
        local branch = globalConfig[key]
        if type(branch) == "table" and branch[subKey] ~= nil then
            globalValue = branch[subKey]
        end
    else
        local branch = globalConfig[key]
        local leafBranch = type(branch) == "table" and branch[subKey] or nil
        if type(leafBranch) == "table" and leafBranch[leafKey] ~= nil then
            globalValue = leafBranch[leafKey]
        end
    end
    return globalValue
end

local function setFlatGroupConfigValue(group, key, subKey, value, globalValue)
    local flatConfig = type(group[key]) == "table" and group[key] or {}
    group[key] = flatConfig

    if value == globalValue then
        flatConfig[subKey] = nil
    else
        flatConfig[subKey] = value
    end

    if next(flatConfig) == nil then
        group[key] = nil
    end

    return true
end

local function setNestedGroupConfigValue(group, key, subKey, leafKey, value, globalValue)
    local nestedConfig = getNestedGroupConfig(group, key)
    local currentSub = nestedConfig[subKey]
    if type(currentSub) == "table" then
        if value == globalValue then
            currentSub[leafKey] = nil
        else
            currentSub[leafKey] = value
        end
        if next(currentSub) == nil then
            nestedConfig[subKey] = nil
        end
    elseif value ~= globalValue then
        nestedConfig[subKey] = { [leafKey] = value }
    end

    if next(nestedConfig) == nil then
        group[key] = nil
    end

    return true
end

local function setScalarGroupConfigValue(group, key, value, globalValue)
    if value == globalValue then
        group[key] = nil
    else
        group[key] = value
    end
    return true
end

local function getConfigPathValue(root, key, subKey, leafKey)
    if type(root) ~= "table" then
        return
    end

    if subKey == nil then
        return root[key]
    end

    local branch = root[key]
    if type(branch) ~= "table" then
        return
    end

    if leafKey == nil then
        return branch[subKey]
    end

    local leafBranch = branch[subKey]
    if type(leafBranch) ~= "table" then
        return
    end

    return leafBranch[leafKey]
end

-- === CONFIG ACCESSORS ===

function Config.GetEffective(groupIndex, key, subKey, leafKey, defaultValue)
    if type(key) ~= "string" or key == "" then
        return defaultValue
    end

    local group = KCDM.DB.Groups.Get(groupIndex)
    if group == nil then
        return defaultValue
    end

    local db = DB.Get()
    local globalConfig = type(db.config) == "table" and db.config or {}

    local groupValue = getConfigPathValue(group, key, subKey, leafKey)
    if groupValue ~= nil then
        return groupValue
    end

    local globalValue = getConfigPathValue(globalConfig, key, subKey, leafKey)
    if globalValue ~= nil then
        return globalValue
    end

    return defaultValue
end

function Config.SetValue(groupIndex, key, value, subKey, leafKey, fallbackDefault)
    if type(key) ~= "string" or key == "" then
        return false
    end

    local group = KCDM.DB.Groups.Get(groupIndex)
    if group == nil then
        return false
    end

    local db = DB.Get()
    local globalConfig = type(db.config) == "table" and db.config or {}
    local globalValue = getGlobalConfigFallback(globalConfig, key, subKey, leafKey, fallbackDefault)

    if subKey == nil then
        return setScalarGroupConfigValue(group, key, value, globalValue)
    end

    if leafKey == nil then
        return setFlatGroupConfigValue(group, key, subKey, value, globalValue)
    end

    return setNestedGroupConfigValue(group, key, subKey, leafKey, value, globalValue)
end

KCDM.DB = DB
