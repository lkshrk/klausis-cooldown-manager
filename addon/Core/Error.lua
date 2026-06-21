local Error = KCDM.Module("Error")

-- Pre-init buffer; replaced with SavedVariables table in Error.Init()
local errorDB = {}

-- Configuration

local MAX_ERROR_LENGTH = 8000  -- Maximum characters per error message
local MAX_ERRORS = 1000        -- Maximum number of unique errors to store

local function safeGetTime()
    local fn = _G.GetTime
    if type(fn) ~= "function" then return 0 end
    local ok, t = pcall(fn)
    return ok and t or 0
end

-- Log an error with optional deduplication
-- @param title string - Short error title/summary
-- @param message string - Full error message
-- @param context table|nil - Optional context (stack trace, file paths, etc.)
-- @return boolean - True if error was logged (new or existing)
function Error.LogError(title, message, context)
    if type(title) ~= "string" or type(message) ~= "string" then
        return false
    end

    -- Create error key for deduplication (hash of title + first line)
    local errorKey = title
    if type(errorKey) ~= "string" then
        errorKey = tostring(errorKey)
    end

    -- Truncate if needed
    if #errorKey > 200 then
        errorKey = string.sub(errorKey, 1, 200)
    end

    -- Check if this error already exists
    local existing = errorDB[errorKey]
    if existing then
        -- Increment count
        existing.count = (existing.count or 0) + 1
        existing.lastSeen = safeGetTime()
        errorDB[errorKey] = existing
        return true
    end

    -- Create new error entry
    local timestamp = safeGetTime()
    local truncatedMsg = message
    if #truncatedMsg > MAX_ERROR_LENGTH then
        truncatedMsg = string.sub(truncatedMsg, 1, MAX_ERROR_LENGTH)
    end

    local entry = {
        title = title,
        message = truncatedMsg,
        context = context,
        count = 1,
        firstSeen = timestamp,
        lastSeen = timestamp,
    }

    -- Enforce MAX_ERRORS cap (remove oldest if needed)
    local errorCount = 0
    local oldestKey = nil
    local oldestTime = nil
    for k, v in pairs(errorDB) do
        errorCount = errorCount + 1
        if type(v) == "table" and type(v.firstSeen) == "number" then
            if oldestTime == nil or v.firstSeen < oldestTime then
                oldestTime = v.firstSeen
                oldestKey = k
            end
        end
    end
    if errorCount >= MAX_ERRORS and oldestKey then
        errorDB[oldestKey] = nil
    end

    errorDB[errorKey] = entry

    -- Log to chat if enabled
    if Error.IsChatLoggingEnabled() then
        local printFn = rawget(_G, "print")
        if type(printFn) == "function" then
            printFn("|cffff0000KCDM Error:|r " .. title)
        end
    end

    return true
end

-- Safe call wrapper with error logging
function Error.SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return false, nil
    end
    local ok, result = pcall(fn, ...)
    if not ok then
        Error.LogError("SafeCall failed", tostring(result))
    end
    return ok, result
end

-- Get all errors
function Error.GetErrors()
    return errorDB
end

-- Get error count
function Error.GetErrorCount()
    local count = 0
    for _ in pairs(errorDB) do
        count = count + 1
    end
    return count
end

-- Clear all errors
function Error.ClearErrors()
    for key in pairs(errorDB) do
        errorDB[key] = nil
    end
    _G.KCDMErrors = errorDB
end

-- Delete errors older than specified seconds
-- @param maxAge number - Maximum age in seconds (errors older than this are deleted)
-- @return number - Count of deleted errors
function Error.DeleteOldErrors(maxAge)
    if type(maxAge) ~= "number" or maxAge < 0 then
        return 0
    end

    local currentTime = safeGetTime()
    local deletedCount = 0
    local toDelete = {}

    for key, entry in pairs(errorDB) do
        if type(entry) == "table" and type(entry.lastSeen) == "number" then
            if currentTime - entry.lastSeen > maxAge then
                toDelete[#toDelete + 1] = key
            end
        end
    end

    for _, key in ipairs(toDelete) do
        errorDB[key] = nil
        deletedCount = deletedCount + 1
    end

    return deletedCount
end

-- Export errors to string
function Error.ExportErrors()
    local lines = {}
    -- Use safeGetTime() for timestamp since _G.date doesn't exist in WoW
    local timestamp = safeGetTime()
    table.insert(lines, "Exported at GetTime: " .. tostring(timestamp))
    table.insert(lines, "")

    for _, entry in pairs(errorDB) do
        table.insert(lines, "---")
        table.insert(lines, "Title: " .. tostring(entry.title))
        table.insert(lines, "Count: " .. tostring(entry.count))
        table.insert(lines, "Message: " .. tostring(entry.message))
        if entry.context then
            table.insert(lines, "Context: " .. tostring(entry.context))
        end
        table.insert(lines, "")
    end

    return table.concat(lines, "\n")
end

-- Check if chat logging is enabled
function Error.IsChatLoggingEnabled()
    local db = KCDM.DB.Get()
    return type(db) == "table" and db.config and db.config.errorLoggingEnabled == true
end

-- Toggle chat logging
function Error.SetChatLoggingEnabled(enabled)
    local db = KCDM.DB.Get()
    if type(db) == "table" and type(db.config) == "table" then
        db.config.errorLoggingEnabled = enabled == true
    end
end

-- Initialize error storage, merging any pre-init buffered errors
function Error.Init()
    if type(_G.KCDMErrors) ~= "table" then
        _G.KCDMErrors = {}
    end
    local persisted = _G.KCDMErrors
    for key, entry in pairs(errorDB) do
        if persisted[key] == nil then
            persisted[key] = entry
        end
    end
    errorDB = persisted
end

KCDM.Error = Error
