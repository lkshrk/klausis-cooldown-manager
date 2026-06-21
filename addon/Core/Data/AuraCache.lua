-- luacheck: globals issecretvalue C_UnitAuras C_NamePlate
-- AuraCache — Per-unit-token aura cache. Single source of truth for aura state.
--
-- Architecture (TMW-inspired, adapted for KCDM):
--   data[unit] = {
--       instances = { [auraInstanceID] = auraRecord },
--       bySpell   = { [spellId] = { [auraInstanceID] = true } },
--   }
--
-- auraRecord = {
--     auraInstanceID,
--     spellId       (number|nil — nil when secret),
--     isMine        (boolean|nil — nil when secret),
--     applications  (forwarded opaquely),
--     sourceUnit    (unit token that delivered the data),
--     isHelpful     (boolean|nil — filter classification for type matching),
-- }
--
-- DurationObjects are NOT stored. Fetched on demand at render time via
-- KCDM.Aura.GetDuration(resolvedUnit, instanceID). Re-fetch every render
-- pass, never cache across events (Plater pattern).
--
-- Secret-safe: issecretvalue guards on all field reads.
-- IsAuraFilteredOutByInstanceID for filter classification (Plater/TMW pattern).
-- GetAuraDataByIndex loop for full scans (BigDebuffs pattern — not ForEachAura).

local AuraCache = KCDM.Module("AuraCache")

local pairs = pairs
local ipairs = ipairs
local type = type
local pcall = pcall
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end end
local sub = string.sub

local data = {}
local aliases = {}  -- aliases["target"] = "nameplate4" — resolved unit mapping
local pendingTargetResolution = false  -- set by OnTargetChanged, consumed by OnUnitAura
-- Session-wide set of tracked spellIDs the player has cast. Populated by
-- inferSpellFromPendingCasts. Used by RebuildUnit to re-identify player-cast
-- auras on target swap without requiring a fresh pendingIntent.
local castSpellHistory = {}  -- castSpellHistory[spellID] = true
local RESOLVE_UNITS = { "target", "softenemy" }
local scratchKnownSpellIds = {}
local scratchKnownIsMine = {}
local scratchPendingEntries = {}
local ENTRY_TYPES = { "spell" }
local PLAYER_FILTERS = { "HARMFUL|PLAYER", "HELPFUL|PLAYER" }

local function isPlayerCast(record)
    if record == nil then return false end
    -- isMine == true means definitely ours. isMine == nil means secret
    -- (might be ours — under |PLAYER filter, likely is). Accept both.
    if record.isMine == false then return false end
    return true
end

-- Spell type cache: true = helpful, false = harmful. Populated out of combat
-- when C_Spell APIs return readable values. Survives into combat where those
-- APIs return secret.
local spellTypeCache = {}  -- spellTypeCache[spellID] = boolean

local function cacheSpellType(spellID)
    if spellTypeCache[spellID] ~= nil then return end
    local C_S = _G.C_Spell
    if type(C_S) ~= "table" then return end
    if type(C_S.IsSpellHelpful) == "function" then
        local ok, val = pcall(C_S.IsSpellHelpful, spellID)
        if ok and type(val) == "boolean" and not issecretvalue(val) then
            spellTypeCache[spellID] = val
            return
        end
    end
    if type(C_S.IsSpellHarmful) == "function" then
        local ok, val = pcall(C_S.IsSpellHarmful, spellID)
        if ok and type(val) == "boolean" and not issecretvalue(val) then
            spellTypeCache[spellID] = not val
            return
        end
    end
end

-- Check if a spell's helpful/harmful type matches the aura filter result.
-- Uses cached type when live API returns secret (combat). Rejects mismatches
-- so harmful auras can't be assigned to helpful spells and vice versa.
local function isSpellTypeMatch(spellID, auraIsHelpful)
    if auraIsHelpful == nil then return true end

    local cached = spellTypeCache[spellID]
    if cached ~= nil then
        return cached == auraIsHelpful
    end

    cacheSpellType(spellID)
    cached = spellTypeCache[spellID]
    if cached ~= nil then
        return cached == auraIsHelpful
    end

    return true
end

-- Pre-cache spell type for a spellID. Called from event handlers when
-- spellID is known-readable (UNIT_SPELLCAST_SENT, out-of-combat).
function AuraCache.CacheSpellType(spellID)
    if type(spellID) == "number" then
        cacheSpellType(spellID)
    end
end

local function wipeUnit(unitData)
    for k in pairs(unitData.instances) do
        unitData.instances[k] = nil
    end
    for k in pairs(unitData.bySpell) do
        unitData.bySpell[k] = nil
    end
end

local function getOrCreateUnit(unit)
    local unitData = data[unit]
    if not unitData then
        unitData = { instances = {}, bySpell = {} }
        data[unit] = unitData
    end
    return unitData
end

-- Process a single AuraData table into the cache.
-- Common path for both full-scan (RebuildUnit) and addedAuras (OnUnitAura).
-- When updating an EXISTING record, preserves previously-known fields
-- (spellId, isMine) if the new data has SECRET values. This is critical:
-- addedAuras delivers readable spellId on first application, but subsequent
-- GetAuraDataByAuraInstanceID calls (updatedAuraInstanceIDs path) return
-- SECRET spellId for the same aura on restricted units.
local function processAuraData(unitData, aura, unit, filterIsHelpful)
    if type(aura) ~= "table" then return end

    local instanceID = aura.auraInstanceID
    if instanceID == nil then return end

    -- 12.0+ secret values lie about type() — secret booleans report type=="boolean"
    -- but throw on comparison. issecretvalue is the only safe check.
    local spellId = aura.spellId
    local spellIdReadable = type(spellId) == "number" and not issecretvalue(spellId)

    local fromPlayer = aura.isFromPlayerOrPlayerPet
    local fromPlayerSecret = issecretvalue(fromPlayer)

    -- Reject definitely-not-ours: readable false → skip. Secret → continue (might be ours).
    if not fromPlayerSecret and fromPlayer ~= true then return end

    -- Resolve isHelpful: prefer AuraData field, fall back to filter hint from RebuildUnit
    local isHelpful = filterIsHelpful
    local auraIsHelpful = aura.isHelpful
    if auraIsHelpful ~= nil and not issecretvalue(auraIsHelpful) then
        isHelpful = auraIsHelpful == true
    end

    -- Preserve known fields from existing record when new data is secret
    local existing = unitData.instances[instanceID]
    local resolvedSpellId = spellIdReadable and spellId or (existing and existing.spellId or nil)
    local resolvedIsMine = (not fromPlayerSecret) and fromPlayer or (existing and existing.isMine or nil)

    local record = existing
    if record then
        record.spellId      = resolvedSpellId
        record.isMine       = resolvedIsMine
        record.applications = aura.applications
        record.sourceUnit   = unit
        if isHelpful ~= nil then
            record.isHelpful = isHelpful
        end
    else
        record = {
            auraInstanceID = instanceID,
            spellId        = resolvedSpellId,
            isMine         = resolvedIsMine,
            applications   = aura.applications,
            sourceUnit     = unit,
            isHelpful      = isHelpful,
        }
        unitData.instances[instanceID] = record
    end

    -- Update bySpell index
    if resolvedSpellId then
        local bySpell = unitData.bySpell
        if not bySpell[resolvedSpellId] then
            bySpell[resolvedSpellId] = {}
        end
        bySpell[resolvedSpellId][instanceID] = true
    end
end

-- Infer spellId for secret-spellId records from recent cast history.
-- On restricted units, addedAuras have SECRET spellId — only auraInstanceID
-- is readable. We correlate by timing: UNIT_SPELLCAST_SENT sets pendingIntent
-- on tracked entries. When a new aura appears with secret spellId, we match
-- it to the entry with the freshest pendingIntent for a tracked spell.
-- Called after processAuraData for addedAuras.
local function inferSpellFromPendingCasts(unitData, addedAuras, unit)
    if type(addedAuras) ~= "table" then return end
    -- Only infer on nameplate units.
    if type(unit) ~= "string" or sub(unit, 1, 9) ~= "nameplate" then return end
    -- Skip for hard-target nameplate — CDMBridge is authoritative for target
    -- debuffs.  Only infer for softtarget/mouseover/focus anchor units.
    local targetAlias = aliases["target"]
    if targetAlias == unit then return end

    if KCDM.Error then
        -- Count records with nil spellId
        local nilCount = 0
        for _, aura in ipairs(addedAuras) do
            if type(aura) == "table" and aura.auraInstanceID then
                local rec = unitData.instances[aura.auraInstanceID]
                if rec and not rec.spellId then nilCount = nilCount + 1 end
            end
        end
    end

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesByType) ~= "function" then
        return
    end

    local now = (type(GetTime) == "function" and GetTime()) or 0
    wipe(scratchPendingEntries)
    local pendingEntries = scratchPendingEntries
    for _, entryType in ipairs(ENTRY_TYPES) do
        local entries = dataStore.GetEntriesByType(entryType)
        for _, entry in pairs(entries) do
            local pi = entry.pendingIntent
            if type(pi) == "table" and type(pi.spellID) == "number"
                and (pi.expiresAt or 0) >= now then
                pendingEntries[#pendingEntries + 1] = entry
            end
        end
    end

    if #pendingEntries == 0 then return end

    for _, aura in ipairs(addedAuras) do
        if type(aura) == "table" then
            local instanceID = aura.auraInstanceID
            local record = instanceID and unitData.instances[instanceID]
            if record and not record.spellId then
                -- Secret spellId → verify this is player-cast via secret-safe
                -- predicate before inferring. Other players' auras also have
                -- secret spellId; without this check we'd falsely claim them.
                local isPlayerCastAura = false
                local auraIsHelpful = nil
                local C_UA = _G.C_UnitAuras
                if type(C_UA) == "table"
                    and type(C_UA.IsAuraFilteredOutByInstanceID) == "function" then
                    local fOk, isFiltered = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                        unit, instanceID, "HARMFUL|PLAYER")
                    if fOk and isFiltered == false then
                        isPlayerCastAura = true
                        auraIsHelpful = false
                    end
                    if not isPlayerCastAura then
                        fOk, isFiltered = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                            unit, instanceID, "HELPFUL|PLAYER")
                        if fOk and isFiltered == false then
                            isPlayerCastAura = true
                            auraIsHelpful = true
                        end
                    end
                end

                if isPlayerCastAura then
                    for idx, entry in ipairs(pendingEntries) do
                        local pi = entry.pendingIntent
                        if pi and (auraIsHelpful == nil or isSpellTypeMatch(pi.spellID, auraIsHelpful)) then
                            -- Skip if this spell already assigned to another aura on this unit
                            if not unitData.bySpell[pi.spellID] or not next(unitData.bySpell[pi.spellID]) then
                                record.spellId = pi.spellID
                                record.isMine = true
                                if not unitData.bySpell[pi.spellID] then
                                    unitData.bySpell[pi.spellID] = {}
                                end
                                unitData.bySpell[pi.spellID][instanceID] = true
                                castSpellHistory[pi.spellID] = true
                                -- Consume: remove from candidates so it can't match another aura
                                entry.pendingIntent = nil
                                table.remove(pendingEntries, idx)
                                local currentAlias = aliases["target"]
                                if not currentAlias or currentAlias == "target" then
                                    aliases["target"] = unit
                                end
                                break
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Remove a single aura record from cache by instanceID.
local function removeAuraRecord(unitData, instanceID)
    local record = unitData.instances[instanceID]
    if not record then return end

    -- Clean bySpell index
    if record.spellId then
        local spellBucket = unitData.bySpell[record.spellId]
        if spellBucket then
            spellBucket[instanceID] = nil
            if next(spellBucket) == nil then
                unitData.bySpell[record.spellId] = nil
            end
        end
    end

    unitData.instances[instanceID] = nil
end

-- After RebuildUnit on a target nameplate, try to identify player-cast auras
-- using the session-wide cast history. Unlike inferSpellFromPendingCasts (which
-- needs a fresh pendingIntent within 1.5s), this matches against ANY spell the
-- player has cast this session. Used on target swap where there's no fresh cast.
local function inferSpellFromCastHistory(unitData, unit)
    if type(unit) ~= "string" or sub(unit, 1, 9) ~= "nameplate" then return end
    -- Skip for hard-target nameplate — CDMBridge handles target aura identity.
    local targetAlias = aliases["target"]
    if targetAlias == unit then return end
    if not next(castSpellHistory) then return end

    local C_UA = _G.C_UnitAuras
    local hasFilterCheck = type(C_UA) == "table"
        and type(C_UA.IsAuraFilteredOutByInstanceID) == "function"
    if not hasFilterCheck then return end

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesBySpellID) ~= "function" then
        return
    end

    for instanceID, record in pairs(unitData.instances) do
        if not record.spellId then
            local isPlayerCastCheck = false
            local auraIsHelpful = nil
            local fOk, isFiltered = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                unit, instanceID, "HARMFUL|PLAYER")
            if fOk and isFiltered == false then
                isPlayerCastCheck = true
                auraIsHelpful = false
            end
            if not isPlayerCastCheck then
                fOk, isFiltered = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                    unit, instanceID, "HELPFUL|PLAYER")
                if fOk and isFiltered == false then
                    isPlayerCastCheck = true
                    auraIsHelpful = true
                end
            end

            if isPlayerCastCheck then
                for spellID in pairs(castSpellHistory) do
                    -- Skip if this spell already assigned to another aura on this unit
                    local existingBucket = unitData.bySpell[spellID]
                    if not existingBucket or not next(existingBucket) then
                        if auraIsHelpful == nil or isSpellTypeMatch(spellID, auraIsHelpful) then
                            local entries = dataStore.GetEntriesBySpellID(spellID)
                            if type(entries) == "table" and next(entries) then
                                record.spellId = spellID
                                record.isMine = true
                                if not unitData.bySpell[spellID] then
                                    unitData.bySpell[spellID] = {}
                                end
                                unitData.bySpell[spellID][instanceID] = true
                                break
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Run cast-history inference on a unit. Exposed for OnTargetChanged.
function AuraCache.InferFromCastHistory(unit)
    local ud = data[unit]
    if ud then inferSpellFromCastHistory(ud, unit) end
end

-- Resolve "target" → nameplate token. Uses multiple strategies:
-- 1. GetNamePlateForUnit("target") with includeForbidden=true
-- 2. GetNamePlateForUnit("softenemy") fallback
-- 3. Iterate all visible plates with UnitIsUnit (Plater pattern)
-- 4. Fall back to existing alias
--
-- Research confirms GetNamePlateForUnit("target") DOES work in 12.0+ (used by
-- Plater, oUF, KuiNameplates, Blizzard FrameXML). Returns nil only when target
-- has no visible nameplate (out of range, behind camera, no nameplate enabled).
function AuraCache.ResolveUnit(unit)
    if unit ~= "target" then return unit end

    local C_NP = _G.C_NamePlate

    -- Strategy 1+2: GetNamePlateForUnit with includeForbidden=true
    if type(C_NP) == "table" and type(C_NP.GetNamePlateForUnit) == "function" then
        for _, tryUnit in ipairs(RESOLVE_UNITS) do
            -- Pass true for includeForbidden (Blizzard's own code uses issecure())
            local ok, plate = pcall(C_NP.GetNamePlateForUnit, tryUnit, true)
            if ok and type(plate) == "table" then
                local npUnit = plate.namePlateUnitToken
                    or (type(plate.unitToken) == "string" and plate.unitToken)
                    or (plate.UnitFrame and plate.UnitFrame.unit)
                if type(npUnit) == "string" and npUnit ~= "" then
                    return npUnit
                end
            end
        end
    end

    -- Strategy 3: Iterate all visible nameplates, check UnitIsUnit (Plater pattern)
    if type(C_NP) == "table" and type(C_NP.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NP.GetNamePlates)
        if ok and type(plates) == "table" then
            local UnitIsUnit = _G.UnitIsUnit
            if type(UnitIsUnit) == "function" then
                for _, plate in ipairs(plates) do
                    local npUnit = plate.namePlateUnitToken
                        or (type(plate.unitToken) == "string" and plate.unitToken)
                        or (plate.UnitFrame and plate.UnitFrame.unit)
                    if type(npUnit) == "string" then
                        local uOk, isSame = pcall(UnitIsUnit, npUnit, "target")
                        if uOk and not issecretvalue(isSame) and isSame == true then
                            return npUnit
                        end
                    end
                end
            end
        end
    end

    -- Strategy 4: Fall back to existing alias
    local existing = aliases["target"]
    if existing and existing ~= "target" then
        return existing
    end

    return "target"
end

-- Called after processing addedAuras on a nameplate unit. If any added aura
-- is a tracked spell (exists in DataStore), auto-set the target alias to this
-- nameplate. Handles the 12.0+ case where C_NamePlate.GetNamePlateForUnit
-- returns nil for restricted units — we detect the target by observing which
-- nameplate receives the player's tracked auras.
-- Check if a nameplate's cache contains any tracked spells. If so, set the
-- target alias to this nameplate. Called after ANY cache mutation on a
-- nameplate unit — not just addedAuras, because nameplates often arrive with
-- isFullUpdate or updatedAuraInstanceIDs when the aura already exists.
function AuraCache.DetectTargetNameplate(unit)
    if type(unit) ~= "string" or sub(unit, 1, 9) ~= "nameplate" then return end

    -- Only auto-detect when alias is unset or points to "target" (unresolved)
    local current = aliases["target"]
    if current and current ~= "target" and current == unit then return end -- already aliased here

    local unitData = data[unit]
    if not unitData then return end

    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesBySpellID) ~= "function" then
        return
    end

    -- Check if any cached spell on this nameplate is tracked
    for spellId in pairs(unitData.bySpell) do
        local entries = dataStore.GetEntriesBySpellID(spellId)
        if type(entries) == "table" and next(entries) then
            aliases["target"] = unit
            return
        end
        -- Reverse mapping check
        local auraMapping = KCDM.AuraMapping
        if type(auraMapping) == "table" and type(auraMapping.GetCastSpellId) == "function" then
            local castId = auraMapping.GetCastSpellId(spellId)
            if castId then
                entries = dataStore.GetEntriesBySpellID(castId)
                if type(entries) == "table" and next(entries) then
                    aliases["target"] = unit
                    return
                end
            end
        end
    end
end

-- Full rebuild for a unit by scanning all auras via GetAuraDataByIndex.
-- Preserves previously-known spellIds for auraInstanceIDs that the scan
-- returns with SECRET spellId. This is critical: addedAuras payloads deliver
-- readable spellId, but GetAuraDataByIndex returns SECRET spellId for the
-- same aura on restricted units. Without preservation, isFullUpdate events
-- destroy our only source of spell identity.
function AuraCache.RebuildUnit(unit)
    if type(unit) ~= "string" then return end

    local unitData = getOrCreateUnit(unit)

    -- Snapshot known spellIds + isMine before wiping
    wipe(scratchKnownSpellIds)
    wipe(scratchKnownIsMine)
    local knownSpellIds = scratchKnownSpellIds
    local knownIsMine = scratchKnownIsMine
    for id, record in pairs(unitData.instances) do
        if record.spellId then
            knownSpellIds[id] = record.spellId
        end
        if record.isMine ~= nil then
            knownIsMine[id] = record.isMine
        end
    end

    wipeUnit(unitData)

    local C_UA = _G.C_UnitAuras
    if type(C_UA) ~= "table" or type(C_UA.GetAuraDataByIndex) ~= "function" then
        return
    end

    -- Use |PLAYER filter: C++ level pre-filters to player-cast auras,
    -- bypassing secret restrictions. Player-cast auras have readable spellId
    -- even on restricted units. Bare "HARMFUL" returns ALL harmful auras
    -- (including enemy-cast) with SECRET fields — useless for spell matching.
    local totalScanned = 0
    for _, filter in ipairs(PLAYER_FILTERS) do
        local filterHelpful = filter:find("HELPFUL") ~= nil
        for i = 1, 255 do
            local ok, auraData = pcall(C_UA.GetAuraDataByIndex, unit, i, filter)
            if not ok or not auraData then break end
            totalScanned = totalScanned + 1
            processAuraData(unitData, auraData, unit, filterHelpful)
        end
    end

    -- Restore previously-known spellIds for records that came back with nil
    for id, record in pairs(unitData.instances) do
        if not record.spellId and knownSpellIds[id] then
            record.spellId = knownSpellIds[id]
            -- Rebuild bySpell index for restored spellId
            if not unitData.bySpell[record.spellId] then
                unitData.bySpell[record.spellId] = {}
            end
            unitData.bySpell[record.spellId][id] = true
        end
        if record.isMine == nil and knownIsMine[id] ~= nil then
            record.isMine = knownIsMine[id]
        end
    end
end

-- Process UNIT_AURA event payload into the cache.
function AuraCache.OnUnitAura(unit, updateInfo)
    if type(unit) ~= "string" or type(updateInfo) ~= "table" then return end

    -- isFullUpdate: nuke and rebuild
    if updateInfo.isFullUpdate then
        AuraCache.RebuildUnit(unit)
        -- Re-identify player-cast auras from session cast history
        local ud = data[unit]
        if ud then inferSpellFromCastHistory(ud, unit) end
        -- If target resolution is pending (PLAYER_TARGET_CHANGED just fired),
        -- the first nameplate to get isFullUpdate is the new target.
        AuraCache.TryResolveTargetFromFullUpdate(unit)
        return
    end

    local unitData = getOrCreateUnit(unit)

    -- addedAuras
    local added = updateInfo.addedAuras
    if type(added) == "table" then
        for _, aura in ipairs(added) do
            processAuraData(unitData, aura, unit)
        end
        -- Infer spellId from cast history for secret-spellId records
        inferSpellFromPendingCasts(unitData, added, unit)
    end

    -- updatedAuraInstanceIDs: re-fetch from engine.
    -- TMW pattern: nil return from GetAuraDataByAuraInstanceID = "actually removed".
    -- BUT: on restricted units (12.0+), nil can also mean "data is secret, can't
    -- read" — NOT removed. Use IsAuraFilteredOutByInstanceID as tiebreaker:
    -- if the aura is still present under HARMFUL filter, keep the cached record.
    local updated = updateInfo.updatedAuraInstanceIDs
    if type(updated) == "table" then
        local C_UA = _G.C_UnitAuras
        local hasGetData = type(C_UA) == "table"
            and type(C_UA.GetAuraDataByAuraInstanceID) == "function"
        local hasFilterCheck = type(C_UA) == "table"
            and type(C_UA.IsAuraFilteredOutByInstanceID) == "function"
        for _, instanceID in ipairs(updated) do
            if instanceID ~= nil then
                if hasGetData then
                    local ok, auraData = pcall(C_UA.GetAuraDataByAuraInstanceID, unit, instanceID)
                    if ok and auraData then
                        processAuraData(unitData, auraData, unit)
                    elseif hasFilterCheck then
                        -- nil return: verify via secret-safe predicate before deleting.
                        -- IsAuraFilteredOutByInstanceID returns false if aura IS present.
                        local fOk, isFiltered = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                            unit, instanceID, "HARMFUL")
                        if not fOk then
                            isFiltered = true  -- can't verify → assume gone
                        end
                        local hOk, isFilteredH = pcall(C_UA.IsAuraFilteredOutByInstanceID,
                            unit, instanceID, "HELPFUL")
                        if not hOk then
                            isFilteredH = true
                        end
                        if isFiltered and isFilteredH then
                            -- Aura genuinely removed (not present under any filter)
                            removeAuraRecord(unitData, instanceID)
                        end
                        -- else: aura still present but data restricted → keep cached record
                    else
                        -- No filter check API → fall back to TMW pattern (remove)
                        removeAuraRecord(unitData, instanceID)
                    end
                end
            end
        end
    end

    local removed = updateInfo.removedAuraInstanceIDs
    if type(removed) == "table" then
        for _, instanceID in ipairs(removed) do
            if instanceID ~= nil then
                removeAuraRecord(unitData, instanceID)
            end
        end
    end

    -- Alias is set by inferSpellFromPendingCasts (cast-driven, stable).
    -- Do NOT run DetectTargetNameplate here — it would flip the alias on
    -- every pandemic tick from any nameplate with tracked auras, causing flicker.
end

-- Invalidate (wipe) cache for a specific unit.
-- Does NOT clear aliases pointing to this unit — nameplate tokens are transient
-- and get recycled by the engine. A stale alias gracefully returns nil from
-- FindPlayerAura (no data = no display). The alias gets re-established by
-- OnTargetChanged (MatchTargetByInstanceIDs) or inferSpellFromPendingCasts.
function AuraCache.InvalidateUnit(unit)
    if type(unit) ~= "string" then return end
    data[unit] = nil
end

-- Set an alias: queries for aliasUnit will check resolvedUnit's cache.
-- Used for target → nameplate mapping.
function AuraCache.AliasUnit(aliasUnit, resolvedUnit)
    if aliasUnit == resolvedUnit then
        aliases[aliasUnit] = nil
    else
        aliases[aliasUnit] = resolvedUnit
    end
end

-- Get the actual cache data for a unit, following aliases.
function AuraCache.GetUnitData(unit)
    local resolved = aliases[unit] or unit
    return data[resolved]
end

-- Find a player-cast aura for a given spellId on a unit.
-- Checks direct match + AuraMapping reverse lookup (castSpellId→auraSpellId).
-- Optional filterHelpful: true = only helpful, false = only harmful, nil = any.
-- Records with nil isHelpful (unknown) always match — safer than excluding.
function AuraCache.FindPlayerAura(unit, spellId, filterHelpful)
    if type(spellId) ~= "number" then return nil end

    local resolved = aliases[unit] or unit
    local unitData = data[resolved]
    if not unitData then return nil end

    -- Direct match
    local directIDs = unitData.bySpell[spellId]
    if directIDs then
        for instanceID in pairs(directIDs) do
            local record = unitData.instances[instanceID]
            if record and isPlayerCast(record) then
                if filterHelpful == nil or record.isHelpful == nil or record.isHelpful == filterHelpful then
                    return record, resolved
                end
            end
        end
    end

    -- Reverse-mapped match via AuraMapping (castSpellId → auraSpellId)
    local auraMapping = KCDM.AuraMapping
    if type(auraMapping) == "table" and type(auraMapping.GetMapping) == "function" then
        local auraSpellId = auraMapping.GetMapping(spellId)
        if auraSpellId and auraSpellId ~= spellId then
            local mappedIDs = unitData.bySpell[auraSpellId]
            if mappedIDs then
                for instanceID in pairs(mappedIDs) do
                    local record = unitData.instances[instanceID]
                    if record and isPlayerCast(record) then
                        if filterHelpful == nil or record.isHelpful == nil or record.isHelpful == filterHelpful then
                            return record, resolved
                        end
                    end
                end
            end
        end
    end

    return nil, nil
end

-- Find player aura on the current target. First tries the alias, then does
-- a live resolve via GetNamePlateForUnit, then scans all nameplate caches.
-- This is called on every UI refresh so it must self-heal from stale aliases.
function AuraCache.FindPlayerAuraOnTarget(spellId)
    -- 1. Try via alias (fastest path)
    local record, resolved = AuraCache.FindPlayerAura("target", spellId)
    if record then return record, resolved end

    -- 2. Live resolve — alias might be stale or nil
    local liveResolved = AuraCache.ResolveUnit("target")
    if liveResolved ~= "target" then
        -- Update alias for next time
        aliases["target"] = liveResolved
        -- Ensure cache has data (might need rebuild + inference)
        if not data[liveResolved] then
            AuraCache.RebuildUnit(liveResolved)
            inferSpellFromCastHistory(data[liveResolved] or {}, liveResolved)
        end
        record, resolved = AuraCache.FindPlayerAura(liveResolved, spellId)
        if record then return record, resolved end
    end

    return nil, nil
end

-- Signal that PLAYER_TARGET_CHANGED fired. The next nameplate to receive
-- UNIT_AURA isFullUpdate is the new target's nameplate.
function AuraCache.BeginTargetResolution()
    pendingTargetResolution = true
end

-- Called from OnUnitAura for isFullUpdate on a nameplate. If target
-- resolution is pending, this nameplate is the new target.
function AuraCache.TryResolveTargetFromFullUpdate(unit)
    if not pendingTargetResolution then return false end
    if type(unit) ~= "string" or sub(unit, 1, 9) ~= "nameplate" then return false end
    pendingTargetResolution = false
    aliases["target"] = unit
    return true
end

-- Wipe entire cache. Called on /reload, spec change, profile switch.
function AuraCache.Clear()
    for k in pairs(data) do
        data[k] = nil
    end
    for k in pairs(aliases) do
        aliases[k] = nil
    end
end

-- Diagnostic: get raw cache state (for debug commands).
function AuraCache.GetDebugState()
    return data, aliases
end

KCDM.AuraCache = AuraCache
