---@diagnostic disable: unused-local
local M = {}

local frame = require("tests.mocks.frame")

-- Unwrap a SecretNumber to its underlying scalar for arithmetic inside the
-- engine-side (C-level) DurationObject. The live DurationObject handles secrets
-- internally; this mock simulates that by unwrapping internally and re-wrapping
-- results. Outputs are wrapped as secrets when any input was secret.
local function unwrapScalar(value)
    if _G.issecretvalue(value) then
        return value._value, true
    end
    return value, false
end

local function wrapIfSecret(value, wasSecret)
    if wasSecret and type(value) == "number" then
        return frame.makeSecretNumber(value)
    end
    return value
end

local function install()
    _G.C_DurationUtil = {
        CreateDuration = function()
            local startTime = nil
            local endTime = nil
            local duration = nil
            local modRate = 1

            return {
                SetTimeFromStart = function(self, st, dur, mr)
                    startTime = st
                    endTime = nil
                    duration = dur
                    modRate = mr or 1
                end,
                SetTimeFromEnd = function(self, et, dur, mr)
                    endTime = et
                    duration = dur
                    modRate = mr or 1
                    local etRaw, etSecret = unwrapScalar(et)
                    local durRaw, durSecret = unwrapScalar(dur)
                    if type(etRaw) == "number" and type(durRaw) == "number" then
                        local computed = etRaw - durRaw
                        startTime = wrapIfSecret(computed, etSecret or durSecret)
                    else
                        startTime = nil
                    end
                end,
                SetTimeSpan = function(self, st, et, mr)
                    startTime = st
                    endTime = et
                    local stRaw, stSecret = unwrapScalar(st)
                    local etRaw, etSecret = unwrapScalar(et)
                    if type(stRaw) == "number" and type(etRaw) == "number" then
                        local computed = math.max(0, etRaw - stRaw)
                        duration = wrapIfSecret(computed, stSecret or etSecret)
                    else
                        duration = nil
                    end
                    modRate = mr or 1
                end,
                GetRemainingDuration = function(self)
                    local stRaw, stSecret = unwrapScalar(startTime)
                    local durRaw, durSecret = unwrapScalar(duration)
                    if type(stRaw) ~= "number" or type(durRaw) ~= "number" then
                        return nil
                    end
                    local now = _G.GetTime() or 0
                    local computed = stRaw + durRaw - now
                    return wrapIfSecret(computed, stSecret or durSecret)
                end,
                GetRemainingPercent = function(self)
                    local stRaw, stSecret = unwrapScalar(startTime)
                    local durRaw, durSecret = unwrapScalar(duration)
                    if type(stRaw) ~= "number" or type(durRaw) ~= "number" or durRaw <= 0 then
                        return nil
                    end
                    local now = _G.GetTime() or 0
                    local remaining = math.max(0, stRaw + durRaw - now)
                    local percent = remaining / durRaw
                    return wrapIfSecret(percent, stSecret or durSecret)
                end,
                EvaluateRemainingPercent = function(self, curve)
                    if type(curve) ~= "table" or type(curve.Evaluate) ~= "function" then
                        return self:GetRemainingPercent()
                    end

                    local percent = self:GetRemainingPercent()
                    if percent == nil then
                        return nil
                    end
                    -- Curve laundering: engine curves produce non-secret outputs
                    -- even for secret inputs when the curve itself is non-secret
                    -- (SecretWhenCurveSecret contract).
                    local rawPercent = unwrapScalar(percent)
                    if type(rawPercent) ~= "number" then
                        return nil
                    end
                    return curve:Evaluate(rawPercent)
                end,
                GetStartTime = function(self)
                    return startTime
                end,
                GetEndTime = function(self)
                    return endTime
                end,
                GetTotalDuration = function(self)
                    return duration
                end,
                GetModRate = function(self)
                    return modRate
                end,
                IsZero = function(self)
                    local stRaw = unwrapScalar(startTime)
                    local durRaw = unwrapScalar(duration)
                    return stRaw == nil or durRaw == nil or durRaw == 0
                end,
                HasSecretValues = function(self)
                    return _G.issecretvalue(startTime) or _G.issecretvalue(endTime) or _G.issecretvalue(duration)
                end,
                Reset = function(self)
                    startTime = nil
                    endTime = nil
                    duration = nil
                    modRate = 1
                end,
            }
        end,
    }
end

function M.setup()
    install()
end

function M.reset()
    install()
end

return M
