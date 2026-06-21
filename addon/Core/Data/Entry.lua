local Entry = KCDM.Module("Entry")
if type(Entry) ~= "table" then
    Entry = {}
    KCDM.Entry = Entry
end
Entry.__index = Entry
local Secret = KCDM.Secret

local type = type
local tostring = tostring
local setmetatable = setmetatable
local format = string.format

local scratchCDMRecord = { spellId = nil, isMine = true }

local scratchFail = { ok = false, auraTiming = nil, cooldownTiming = nil }
local scratchCooldown = { ok = true, isAura = false, isAuraTiming = false, isAuraStale = false, auraTiming = nil, cooldownTiming = nil, charges = nil }
local scratchAura = { ok = true, isAura = true, isAuraTiming = true, isAuraStale = false, auraTiming = nil, cooldownTiming = nil, charges = nil }
local scratchAuraTiming = { duration = nil, expirationTime = nil, applications = nil, durationObject = nil, auraInstanceID = nil, unit = nil }

local function buildCooldownResult(cooldownResult)
    if type(cooldownResult) ~= "table" or not cooldownResult.ok then
        return scratchFail
    end
    local timing = cooldownResult.cooldownTiming
    if type(timing) ~= "table" then
        return scratchFail
    end
    scratchCooldown.cooldownTiming = timing
    scratchCooldown.auraTiming = nil
    scratchCooldown.charges = cooldownResult.charges
    return scratchCooldown
end

local function buildAuraResult(auraTiming, charges)
    if type(auraTiming) ~= "table" then
        return scratchFail
    end
    scratchAura.auraTiming = auraTiming
    scratchAura.cooldownTiming = nil
    scratchAura.charges = charges
    return scratchAura
end

function Entry.New(entryType, id)
    local self = setmetatable({}, Entry)
    self.type = entryType
    self.id = id
    self.unit = nil
    self.key = nil
    self.name = nil
    self.trackedChargeKey = nil
    self.charges = nil
    self.startTime = nil
    self.expirationTime = nil
    self.duration = nil
    self.modRate = 1
    self.isGlowing = false
    self.isVisible = true
    -- "maintenance" (show aura, warn when missing) | "cooldown" (show CD timer).
    -- Auto-classified by DataStore; overridable via /kcdm displaymode.
    self.displayMode = "cooldown"
    self.hasChargeSystem = false
    -- pendingIntent set by UNIT_SPELLCAST_SENT, consumed by anchor attribution
    self.pendingIntent = nil  -- { spellID, expiresAt }
    -- _anchorUnit: unit token for mouseover/focus macro-cast fallback display
    self._anchorUnit = nil
    return self
end

function Entry.SetKey(self, unit)
    self.unit = unit or "player"
    self.key = Entry.ComposeKey(self.type, self.id, self.unit)
end

function Entry.Parse(keyString)
    if type(keyString) ~= "string" then
        return
    end

    local entryType, idValue, unitValue = keyString:match("^([^:]+):([^:]+):([^:]+)$")
    if entryType and idValue and unitValue then
        local id = tonumber(idValue)
        if id then
            return entryType, id, unitValue
        end
    end

    return
end

function Entry.ResolveChargeTrackingKey(sourceKey)
    local db = KCDM.DB.Get()
    local userMappings = db and db.config and db.config.chargeTracking

    if type(userMappings) ~= "table" then
        return
    end

    local target = userMappings[sourceKey]
    if not target or target == sourceKey then
        return
    end

    return target
end

-- Return true if adding sourceKey → targetKey would form a cycle with the
-- existing mappings. Used by the config UI to block self-mapping and A→B→A
-- loops. A cycle is any chain that leads back to sourceKey.
function Entry.WouldChargeTrackingCreateCycle(userMappings, sourceKey, targetKey)
    if type(userMappings) ~= "table" or type(sourceKey) ~= "string" or type(targetKey) ~= "string" then
        return false
    end
    if sourceKey == targetKey then
        return true
    end
    local visited = { [sourceKey] = true }
    local current = targetKey
    while current do
        if visited[current] then
            return true
        end
        visited[current] = true
        current = userMappings[current]
    end
    return false
end

function Entry.ComposeKey(entryType, id, unit)
    return format("%s:%s:%s", entryType, id, unit or "player")
end

function Entry:UpdateCooldown(startTime, duration, modRate)
    self.startTime = startTime
    self.duration = duration
    self.modRate = modRate or 1
end

function Entry:UpdateCharges(current)
    self.charges = current
end

function Entry:UpdateProcCharges(applications)
    self.charges = applications
end

function Entry:SetGlowing(isGlowing)
    self.isGlowing = isGlowing == true
end

function Entry:SetVisible(isVisible)
    self.isVisible = isVisible == true
end

function Entry:IsMaintenance()
    return self.displayMode == "maintenance"
end

function Entry:GetAltValue()
    -- Priority: aura stacks (if charge system) > spell/item charges (if charge system)
    -- Secrets are skipped — alt text is supplementary, primary timer handles duration.

    -- chargeTracking mapping: source icon surfaces target's value (charges OR
    -- aura stacks). Bypasses hasChargeSystem gate — mapping existence is an
    -- explicit user intent; target may be a proc aura without native charges.
    local mappedKey = Entry.ResolveChargeTrackingKey(self.key)
    if mappedKey then
        local tType, tID, tUnit = Entry.Parse(mappedKey)
        local DataStore = KCDM.DataStore
        if tType and tID and DataStore and type(DataStore.GetOrCreate) == "function" then
            local target = DataStore.GetOrCreate(tType, tID, tUnit)
            if type(target) == "table" then
                -- Seed visited with self so a cycle short-circuits.
                local value = target:GetCharges({ [self.key] = true })
                if value ~= nil then
                    if Secret.Is(value) then
                        return value
                    end
                    if type(value) == "number" and value > 0 then
                        return value
                    end
                    if type(value) == "string" and value ~= "" and value ~= "0" then
                        return value
                    end
                end
            end
        end
        return
    end

    local activeSlot, _, resolvedUnit = self:GetActiveAura()
    if activeSlot and not self.hasChargeSystem then
        -- Stack-proc auras (Icicles, Maelstrom Weapon) have no native spell
        -- charge system; non-stacking buffs report applications=0. Spells with
        -- a charge system fall through so debuff-on-target spells keep
        -- displaying charges while the debuff is active.
        local apps = activeSlot.applications
        if apps ~= nil and not Secret.Is(apps)
            and type(apps) == "number" and apps > 0 then
            return tostring(apps)
        end
        -- Secret applications (12.0+ raid combat, player-cast debuff on enemy):
        -- route through GetAuraApplicationDisplayCount — returns a secret-safe
        -- string that FontString:SetText can render. Canonical pattern from
        -- Plater/oUF/Cell.
        if Secret.Is(apps) and resolvedUnit and activeSlot.auraInstanceID then
            local Aura = KCDM.Aura
            if type(Aura) == "table" and type(Aura.GetApplicationDisplayCount) == "function" then
                local text = Aura.GetApplicationDisplayCount(
                    resolvedUnit, activeSlot.auraInstanceID, 1, 999
                )
                if text ~= nil and text ~= "" then
                    return text
                end
            end
        end
        return
    end

    -- No aura: show spell/item charges
    -- Items use ShouldShowCharges (delegates to item API); spells require hasChargeSystem
    if self.type == "item" then
        if not self:ShouldShowCharges() then
            return
        end
        return self.charges
    end

    -- CAST_COUNT spells (e.g. Implosion): always query GetSpellCastCount directly.
    -- self.charges may be stale or zero from the regular charge path.
    -- The cast count is the authoritative display value for these spells.
    local MagicValues = KCDM.MagicValues
    if MagicValues and MagicValues.IsCastCountSpell(self.id) then
        local C_Spell = _G.C_Spell
        if C_Spell and type(C_Spell.GetSpellCastCount) == "function" then
            local ok, castCount = pcall(C_Spell.GetSpellCastCount, self.id)
            if ok and castCount ~= nil then
                -- castCount may be secret; return it opaquely for widget forwarding.
                -- A secret non-nil count means non-zero — always show.
                local isZeroOk, isZero = pcall(function() return castCount == 0 end)
                if not isZeroOk or not isZero then
                    return castCount
                end
            end
        end
        return
    end

    if not self.hasChargeSystem then
        return
    end
    if not self:ShouldShowCharges() then
        return
    end
    local c = self.charges
    if Secret.Is(c) then
        return c
    end
    return c
end

function Entry:ShouldShowCharges()
    local c = self.charges
    if c == nil then
        return false
    end

    if self.type == "item" then
        local api = KCDM.ApiService
        if type(api) == "table" and type(api.ShouldShowItemDisplayCount) == "function" then
            return api.ShouldShowItemDisplayCount(self.id, c)
        end
    end

    if Secret.Is(c) then
        return true
    end

    if type(c) == "string" then
        return c ~= ""
    end

    if type(c) == "number" then
        return c ~= 0
    end

    return false
end

function Entry:HasCharges()
    return self:ShouldShowCharges()
end

function Entry:GetCharges(_visited)
    local api = KCDM.ApiService
    if not api then
        return
    end

    local chargeTrackingKey = Entry.ResolveChargeTrackingKey(self.key)
    if chargeTrackingKey then
        -- Cycle guard: if DB somehow contains A→B→A (e.g. hand-edited
        -- SavedVariables), stop the chain instead of recursing forever.
        _visited = _visited or {}
        if _visited[self.key] then
            return
        end
        _visited[self.key] = true
        local trackingEntry = KCDM.DataStore.GetOrCreate(Entry.Parse(chargeTrackingKey))
        if type(trackingEntry) == "table" and type(trackingEntry.GetCharges) == "function" then
            return trackingEntry:GetCharges(_visited)
        end
        return
    end

    if self.type == "item" then
        return api.GetItemCount(self.id)
    end

    local charges = api.GetSpellCharges(self.id)
    if charges ~= nil then
        return charges
    end

    -- Aura stack fallback: proc auras (Flurry-style stack counters) have no
    -- native charge system, so GetSpellCharges returns nil. Surface the stack
    -- count from the active aura record. Prefer `charges` (may be nil), fall
    -- back to `applications` — AuraData exposes stacks under either key
    -- depending on source (UNIT_AURA addedAuras, GetAuraDataByIndex, etc.).
    if self.type == "spell" then
        local record, _, resolvedUnit = self:GetActiveAura()
        if type(record) == "table" then
            local c = record.charges
            if c ~= nil then
                return c
            end
            local apps = record.applications
            if apps ~= nil then
                -- Secret applications on restricted enemy units (12.0+): route
                -- through GetAuraApplicationDisplayCount for secret-safe display.
                if Secret.Is(apps) and resolvedUnit and record.auraInstanceID then
                    local Aura = KCDM.Aura
                    if type(Aura) == "table" and type(Aura.GetApplicationDisplayCount) == "function" then
                        local text = Aura.GetApplicationDisplayCount(
                            resolvedUnit, record.auraInstanceID, 1, 999
                        )
                        if text ~= nil and text ~= "" then
                            return text
                        end
                    end
                end
                return apps
            end
        end
    end

    return
end

-- Aura accessors — CDMBridge-driven with AuraCache fallback ----------------
-- Primary: CDMBridge.IsSpellActive(spellID) — Blizzard CDM knows if aura active.
-- Self-buffs: AuraCache.FindPlayerAura("player"/"pet", spellID).
-- DurationObject: CDMBridge.GetTargetAuraDuration(spellID) at render time.

function Entry:GetActiveAura()
    if self.type ~= "spell" then return nil, nil end

    local CDMBridge = KCDM.CDMBridge
    local AuraCache = KCDM.AuraCache

    -- For target debuff spells (selfAura=false per CDM config), check
    -- CDMBridge FIRST. Haunt applies both target debuff + player self-buff;
    -- AuraCache would find the self-buff and return it prematurely.
    local isTargetDebuff = false
    if CDMBridge then
        local info = CDMBridge.SpellHasAura and CDMBridge.SpellHasAura(self.id)
        if info then
            local isSelf = CDMBridge.IsSpellSelfAura and CDMBridge.IsSpellSelfAura(self.id)
            isTargetDebuff = not isSelf
        end

        -- CDMBridge target path (authoritative for enemy debuffs)
        if isTargetDebuff and CDMBridge.IsSpellActive(self.id) then
            scratchCDMRecord.spellId = self.id
            return scratchCDMRecord, "target", nil
        end
    end

    -- Self-buff path (player/pet) — for self-buff spells or when CDMBridge
    -- doesn't track the spell.
    -- Filter by helpful/harmful: harmful spells only match harmful auras,
    -- helpful only helpful. Prevents cross-type matches (e.g. Haunt-style
    -- where debuff + self-buff share spellId, or same spellId proc on player
    -- from an unrelated harmful spell).
    local spellHelpful = nil
    local C_Spell = _G.C_Spell
    if type(C_Spell) == "table" and type(C_Spell.IsSpellHelpful) == "function" then
        local hOk, hVal = pcall(C_Spell.IsSpellHelpful, self.id)
        if hOk and hVal ~= nil and not Secret.Is(hVal) then
            spellHelpful = hVal == true
        end
    end

    if not isTargetDebuff and AuraCache then
        if self.unit == "player" then
            local record, resolved = AuraCache.FindPlayerAura("player", self.id, spellHelpful)
            if record then return record, "self", resolved end
        elseif self.unit == "pet" then
            local record, resolved = AuraCache.FindPlayerAura("pet", self.id, spellHelpful)
            if record then return record, "self", resolved end
        end
    end

    -- CDMBridge fallback for self-buff spells (CDM may also track them)
    if CDMBridge and not isTargetDebuff and CDMBridge.IsSpellActive(self.id) then
        return { spellId = self.id, isMine = true }, "target", nil
    end

    -- Anchor fallback (mouseover/focus macro-cast unit)
    if self._anchorUnit and AuraCache then
        local record, resolved = AuraCache.FindPlayerAura(self._anchorUnit, self.id, spellHelpful)
        if record then return record, "anchor", resolved end
    end

    return nil, nil, nil
end

function Entry:HasActiveAura()
    local record = self:GetActiveAura()
    return record ~= nil
end

function Entry:GetActiveAuraInstanceID()
    local record = self:GetActiveAura()
    return record and record.auraInstanceID or nil
end

function Entry:GetCooldown()
    local api = KCDM.ApiService
    if not api then
        return scratchFail
    end

    -- Priority: CDM aura duration > anchor aura > spell cooldown.
    -- Aura always wins over cooldown (user sees DoT/buff timer, not CD timer).
    -- DisplayMode (maintenance vs cooldown) will be wired into the UI styling
    -- layer, not into GetCooldown's timer selection.
    local record, kind, resolvedUnit = self:GetActiveAura()
    if record then
        local durObj = nil

        if kind == "target" then
            local CDMBridge = KCDM.CDMBridge
            if CDMBridge then
                durObj = CDMBridge.GetTargetAuraDuration(self.id)
            end
        elseif resolvedUnit and record.auraInstanceID then
            local Aura = KCDM.Aura
            if type(Aura) == "table" and type(Aura.GetDuration) == "function" then
                durObj = Aura.GetDuration(resolvedUnit, record.auraInstanceID)
            end
        end

        -- For target path (CDMBridge): nil durObj means aura expired but CDM
        -- hasn't cleared yet, or nameplate gone → fall through to cooldown.
        -- For self-buff/anchor: always return aura result (durObj may be nil
        -- in test environment; in live WoW it's always valid for self/anchor).
        if durObj or kind ~= "target" then
            scratchAuraTiming.duration = nil
            scratchAuraTiming.expirationTime = nil
            scratchAuraTiming.applications = record.applications
            scratchAuraTiming.durationObject = durObj
            scratchAuraTiming.auraInstanceID = record.auraInstanceID
            scratchAuraTiming.unit = resolvedUnit
            -- Surface spell charges through the aura result so Pool sets
            -- hasChargeSystem and UpdateCharges runs. Debuff-on-target spells
            -- with charges would otherwise hide the charge count during the
            -- debuff window (aura path skipped the charges branch entirely).
            local charges = nil
            if self.type == "spell" then
                local current = api.GetSpellCharges(self.id)
                if current ~= nil then
                    charges = { current = current }
                end
            end
            return buildAuraResult(scratchAuraTiming, charges)
        end
        -- Target path with nil durObj → fall through to cooldown.
    end

    -- Suppress cooldown during projectile travel time for maintenance spells.
    -- castPending set on UNIT_SPELLCAST_SUCCEEDED, cleared by CDM hook when
    -- aura arrives. 5s safety timeout if aura never arrives (target dies, etc.).
    -- After aura expires naturally, castPending is nil → cooldown shows.
    if self:IsMaintenance() then
        local CDMBridge = KCDM.CDMBridge
        if CDMBridge and CDMBridge.IsCastPending and CDMBridge.IsCastPending(self.id) then
            return scratchFail
        end
    end

    if self.type == "spell" then
        return buildCooldownResult(api.GetSpellCooldown(self.id))
    elseif self.type == "item" then
        local query = KCDM.Query
        if type(query) == "table" and type(query.GetItemCooldown) == "function" then
            return query.GetItemCooldown(self.id)
        end
        return buildCooldownResult(api.GetItemCooldown(self.id))
    else
        return api.GetSpellCooldown(self.id)
    end
end

function Entry:IsOnCooldown()
    local result = self:GetCooldown()

    if type(result) ~= "table" or not result.ok then
        return false
    end

    -- Spell with active aura timing (buff is active)
    if result.isAuraTiming == true and type(result.auraTiming) == "table" then
        return true
    end

    local timing = result.cooldownTiming or result.auraTiming
    if type(timing) == "table" and timing.isActive ~= nil then
        return timing.isActive == true
    end

    local startTime = result.startTime
    if startTime ~= nil then
        if Secret.Is(startTime) then
            return true
        end
        if type(startTime) == "number" then
            return startTime ~= 0
        end
    end

    return false
end

function Entry:IsUsable()
    local api = KCDM.ApiService
    if not api then
        return true, false
    end

    if self.type == "spell" then
        local usable, noMana = api.IsSpellUsable(self.id)
        if usable == nil then
            return true, false
        end
        return usable == true, noMana == true
    elseif self.type == "item" then
        local usable = api.IsItemUsable(self.id)
        if usable == nil then
            return true, false
        end
        return usable == true, false
    end
    return true, false
end

function Entry:IsInRange()
    if self.type ~= "spell" then
        return true
    end

    if (self.unit or "player") == "pet" then
        return true
    end

    local api = KCDM.ApiService
    if not api then
        return true
    end

    if not api.UnitExists("target") then
        return true
    end

    local inRange = api.IsSpellInRange(self.id, "target")
    if inRange == nil then
        return true
    end
    return inRange == true
end

function Entry:GetAutocastStatus()
    if self.type ~= "spell" then
        return nil, nil
    end
    local api = KCDM.ApiService
    if not api then
        return nil, nil
    end
    return api.GetSpellAutoCast(self.id)
end

function Entry:GetIcon()
    local api = KCDM.ApiService
    if not api then
        return
    end

    if self.type == "spell" then
        local icon = api.GetSpellTexture(self.id)
        if icon == nil then
            api.RequestLoadSpellData(self.id)
        end
        return icon
    elseif self.type == "item" then
        local icon = api.GetItemIconByID(self.id)
        if icon == nil then
            api.RequestLoadItemDataByID(self.id)
        end
        return icon
    end
    return
end

function Entry:SetDurationInfo(_, expirationTime, duration, modRate)
    self.expirationTime = expirationTime
    self.duration = duration
    self.modRate = modRate or 1
end

function Entry:GetDurationInfo()
    return {
        expirationTime = self.expirationTime,
        duration = self.duration,
        modRate = self.modRate,
    }
end

function Entry:ClearAuraFields()
    local wasAura = self:HasActiveAura()
    self.pendingIntent = nil
    self._anchorUnit = nil
    return wasAura
end

-- Returns value for the primary text position.
-- The cooldown widget handles the primary timer display via DurationObject.
-- Priority: aura duration > cooldown — both resolved through GetCooldown() → DurationObject.
-- This exists for future per-entry configurability.
function Entry:GetPrimaryValue() -- luacheck: ignore self
    return
end

KCDM.Entry = Entry
