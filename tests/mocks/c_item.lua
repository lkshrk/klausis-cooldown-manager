local M = {}

local stateRef = {}

local function ensureState(state)
    state.itemCooldowns = state.itemCooldowns or {}
    state.itemIcons = state.itemIcons or {}
    state.itemCounts = state.itemCounts or {}
    state.itemNames = state.itemNames or {}
    state.itemSpells = state.itemSpells or {}
end

local function install()
    _G.C_Item = {
        -- Returns 3 values: startTimeSeconds, durationSeconds, enableCooldownTimer
        GetItemCooldown = function(itemID)
            local data = stateRef.itemCooldowns[itemID]
            if type(data) == "function" then
                data = data(itemID)
            end

            if data == nil then
                data = stateRef.itemDefaultCooldown
            end

            if data == nil then
                return 0, 0, false
            end

            if type(data) == "table" then
                local startTime = type(data.startTime) == "number" and data.startTime or 0
                local duration = type(data.duration) == "number" and data.duration or 0
                local enable = data.enableCooldownTimer
                if enable == nil then enable = data.isEnabled end -- test compat
                if enable == nil then enable = true end
                if type(enable) == "number" then enable = enable ~= 0 end
                return startTime, duration, enable == true
            end

            return 0, 0, false
        end,

        GetItemIconByID = function(itemID)
            return stateRef.itemIcons[itemID]
        end,

        GetItemNameByID = function(itemID)
            return stateRef.itemNames[itemID]
        end,

        GetItemCount = function(itemID, includeBank, includeUses, includeReagentBank, includeAccountBank)
            local data = stateRef.itemCounts[itemID]
            if type(data) == "function" then
                return data(itemID, includeBank, includeUses, includeReagentBank, includeAccountBank)
            end

            if includeUses == true then
                if type(data) == "table" and type(data.uses) == "number" then
                    return data.uses
                end

                return 1
            end

            if type(data) == "table" and type(data.count) == "number" then
                return data.count
            end

            if type(data) == "number" then
                return data
            end

            return 0
        end,

        GetItemSpell = function(itemID)
            local spellName = stateRef.itemSpells[itemID]
            if spellName then
                return spellName, itemID
            end
            return nil
        end,

        GetItemInfo = function(itemID)
            if type(itemID) ~= "number" then
                return nil
            end
            local itemName = stateRef.itemNames[itemID]
            if type(itemName) ~= "string" or itemName == "" then
                return nil
            end
            return itemName, nil, nil, nil, nil, nil, nil, 1, nil, stateRef.itemIcons[itemID]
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
    stateRef.itemCooldowns = {}
    stateRef.itemIcons = {}
    stateRef.itemCounts = {}
    stateRef.itemNames = {}
    stateRef.itemSpells = {}
    stateRef.itemDefaultCooldown = nil
    install()
end

return M
