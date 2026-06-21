local Item = KCDM.Module("Item")

local Duration = KCDM.Duration
local Secret = KCDM.Secret
local itemMetaCache = {}
local ITEMS_USING_USES_COUNT = {
    [5512] = true,
    [224464] = true,
}

local function shouldUseChargesCount(itemID)
    return type(itemID) == "number" and ITEMS_USING_USES_COUNT[itemID] == true or false
end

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

local function normalizeEnabled(value)
    if type(value) == "number" then
        return value ~= 0
    end
    return value
end

local function computeCooldownActive(startTime, duration, enabled)
    if enabled == false then
        return false
    end

    if type(startTime) ~= "number" or Secret.Is(startTime) then
        return false
    end

    if type(duration) ~= "number" or Secret.Is(duration) then
        return false
    end

    return startTime > 0 and duration > 0
end

local function recordItemMeta(itemID, itemStackCount)
    if type(itemID) ~= "number" or type(itemStackCount) ~= "number" then
        return
    end

    if Secret.Is(itemStackCount) then
        return
    end

    itemMetaCache[itemID] = {
        maxStack = itemStackCount,
    }
end

function Item.GetCooldown(itemID)
    if type(itemID) ~= "number" then
        return { ok = false }
    end

    local C_Item = _G.C_Item
    if not C_Item or type(C_Item.GetItemCooldown) ~= "function" then
        return { ok = false }
    end

    local result = {
        ok = false,
        startTime = nil,
        duration = nil,
        modRate = 1,
        enabled = nil,
        isActive = false,
        durationObject = Duration.CreateZero(),
    }

    local ok, startTime, duration, enable = pcall(C_Item.GetItemCooldown, itemID)
    if ok then
        local normalizedEnable = normalizeEnabled(enable)
        result.ok = true
        result.startTime = startTime
        result.duration = duration
        result.enabled = normalizedEnable
        result.isActive = computeCooldownActive(startTime, duration, normalizedEnable)
        result.durationObject = result.isActive and Duration.CreateFromStart(startTime, duration, 1)
            or Duration.CreateZero()
    end

    return result
end

function Item.GetInfo(itemID)
    if type(itemID) ~= "number" then
        return
    end

    local C_Item = _G.C_Item
    if not C_Item or type(C_Item.GetItemInfo) ~= "function" then
        return
    end

    local ok, itemName, itemLink, itemQuality, itemLevel, itemMinLevel,
          itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture,
          sellPrice, classID, subclassID, bindType, expansionID, setID,
          isCraftingReagent, itemDescription = pcall(C_Item.GetItemInfo, itemID)

    if not ok then
        return
    end

    recordItemMeta(itemID, itemStackCount)

    return {
        itemName = itemName,
        itemLink = itemLink,
        itemQuality = itemQuality,
        itemLevel = itemLevel,
        itemMinLevel = itemMinLevel,
        itemType = itemType,
        itemSubType = itemSubType,
        itemStackCount = itemStackCount,
        itemEquipLoc = itemEquipLoc,
        itemTexture = itemTexture,
        sellPrice = sellPrice,
        classID = classID,
        subclassID = subclassID,
        bindType = bindType,
        expansionID = expansionID,
        setID = setID,
        isCraftingReagent = isCraftingReagent,
        itemDescription = itemDescription,
    }
end

function Item.GetIconByID(itemID)
    local info = Item.GetInfo(itemID)
    if type(info) == "table" then
        return info.itemTexture
    end
    return safeCall("C_Item", "GetItemIconByID", itemID)
end

function Item.GetNameByID(itemID)
    local info = Item.GetInfo(itemID)
    if type(info) == "table" then
        return info.itemName
    end
    return safeCall("C_Item", "GetItemNameByID", itemID)
end

function Item.GetMaxStack(itemID)
    if type(itemID) ~= "number" then
        return
    end

    local meta = itemMetaCache[itemID]
    if type(meta) == "table" and type(meta.maxStack) == "number" then
        return meta.maxStack
    end

    local info = Item.GetInfo(itemID)
    if type(info) ~= "table" then
        return
    end

    meta = itemMetaCache[itemID]
    if type(meta) == "table" and type(meta.maxStack) == "number" then
        return meta.maxStack
    end

    local maxStackSize = Item.GetMaxStackSizeByID(itemID)
    if type(maxStackSize) == "number" then
        recordItemMeta(itemID, maxStackSize)
        return maxStackSize
    end

    return
end

function Item.IsStackable(itemID)
    local maxStack = Item.GetMaxStack(itemID)
    if type(maxStack) ~= "number" then
        return
    end

    return maxStack > 1
end

function Item.UsesChargesCount(itemID)
    return shouldUseChargesCount(itemID)
end

function Item.ShouldShowDisplayCount(itemID, count)
    if count == nil then
        return false
    end

    if Secret.Is(count) then
        return true
    end

    if type(count) ~= "number" then
        return false
    end

    if count == 0 then
        return false
    end

    if shouldUseChargesCount(itemID) then
        return true
    end

    local isStackable = Item.IsStackable(itemID)
    if isStackable == false then
        return false
    end

    return true
end

function Item.GetMaxStackSizeByID(itemID)
    if type(itemID) ~= "number" then
        return
    end

    local C_Item = _G.C_Item
    if not C_Item or type(C_Item.GetItemMaxStackSizeByID) ~= "function" then
        return
    end

    local ok, stackSize = pcall(C_Item.GetItemMaxStackSizeByID, itemID)
    if ok and type(stackSize) == "number" and not Secret.Is(stackSize) then
        return stackSize
    end

    return
end

function Item.GetSpell(itemID)
    return safeCall("C_Item", "GetItemSpell", itemID)
end

function Item.IsUsable(itemID)
    local C_Item = _G.C_Item
    if not C_Item or type(C_Item.IsUsableItem) ~= "function" then
        return nil, nil
    end

    local ok, usable, noMana = pcall(C_Item.IsUsableItem, itemID)
    if ok then
        return usable, noMana
    end
    return nil, nil
end

function Item.GetCount(itemID, includeBank, includeUses, includeReagentBank)
    local C_Item = _G.C_Item
    if not C_Item or type(C_Item.GetItemCount) ~= "function" then
        return 0
    end

    local usesFlag = includeUses
    if usesFlag == nil then
        usesFlag = shouldUseChargesCount(itemID)
    end

    local ok, count = pcall(C_Item.GetItemCount, itemID, includeBank, usesFlag, includeReagentBank)
    if ok and type(count) == "number" and not Secret.Is(count) then
        return count
    end
    return 0
end

function Item.RequestLoadItemDataByID(itemID)
    local C_Item = _G.C_Item
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
end

KCDM.Item = Item
