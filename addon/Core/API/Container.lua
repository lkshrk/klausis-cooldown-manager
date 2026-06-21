local Container = KCDM.Module("Container")

local function safeAPICall(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then return nil end
    return result
end

local function safeCall(ns, method, ...)
    local api = _G[ns]
    if type(api) ~= "table" or type(api[method]) ~= "function" then
        return
    end
    return safeAPICall(api[method], ...)
end

function Container.GetNumSlots(bagID)
    return safeCall("C_Container", "GetContainerNumSlots", bagID)
end

function Container.GetItemInfo(bagID, slotIndex)
    return safeCall("C_Container", "GetContainerItemInfo", bagID, slotIndex)
end

function Container.GetInventoryItemID(unit, slotID)
    local fn = _G.GetInventoryItemID
    if type(fn) ~= "function" then
        return
    end
    return safeAPICall(fn, unit, slotID)
end

KCDM.Container = Container
