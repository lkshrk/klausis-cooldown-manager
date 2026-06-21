local Query = KCDM.Module("Query")

function Query.GetSpellCooldown(spellID, trackedChargeSpellID)
    if type(spellID) ~= "number" then
        return { ok = false }
    end

    local api = KCDM.ApiService
    if not api then
        return { ok = false }
    end

    local cooldownResult = api.GetSpellCooldown(spellID)
    if not cooldownResult or not cooldownResult.ok then
        return { ok = false }
    end

    local result = {
        ok = true,
        cooldownTiming = cooldownResult.cooldownTiming,
        charges = nil,
    }

    if result.ok then
        local charges = api.GetCharges(spellID, trackedChargeSpellID, false)
        if charges then
            result.charges = { current = charges }
        end
    end

    return result
end

function Query.GetItemCooldown(itemID)
    if type(itemID) ~= "number" then
        return { ok = false }
    end

    local api = KCDM.ApiService
    if not api then
        return { ok = false }
    end

    local result = api.GetItemCooldown(itemID)
    if not result then
        return { ok = false }
    end

    local charges = nil
    local count = api.GetItemCount and api.GetItemCount(itemID)
    if count ~= nil then
        charges = { current = count }
    end

    return {
        ok = result.ok or false,
        cooldownTiming = {
            startTime = result.startTime,
            duration = result.duration,
            modRate = 1,
            enabled = result.enabled,
            isActive = result.isActive,
            durationObject = result.durationObject,
        },
        charges = charges,
    }
end

function Query.GetSpellAutoCast(spellID, unit)
    if type(spellID) ~= "number" then
        return nil, nil
    end

    local api = KCDM.ApiService
    if not api then
        return nil, nil
    end

    if unit == "pet" then
        return api.GetPetSpellAutoCastBySpellID(spellID)
    end

    return api.GetSpellAutoCast(spellID)
end

KCDM.Query = Query
