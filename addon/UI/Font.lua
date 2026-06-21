local UI = KCDM.Module("UI")
local internal = UI._internal or {}

local function getLSM()
    local stub = rawget(_G, "LibStub")
    if not stub then return end
    local ok, lsm = pcall(stub, stub, "LibSharedMedia-3.0", true)
    if ok and lsm then return lsm end
end

function internal.GetFontNameFromStoredValue(value)
    if type(value) ~= "string" or value == "" then
        return
    end

    local lsm = getLSM()

    if lsm and lsm:IsValid("font", value) then
        return value
    end

    local hash = lsm and lsm:HashTable("font")
    if type(hash) ~= "table" then
        return
    end

    for name, path in pairs(hash) do
        if path == value then
            return name
        end
    end

    return
end

function internal.GetFontValues(storedValue)
    local values = {}
    local lsm = getLSM()
    local names = lsm and lsm:List("font") or {}
    for _, name in ipairs(names) do
        values[name] = name
    end

    local normalized = internal.GetFontNameFromStoredValue(storedValue)
    if normalized and values[normalized] == nil then
        values[normalized] = normalized
    end

    return values
end

function internal.GetFontChoice(storedValue)
    local normalized = internal.GetFontNameFromStoredValue(storedValue)
    if normalized then
        return normalized
    end

    local lsm = getLSM()
    return (lsm and lsm:GetDefault("font")) or storedValue
end

UI._internal = internal
KCDM.UI = UI
