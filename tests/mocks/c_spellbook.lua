local M = {}

local stateRef = {}

local function ensureState(state)
    state.spellBookItems = state.spellBookItems or {}
    state.spellBookItemsByBank = state.spellBookItemsByBank or {}
    state.spellKnown = state.spellKnown or {}
    state.baseSpellOverrides = state.baseSpellOverrides or {}
    state.petSpellAutoCast = state.petSpellAutoCast or {}
end

local function getPetBank()
    local enumApi = rawget(_G, "Enum")
    local bankApi = type(enumApi) == "table" and enumApi.SpellBookSpellBank or nil
    if type(bankApi) == "table" and type(bankApi.Pet) == "number" then
        return bankApi.Pet
    end
    return 1
end

local function getSpellItemTypeDefault()
    local enumApi = rawget(_G, "Enum")
    local itemTypeApi = type(enumApi) == "table" and enumApi.SpellBookItemType or nil
    if type(itemTypeApi) == "table" and type(itemTypeApi.Spell) == "number" then
        return itemTypeApi.Spell
    end
    return 1
end

local function resolveItems(bank)
    if type(stateRef.spellBookItemsByBank[bank]) == "table" then
        return stateRef.spellBookItemsByBank[bank]
    end
    return stateRef.spellBookItems
end

local function getSpellBookItem(index, bank)
    if type(index) ~= "number" then
        return nil
    end

    local items = resolveItems(bank)
    local info = items[index]
    if type(info) == "function" then
        info = info(index, bank)
    end

    if type(info) ~= "table" then
        return nil
    end

    return info
end

local function normalizeSpellBookItem(info)
    if type(info) ~= "table" then
        return nil
    end

    return {
        actionID = type(info.actionID) == "number" and info.actionID or 0,
        spellID = type(info.spellID) == "number" and info.spellID or nil,
        itemType = type(info.itemType) == "number" and info.itemType or getSpellItemTypeDefault(),
        name = type(info.name) == "string" and info.name or "",
        isPassive = info.isPassive == true,
    }
end

local function install()
    _G.C_SpellBook = {
        HasPetSpells = function()
            local petBank = getPetBank()
            local configured = stateRef.numPetSpells
            local numPetSpells
            if type(configured) == "number" then
                numPetSpells = configured
            else
                numPetSpells = #resolveItems(petBank)
            end
            return numPetSpells, stateRef.petNameToken
        end,

        GetSpellBookItemInfo = function(index, bank)
            return normalizeSpellBookItem(getSpellBookItem(index, bank))
        end,

        GetSpellBookItemName = function(index, bank)
            local info = _G.C_SpellBook.GetSpellBookItemInfo(index, bank)
            if type(info) ~= "table" then
                return nil
            end
            return info.name
        end,

        GetSpellBookItemAutoCast = function(index, bank)
            local info = getSpellBookItem(index, bank)
            if type(info) ~= "table" then
                return false, false
            end
            return info.autoCastAllowed == true, info.autoCastEnabled == true
        end,

        IsSpellKnown = function(spellID, bank)
            local data = stateRef.spellKnown[spellID]
            if type(data) == "function" then
                return data(spellID, bank)
            end
            return data == true
        end,

        FindBaseSpellByID = function(spellID)
            for baseID, overrideID in pairs(stateRef.baseSpellOverrides) do
                if overrideID == spellID then
                    return baseID
                end
            end
            return spellID
        end,

        FindSpellOverrideByID = function(spellID)
            local override = stateRef.baseSpellOverrides[spellID]
            if override ~= nil then
                return override
            end
            return spellID
        end,

        GetPetSpellAutoCastBySpellID = function(spellID)
            if type(spellID) ~= "number" then
                return nil, nil
            end
            local data = stateRef.petSpellAutoCast and stateRef.petSpellAutoCast[spellID]
            if type(data) == "table" then
                return data.allowed, data.enabled
            end
            return nil, nil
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
    stateRef.numPetSpells = nil
    stateRef.petNameToken = nil
    stateRef.spellBookItems = {}
    stateRef.spellBookItemsByBank = {}
    stateRef.spellKnown = {}
    stateRef.baseSpellOverrides = {}
    stateRef.petSpellAutoCast = {}
    install()
end

return M
