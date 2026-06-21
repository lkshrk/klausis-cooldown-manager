local internal = KCDM.Module("ProfileInternal")

local Shared = internal.Shared or {}

function Shared.DeepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end

    local copy = {}
    seen[value] = copy

    for k, v in pairs(value) do
        copy[Shared.DeepCopy(k, seen)] = Shared.DeepCopy(v, seen)
    end

    local mt = getmetatable(value)
    if mt ~= nil then
        setmetatable(copy, Shared.DeepCopy(mt, seen))
    end

    return copy
end

internal.Shared = Shared
