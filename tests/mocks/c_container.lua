local M = {}

local stateRef = {}

local function ensureState(state)
    state.containerBags = state.containerBags or {}
end

local function install()
    _G.C_Container = {
        GetContainerNumSlots = function(bagID)
            local bag = stateRef.containerBags[bagID]
            if type(bag) ~= "table" then
                return 0
            end

            local maxSlot = 0
            for slotIndex in pairs(bag) do
                if type(slotIndex) == "number" and slotIndex > maxSlot then
                    maxSlot = slotIndex
                end
            end

            return maxSlot
        end,

        GetContainerItemInfo = function(bagID, slotIndex)
            local bag = stateRef.containerBags[bagID]
            if type(bag) ~= "table" then
                return nil
            end

            return bag[slotIndex]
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
    stateRef.containerBags = {}
    install()
end

return M
