-- luacheck: globals issecretvalue GetTime
local AuraMapping = KCDM.Module("AuraMapping")

-- Pending casts: spellID → { timestamp }
-- Populated when OnSpellCastSucceeded fires but the aura isn't active yet.
-- Consumed (and removed) when a matching UNIT_AURA addedAura arrives.
-- Never persisted — session-only. Token-only: no GUIDs (UnitGUID secret in
-- raid combat).
local pendingCasts = {}

-- Reverse index: auraSpellId → castSpellId (O(1) lookup).
-- Rebuilt when the forward table reference changes.
local reverseIndex = {}
local reverseSource = nil

-- Access the account-wide global storage for aura mappings.
-- Returns {} (throw-away) if AceDB is not yet initialized.
local function getTable()
    local aceDB = KCDM.DB.GetAceDB()
    if type(aceDB) ~= "table" or type(aceDB.global) ~= "table" then
        return {}
    end
    if type(aceDB.global.auraMapping) ~= "table" then
        aceDB.global.auraMapping = {}
    end
    return aceDB.global.auraMapping
end

local pairs = pairs
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end end

local function ensureReverse()
    local t = getTable()
    if t == reverseSource then return end
    wipe(reverseIndex)
    for cast, aura in pairs(t) do
        reverseIndex[aura] = cast
    end
    reverseSource = t
end

-- Store a cast→aura mapping (castSpellId → auraSpellId).
function AuraMapping.SetMapping(castSpellId, auraSpellId)
    if type(castSpellId) ~= "number" or type(auraSpellId) ~= "number" then
        return false
    end
    if issecretvalue(castSpellId) or issecretvalue(auraSpellId) then
        return false
    end
    getTable()[castSpellId] = auraSpellId
    reverseIndex[auraSpellId] = castSpellId
    return true
end

-- Look up the aura spell ID for a given cast spell ID.
function AuraMapping.GetMapping(castSpellId)
    if type(castSpellId) ~= "number" then return nil end
    return getTable()[castSpellId]
end

function AuraMapping.HasMapping(castSpellId)
    if type(castSpellId) ~= "number" then return false end
    return getTable()[castSpellId] ~= nil
end

function AuraMapping.RemoveMapping(castSpellId)
    if type(castSpellId) ~= "number" then return false end
    local t = getTable()
    local aura = t[castSpellId]
    if aura == nil then return false end
    t[castSpellId] = nil
    if reverseIndex[aura] == castSpellId then
        reverseIndex[aura] = nil
    end
    return true
end

function AuraMapping.GetAllMappings()
    return getTable()
end

-- Reverse lookup: given an aura spell ID, return the cast spell ID (O(1) via reverse index).
function AuraMapping.GetCastSpellId(auraSpellId)
    if type(auraSpellId) ~= "number" then return nil end
    ensureReverse()
    return reverseIndex[auraSpellId]
end

-- Seed known cast→aura mappings from MagicValues on login.
-- Only fills gaps — never overwrites runtime-discovered or persisted mappings.
function AuraMapping.PopulateFromDB()
    local magicValues = KCDM.MagicValues
    if type(magicValues) ~= "table" or type(magicValues.KNOWN_AURA_MAPPINGS) ~= "table" then
        return
    end
    local t = getTable()
    ensureReverse()
    for castSpellId, auraSpellId in pairs(magicValues.KNOWN_AURA_MAPPINGS) do
        if t[castSpellId] == nil then
            t[castSpellId] = auraSpellId
            reverseIndex[auraSpellId] = castSpellId
        end
    end
end

-- Expire pending cast entries older than 1.5 seconds.
-- Tight window: auras apply quickly after cast. Longer windows cause false matches
-- with other players' auras on the same target.
function AuraMapping.CleanPendingCasts()
    local now = GetTime()
    for spellID, pending in pairs(pendingCasts) do
        if (now - pending.timestamp) > 1.5 then
            pendingCasts[spellID] = nil
        end
    end
end

-- Called synchronously from UNIT_SPELLCAST_SUCCEEDED handler.
-- Records the pending cast for cast→aura mapping discovery only (token model
-- uses pendingIntent on the entry, not GUIDs, for target attribution).
-- NOTE: Do not query C_UnitAuras here — the aura is not yet applied at cast time.
-- spellID from UNIT_SPELLCAST_SUCCEEDED is documented "NOT secret".
-- Do not gate on issecretvalue (may be tainted but always readable).
function AuraMapping.OnSpellCastSucceeded(unit, _castGUID, spellID)
    if unit ~= "player" then return end
    if type(spellID) ~= "number" then return end

    pendingCasts[spellID] = { timestamp = GetTime() }
end

-- Discovery pass: called from UNIT_AURA handler BEFORE AuraEventHandler.OnUnitAura.
-- For each player-applied added aura without a known mapping, tries to correlate
-- against pendingCasts and store the mapping. AuraEventHandler will then apply
-- the aura to entries using the now-established mapping.
function AuraMapping.OnUnitAura(unit, updateInfo)
    if type(updateInfo) ~= "table" then return end
    local addedAuras = updateInfo.addedAuras
    if type(addedAuras) ~= "table" then return end

    for _, aura in ipairs(addedAuras) do
        if type(aura) == "table" then
            local fromPlayer = aura.isFromPlayerOrPlayerPet
            local auraSpellId = aura.spellId
            if not issecretvalue(fromPlayer) and fromPlayer == true then
                if type(auraSpellId) == "number" and not issecretvalue(auraSpellId) then
                    if not AuraMapping.GetCastSpellId(auraSpellId)
                        and not AuraMapping.HasMapping(auraSpellId) then
                        AuraMapping.TryCorrelateFromPending(auraSpellId, aura, unit)
                    end
                end
            end
            -- Secret spellId: no mapping discovery possible. Mapping is established
            -- on first non-secret encounter (login scan / ValidateOnLogin).
        end
    end
end

-- Called from AuraMapping.OnUnitAura when no mapping exists for an added aura.
-- Checks pendingCasts for a matching entry and stores the mapping.
-- AuraEventHandler.OnUnitAura (which runs after) will apply the aura to entries.
-- Returns true if a correlation was found and acted on.
function AuraMapping.TryCorrelateFromPending(auraSpellId, _aura, _unit)
    AuraMapping.CleanPendingCasts()

    -- Direct match: cast spell and aura spell share the same ID (most common).
    if pendingCasts[auraSpellId] then
        pendingCasts[auraSpellId] = nil
        AuraMapping.SetMapping(auraSpellId, auraSpellId)
        return true
    end

    -- Indirect match: cast spell ID differs from aura spell ID.
    -- Pick the oldest pending cast as the most likely source. We can't compare
    -- targetGUIDs in the token-only model — both addon-side identity and enemy
    -- unit GUIDs are secret in raid combat.
    local bestSpellId, bestTimestamp = nil, nil
    for spellID, pending in pairs(pendingCasts) do
        if bestTimestamp == nil or pending.timestamp < bestTimestamp then
            bestSpellId = spellID
            bestTimestamp = pending.timestamp
        end
    end

    if bestSpellId then
        pendingCasts[bestSpellId] = nil
        AuraMapping.SetMapping(bestSpellId, auraSpellId)
        return true
    end

    return false
end

-- Login scan: delegate to AuraEventHandler.RequeryAllTrackedUnits, which uses
-- the secret-safe filter-string iteration path (AuraUtil.ForEachAura with
-- "HARMFUL|PLAYER" / "HELPFUL|PLAYER"). The old per-entry GetUnitAuraBySpellID
-- path is broken in raid combat for restricted units (returns nil) and races
-- aura propagation at PLAYER_LOGIN time. PLAYER_ENTERING_WORLD also drives a
-- requery as a safety net for the reload-mid-combat path.
function AuraMapping.ValidateOnLogin()
    local handler = KCDM.AuraEventHandler
    if type(handler) == "table"
        and type(handler.RequeryAllTrackedUnits) == "function" then
        handler.RequeryAllTrackedUnits()
    end
end

KCDM.AuraMapping = AuraMapping
