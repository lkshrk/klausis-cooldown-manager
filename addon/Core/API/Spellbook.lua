local Spellbook = KCDM.Module("Spellbook")

local Secret = KCDM.Secret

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

function Spellbook.ResolveSpellBookSpellID(_, info)
    if type(info) ~= "table" then
        return
    end

    local rawSpellID = info.spellID
    local actionID = info.actionID
    local candidateID = rawSpellID
    if type(candidateID) ~= "number" or (not Secret.Is(candidateID) and candidateID <= 0) then
        candidateID = actionID
    end

    if type(candidateID) ~= "number" or Secret.Is(candidateID) or candidateID <= 0 then
        return
    end

    return candidateID
end

function Spellbook.GetNumSkillLines()
    return safeCall("C_SpellBook", "GetNumSpellBookSkillLines")
end

function Spellbook.GetSkillLineInfo(index)
    if type(index) ~= "number" then
        return
    end

    local info = safeCall("C_SpellBook", "GetSpellBookSkillLineInfo", index)
    if type(info) ~= "table" then
        return
    end
    return info
end

function Spellbook.GetItemInfo(index, bank)
    if type(index) ~= "number" then
        return
    end

    local info = safeCall("C_SpellBook", "GetSpellBookItemInfo", index, bank)
    if type(info) ~= "table" then
        return
    end
    return info
end

function Spellbook.HasPetSpells()
    return safeCall("C_SpellBook", "HasPetSpells")
end

function Spellbook.GetPetSpellBookItemInfo(index)
    local enumApi = _G.Enum
    local spellBookBankApi = type(enumApi) == "table" and enumApi.SpellBookSpellBank or nil
    local petBank = type(spellBookBankApi) == "table" and spellBookBankApi.Pet or 1
    return Spellbook.GetItemInfo(index, petBank)
end

function Spellbook.GetPetSpellAutoCastBySpellID(spellID)
    if type(spellID) ~= "number" then
        return nil, nil
    end
    return safeCall("C_SpellBook", "GetPetSpellAutoCastBySpellID", spellID)
end

KCDM.Spellbook = Spellbook
