local addonName, KCDM = ...

KCDM = KCDM or _G.KCDM or {}
_G.KCDM = KCDM

KCDM.addonName = addonName or "KCDM"
KCDM.version = KCDM.version or 1

KCDM.Module = KCDM.Module or function(name)
    local mod = KCDM[name]
    if not mod then
        mod = {}
        KCDM[name] = mod
    end
    return mod
end
