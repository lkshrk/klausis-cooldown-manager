local Aura = KCDM.Module("Aura")

function Aura.GetDataByInstanceID(unit, auraInstanceID)
    if type(auraInstanceID) == "nil" then
        return
    end

    local C_UnitAuras = _G.C_UnitAuras
    if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByAuraInstanceID) ~= "function" then
        return
    end

    local ok, auraData = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit or "target", auraInstanceID)
    if not ok or not auraData then
        return
    end

    return auraData
end

function Aura.GetDuration(unit, auraInstanceID)
    local C_UnitAuras = _G.C_UnitAuras
    if not C_UnitAuras or type(C_UnitAuras.GetAuraDuration) ~= "function" then
        return
    end

    local resolvedUnit = unit or "target"
    local ok, durObj = pcall(C_UnitAuras.GetAuraDuration, resolvedUnit, auraInstanceID)
    if not ok then
        return
    end

    return durObj
end

-- Secret-safe stack display for restricted enemy auras (12.0+).
-- C_UnitAuras.GetAuraApplicationDisplayCount returns a string that
-- FontString:SetText renders (applies SecretAspect.Text); only GetText()
-- becomes secret. This is the canonical path used by Plater/oUF/Cell for
-- player-cast debuff stacks under SecretArguments.
-- minCount: hide below this value (typically 1 to show any stack, 2 to skip 1-stacks).
-- maxCount: display cap.
function Aura.GetApplicationDisplayCount(unit, auraInstanceID, minCount, maxCount)
    if type(auraInstanceID) == "nil" then
        return
    end

    local C_UnitAuras = _G.C_UnitAuras
    if not C_UnitAuras or type(C_UnitAuras.GetAuraApplicationDisplayCount) ~= "function" then
        return
    end

    local resolvedUnit = unit or "target"
    local ok, text = pcall(
        C_UnitAuras.GetAuraApplicationDisplayCount,
        resolvedUnit, auraInstanceID, minCount or 1, maxCount or 999
    )
    if not ok then
        return
    end

    return text
end

KCDM.Aura = Aura
