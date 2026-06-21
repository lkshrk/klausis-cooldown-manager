local Visibility = KCDM.Module("Visibility")

function Visibility.IsMounted()
    local fn = _G.IsMounted
    if type(fn) ~= "function" then return false end
    return fn() == true
end

function Visibility.IsInVehicle()
    local fn = _G.UnitInVehicle
    if type(fn) == "function" and fn("player") then
        return true
    end
    fn = _G.HasVehicleUI
    if type(fn) == "function" and fn() then
        return true
    end
    return false
end

function Visibility.IsMountedOrInVehicle()
    return Visibility.IsMounted(), Visibility.IsInVehicle()
end

function Visibility.InCombat()
    local fn = _G.UnitAffectingCombat
    if type(fn) ~= "function" then return false end
    return fn("player") == true
end

function Visibility.InCombatLockdown()
    local fn = _G.InCombatLockdown
    if type(fn) ~= "function" then return false end
    return fn() == true
end

function Visibility.HasTarget()
    local fn = _G.UnitExists
    if type(fn) ~= "function" then return false end
    return fn("target") == true
end

function Visibility.CheckMode(mode)
    if mode == "never" then
        return false
    end

    if mode == "withTarget" then
        if not Visibility.HasTarget() and not Visibility.InCombat() then
            return false
        end
    elseif mode == "inCombat" then
        if not Visibility.InCombat() then
            return false
        end
    end

    return true
end

KCDM.Visibility = Visibility
