local M = {}

local stateRef = {}

local function ensureState(state)
    state.timerCalls = state.timerCalls or {}
    if state.timerRunCallbacksImmediately == nil then
        state.timerRunCallbacksImmediately = false
    end
end

local function install()
    _G.C_Timer = {
        After = function(delay, callback)
            local call = {
                delay = delay,
                callback = callback,
            }
            stateRef.timerCalls[#stateRef.timerCalls + 1] = call

            if stateRef.timerRunCallbacksImmediately == true and type(callback) == "function" then
                callback()
            end
        end,
    }
end

function M.setup(state)
    stateRef = state or {}
    ensureState(stateRef)
    install()
end

function M.reset(state)
    stateRef = state or stateRef or {}
    stateRef.timerCalls = {}
    stateRef.timerRunCallbacksImmediately = false
    install()
end

function M.runNext()
    local call = stateRef.timerCalls[1]
    if type(call) ~= "table" then
        return false
    end

    table.remove(stateRef.timerCalls, 1)
    if type(call.callback) == "function" then
        call.callback()
    end
    return true
end

function M.runAll()
    while M.runNext() do
    end
end

return M
