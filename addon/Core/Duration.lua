local Duration = KCDM.Module("Duration")

function Duration.IsDurationObject(value)
    local valueType = type(value)
    if valueType ~= "table" and valueType ~= "userdata" then
        return false
    end
    -- WoW DurationObjects are C-side userdata (from C_DurationUtil.CreateDuration or
    -- C_UnitAuras.GetAuraDuration). Methods on userdata may not be accessible from
    -- tainted Lua code, so we trust any non-nil userdata as a valid duration object.
    if valueType == "userdata" then
        return true
    end
    -- Table path: used by test mocks.
    return type(value.GetTotalDuration) == "function"
        or type(value.SetTimeFromStart) == "function"
end

function Duration.Create()
    local durationUtil = _G.C_DurationUtil
    if type(durationUtil) ~= "table" or type(durationUtil.CreateDuration) ~= "function" then
        return
    end

    local ok, durationObject = pcall(durationUtil.CreateDuration)
    if not ok or not Duration.IsDurationObject(durationObject) then
        return
    end

    return durationObject
end

function Duration.CreateZero()
    local durationObject = Duration.Create()
    if not Duration.IsDurationObject(durationObject) then
        return
    end
    local object = durationObject

    local reset = object.Reset
    if type(reset) == "function" then
        pcall(reset, object)
        return object
    end

    local setTimeSpan = object.SetTimeSpan
    if type(setTimeSpan) == "function" then
        pcall(setTimeSpan, object, 0, 0, 1)
        return object
    end

    local setTimeFromStart = object.SetTimeFromStart
    if type(setTimeFromStart) == "function" then
        pcall(setTimeFromStart, object, 0, 0, 1)
        return object
    end

    return object
end

function Duration.CreateFromStart(startTime, duration, modRate)
    if startTime == nil or duration == nil then
        return
    end

    local durationObject = Duration.Create()
    if not Duration.IsDurationObject(durationObject) then
        return
    end
    local object = durationObject

    local setTimeFromStart = object.SetTimeFromStart
    if type(setTimeFromStart) ~= "function" then
        return
    end

    local ok = pcall(setTimeFromStart, object, startTime, duration, modRate or 1)
    if not ok then
        return
    end

    return object
end

function Duration.CreateFromExpiration(expirationTime, duration, modRate)
    if expirationTime == nil or duration == nil then
        return
    end

    local durationObject = Duration.Create()
    if not Duration.IsDurationObject(durationObject) then
        return
    end
    local object = durationObject

    -- SetTimeFromEnd handles secret values correctly internally
    -- No arithmetic needed on our side
    local setTimeFromEnd = object.SetTimeFromEnd
    if type(setTimeFromEnd) == "function" then
        local ok = pcall(setTimeFromEnd, object, expirationTime, duration, modRate or 1)
        if ok then
            return object
        end
    end

    return
end

KCDM.Duration = Duration
