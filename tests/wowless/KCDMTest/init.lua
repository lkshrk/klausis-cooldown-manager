local addonName, G = ...

local Test = {}
G.Test = Test

Test.failures = {}
Test.passes = 0
Test.total = 0

function Test.assertEquals(expected, actual, message)
    message = message or "Assertion failed"
    if expected ~= actual then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

function Test.assertType(expectedType, value, message)
    message = message or "Type assertion failed"
    local actualType = type(value)
    if actualType ~= expectedType then
        error(string.format("%s: expected type %s, got %s", message, expectedType, actualType))
    end
end

function Test.assertTrue(value, message)
    message = message or "Expected truthy value"
    if not value then
        error(message)
    end
end

function Test.assertFalse(value, message)
    message = message or "Expected falsy value"
    if value then
        error(message)
    end
end

function Test.safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        return false, err
    end
    return true, err
end

function Test.waitFor(condition, timeout, callback)
    timeout = timeout or 5.0
    local startTime = GetTime and GetTime() or 0
    local frame = CreateFrame("Frame")
    frame:SetScript("OnUpdate", function(self, elapsed)
        local currentTime = GetTime and GetTime() or (startTime + elapsed)
        if condition() then
            self:SetScript("OnUpdate", nil)
            callback(true)
        elseif (currentTime - startTime) > timeout then
            self:SetScript("OnUpdate", nil)
            callback(false, "Timeout waiting for condition")
        end
    end)
end

if _G.print then
    _G.print("KCDM: Integration test framework initialized")
end
