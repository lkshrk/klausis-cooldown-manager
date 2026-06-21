-- luacheck: globals issecretvalue GetTime
-- AuraEventHandler — Thin dispatcher delegating to AuraCache.
--
-- Architecture (12.0+):
--   AuraCache is the single source of truth for aura state.
--   This handler processes WoW events and delegates to AuraCache methods.
--   Entry slots are derived views — no aura data stored on Entry objects.
--   DurationObjects fetched on demand at render time, never cached here.
--
-- Key 12.0+ insight (confirmed via diagnostics):
--   "target" token delivers aura data with SECRET fields for restricted units.
--   Nameplate tokens for the same physical unit have READABLE fields.
--   C_NamePlate.GetNamePlateForUnit("target") maps target → nameplate.
--   All aura reads go through resolved (nameplate) tokens.

local AuraEventHandler = KCDM.Module("AuraEventHandler")

local PENDING_INTENT_TTL = 1.5
local pairs = pairs
local type = type
local GetTime = GetTime

local scratchEntries = {}
local scratchSeen = {}
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end end

-- Find tracked entries matching a spell ID (direct + AuraMapping reverse lookup).
-- Returns scratchEntries (caller must consume before next call).
local function findEntriesForSpell(spellId)
    wipe(scratchEntries)
    wipe(scratchSeen)

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesBySpellID) ~= "function" then
        return scratchEntries
    end

    local auraMapping = KCDM.AuraMapping
    if type(auraMapping) == "table" and type(auraMapping.GetCastSpellId) == "function" then
        local castSpellId = auraMapping.GetCastSpellId(spellId)
        if castSpellId then
            local entries = dataStore.GetEntriesBySpellID(castSpellId)
            for _, entry in pairs(entries) do
                scratchEntries[#scratchEntries + 1] = entry
                scratchSeen[entry] = true
            end
        end
    end

    local direct = dataStore.GetEntriesBySpellID(spellId)
    for _, entry in pairs(direct) do
        if not scratchSeen[entry] then
            scratchEntries[#scratchEntries + 1] = entry
        end
    end

    return scratchEntries
end

local function isPendingIntentFresh(entry, spellID)
    local pi = entry.pendingIntent
    if type(pi) ~= "table" then return false end
    if pi.spellID ~= spellID then return false end
    local now = (type(GetTime) == "function" and GetTime()) or 0
    return (pi.expiresAt or 0) >= now
end

-- After cache is updated with addedAuras, check for anchor-unit attribution.
-- When a non-target, non-self unit delivers a player-cast aura that matches
-- a fresh pendingIntent, record that unit as the entry's anchor for fallback
-- display (mouseover/focus macro-cast pattern).
local function checkAnchorAttribution(unit, updateInfo)
    if unit == "player" or unit == "pet" then return end

    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end

    -- Only check addedAuras for anchor attribution
    local added = type(updateInfo) == "table" and updateInfo.addedAuras
    if type(added) ~= "table" then return end

    -- Resolve whether this unit is the current target's nameplate
    local resolved = AuraCache.ResolveUnit("target")
    if unit == "target" or unit == resolved then return end

    -- This is a non-target unit — check for pendingIntent matches
    for _, aura in ipairs(added) do
        if type(aura) == "table" then
            local spellId = aura.spellId
            if type(spellId) == "number" and not issecretvalue(spellId) then
                local entries = findEntriesForSpell(spellId)
                for _, entry in ipairs(entries) do
                    if isPendingIntentFresh(entry, spellId) then
                        entry._anchorUnit = unit
                        entry.pendingIntent = nil
                    end
                end
            end
        end
    end
end

-- Process UNIT_AURA: delegate to AuraCache, handle anchor attribution.
function AuraEventHandler.OnUnitAura(unit, updateInfo)
    if type(updateInfo) ~= "table" then return end

    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end

    -- Delegate all cache maintenance to AuraCache
    local ok, err = pcall(AuraCache.OnUnitAura, unit, updateInfo)
    if not ok then
        KCDM.Error.LogError("AuraEventHandler.OnUnitAura.cache", tostring(err))
    end

    -- Anchor attribution for mouseover/focus macro casts
    if not updateInfo.isFullUpdate then
        ok, err = pcall(checkAnchorAttribution, unit, updateInfo)
        if not ok then
            KCDM.Error.LogError("AuraEventHandler.OnUnitAura.anchor", tostring(err))
        end
    end

    KCDM.Events.RequestRefresh()
end

-- Target changed: resolve the new target's nameplate and update alias.
-- Primary: C_NamePlate.GetNamePlateForUnit (fast, may return nil on restricted units).
-- Fallback: match target's auraInstanceIDs against cached nameplates. Instance
-- IDs are NeverSecret — always readable even for restricted units.
function AuraEventHandler.OnTargetChanged()
    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end

    -- Try direct resolution first
    local resolved = AuraCache.ResolveUnit("target")

    if resolved ~= "target" then
        local ok, err = pcall(AuraCache.RebuildUnit, resolved)
        if not ok then
            KCDM.Error.LogError("AuraEventHandler.OnTargetChanged.rebuild", tostring(err))
        end
        AuraCache.AliasUnit("target", resolved)
        KCDM.Events.RequestRefresh()
        return
    end

    -- Can't resolve via GetNamePlateForUnit (restricted). Signal that we're
    -- waiting for the engine to fire UNIT_AURA isFullUpdate on the new target's
    -- nameplate — TryResolveTargetFromFullUpdate will pick it up.
    AuraCache.BeginTargetResolution()
    -- Clear stale alias so duration shows blank until the new nameplate resolves.
    AuraCache.AliasUnit("target", "target")

    KCDM.Events.RequestRefresh()
end

-- Nameplate added: if it's the current target, rebuild target cache.
function AuraEventHandler.OnNamePlateAdded(unit)
    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end

    local resolved = AuraCache.ResolveUnit("target")
    if resolved == unit then
        AuraCache.InvalidateUnit("target")
        local ok, err = pcall(AuraCache.RebuildUnit, resolved)
        if not ok then
            KCDM.Error.LogError("AuraEventHandler.OnNamePlateAdded.rebuild", tostring(err))
        end
        AuraCache.AliasUnit("target", resolved)
        KCDM.Events.RequestRefresh()
    end
end

-- Nameplate removed: invalidate its cache.
function AuraEventHandler.OnNamePlateRemoved(unit)
    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end
    AuraCache.InvalidateUnit(unit)
end

-- Full requery: login, /reload, PLAYER_ENTERING_WORLD.
function AuraEventHandler.RequeryAllTrackedUnits()
    local AuraCache = KCDM.AuraCache
    if not AuraCache then return end

    local ok, err = pcall(AuraCache.RebuildUnit, "player")
    if not ok then
        KCDM.Error.LogError("AuraEventHandler.Requery.player", tostring(err))
    end

    local resolved = AuraCache.ResolveUnit("target")
    ok, err = pcall(AuraCache.RebuildUnit, resolved)
    if not ok then
        KCDM.Error.LogError("AuraEventHandler.Requery.target", tostring(err))
    end

    if resolved ~= "target" then
        AuraCache.AliasUnit("target", resolved)
    end
end

-- UNIT_SPELLCAST_SENT: set pendingIntent for cast→aura correlation.
-- spellID from UNIT_SPELLCAST_SENT is documented "NOT secret" — always a real
-- number. Do NOT gate on issecretvalue: the value may be tainted (issecretvalue
-- returns true) but is still usable. Tainted ≠ secret for event parameters.
function AuraEventHandler.OnSpellCastSent(spellID)
    if type(spellID) ~= "number" then return end

    local AuraCache = KCDM.AuraCache
    if type(AuraCache) == "table" and type(AuraCache.CacheSpellType) == "function" then
        AuraCache.CacheSpellType(spellID)
    end

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesBySpellID) ~= "function" then
        return
    end
    local entries = dataStore.GetEntriesBySpellID(spellID)
    if type(entries) ~= "table" then return end
    local now = (type(GetTime) == "function" and GetTime()) or 0
    for _, entry in pairs(entries) do
        local pi = entry.pendingIntent
        if type(pi) == "table" then
            pi.spellID = spellID
            pi.expiresAt = now + PENDING_INTENT_TTL
        else
            entry.pendingIntent = { spellID = spellID, expiresAt = now + PENDING_INTENT_TTL }
        end
    end
end

KCDM.AuraEventHandler = AuraEventHandler
