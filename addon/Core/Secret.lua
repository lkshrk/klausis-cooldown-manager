local Secret = KCDM.Module("Secret")

function Secret.Is(v)
    return _G.issecretvalue(v)
end

function Secret.IsPublicNonEmptyString(v)
    if type(v) ~= "string" then
        return false
    end
    if _G.issecretvalue(v) then
        return false
    end
    return v ~= ""
end

KCDM.Secret = Secret
