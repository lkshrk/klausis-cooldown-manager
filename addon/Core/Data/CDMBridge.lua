-- luacheck: globals issecretvalue GetTime C_CooldownViewer C_UnitAuras C_NamePlate C_Spell
-- CDMBridge — Hooks Blizzard's Cooldown Manager (CDM) frames to capture
-- spell identity for auras whose fields are secret in 12.0+.
--
-- Architecture:
--   Blizzard's CDM tracks player spells + target auras. CDM frames have
--   cooldownInfo.spellID (non-secret, from CDM configuration) and receive
--   aura state updates via OnActiveStateChanged.
--
--   By hooking these, we get authoritative spellID→auraInstanceID mappings
--   without reading any secret aura fields. Combined with
--   GetNamePlateForUnit("target") for nameplate resolution and
--   GetAuraDuration(nameplateUnit, instanceID) for DurationObjects,
--   this provides the complete aura duration pipeline.
--
-- Proven pattern: used by TMW (Auras.lua), CDMButtonAuras, AyijeCDM.

local CDMBridge = KCDM.Module("CDMBridge")

local VIEWERS = {
    "BuffIconCooldownViewer",
    "BuffBarCooldownViewer",
    "EssentialCooldownViewer",
    "UtilityCooldownViewer",
    "CooldownIconCooldownViewer",
    "CooldownBarCooldownViewer",
}

-- Track which CDM frames we've hooked (avoid double-hooking)
local hookedFrames = {}

-- spellID → true when CDM shows an active aura for this spell
local activeAuras = {}

-- spellID → { instanceID, unit } mapping from CDM hooks.
-- CDM knows exactly which auraInstanceID belongs to which spell,
-- and which unit token it's on (frame.auraDataUnit).
local spellToAura = {}

-- spellID → { hasAura, selfAura } from CDM configuration.
-- Populated at login/spec-change from C_CooldownViewer API. Non-secret.
-- Replaces the manual hasAura checkbox.
local spellAuraInfo = {}

-- spellID → GetTime() timestamp. Set on UNIT_SPELLCAST_SUCCEEDED for
-- maintenance spells (target debuffs). Cleared when CDM hook fires
-- (aura arrives). Safety timeout 5s for cases where aura never arrives
-- (target dies mid-flight, immune, etc.).
local castPending = {}
local CAST_PENDING_TIMEOUT = 5

local function IsSafeNumber(v)
    return v ~= nil and type(v) == "number" and not issecretvalue(v)
end

-- Extract the primary spellID from a CDM frame's cooldownInfo.
-- Priority: overrideSpellID > spellID
local function GetFrameSpellID(frame)
    if not frame then return nil end

    local info = frame.cooldownInfo
        or (type(frame.GetCooldownInfo) == "function" and frame:GetCooldownInfo())
    if not info then return nil end

    local id = info.overrideSpellID or info.spellID
    if IsSafeNumber(id) then return id end

    return nil
end

-- Collect spell IDs from a CDM frame (spellID + overrideSpellID).
-- Used to store state under both variants so Entry lookups by either ID match.
local function GetFrameAllSpellIDs(frame)
    if not frame then return nil end

    local info = frame.cooldownInfo
        or (type(frame.GetCooldownInfo) == "function" and frame:GetCooldownInfo())
    if not info then return nil end

    local ids = {}
    if IsSafeNumber(info.spellID) then
        ids[info.spellID] = true
    end
    if IsSafeNumber(info.overrideSpellID) and info.overrideSpellID ~= info.spellID then
        ids[info.overrideSpellID] = true
    end

    return next(ids) and ids or nil
end


-- Resolve "target" → nameplate unit token.
-- GetNamePlateForUnit("target", true) works in 12.0+ (Plater, oUF confirm).
-- Fallback: iterate all plates with UnitIsUnit.
local RESOLVE_UNITS = { "target", "softenemy" }

local function ResolveTargetNameplate()
    local C_NP = _G.C_NamePlate
    if type(C_NP) ~= "table" then return nil end

    if type(C_NP.GetNamePlateForUnit) == "function" then
        for _, tryUnit in ipairs(RESOLVE_UNITS) do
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

    -- Fallback: iterate visible nameplates
    if type(C_NP.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NP.GetNamePlates)
        if ok and type(plates) == "table" then
            local UnitIsUnit = _G.UnitIsUnit
            if type(UnitIsUnit) == "function" then
                for _, plate in ipairs(plates) do
                    local npUnit = plate.namePlateUnitToken
                        or (type(plate.unitToken) == "string" and plate.unitToken)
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

    return nil
end


-- Update Entry state from a CDM frame change.
local function UpdateEntryFromCDM(_frame, spellID, isActive) -- luacheck: ignore
    local dataStore = KCDM.DataStore
    if type(dataStore) ~= "table" or type(dataStore.GetEntriesBySpellID) ~= "function" then
        return
    end

    -- Check AuraMapping for spells with different cast→aura IDs
    local entries = dataStore.GetEntriesBySpellID(spellID)
    if type(entries) ~= "table" or not next(entries) then
        -- Try reverse mapping
        local auraMapping = KCDM.AuraMapping
        if type(auraMapping) == "table" and type(auraMapping.GetMapping) == "function" then
            local auraSpellId = auraMapping.GetMapping(spellID)
            if auraSpellId then
                entries = dataStore.GetEntriesBySpellID(auraSpellId)
            end
        end
    end
    if type(entries) ~= "table" or not next(entries) then return end

    if isActive then
        activeAuras[spellID] = true
    else
        activeAuras[spellID] = nil
    end

    KCDM.Events.RequestRefresh()
end

-- Hook a single CDM item frame.
local function HookItemFrame(itemFrame, _viewerName)
    if not itemFrame or hookedFrames[itemFrame] then return end
    hookedFrames[itemFrame] = true

    if type(itemFrame.OnActiveStateChanged) == "function" then
        hooksecurefunc(itemFrame, "OnActiveStateChanged", function(frame)
            local allIDs = GetFrameAllSpellIDs(frame)
            if not allIDs then return end

            local instanceID = frame.auraInstanceID
            local auraUnit = frame.auraDataUnit
            local isAuraActive = instanceID ~= nil
            local primaryID = GetFrameSpellID(frame)

            if isAuraActive then
                -- For target debuff spells (selfAura=false), skip self-buff entries.
                if auraUnit == "player" or auraUnit == "pet" then
                    local info = primaryID and spellAuraInfo[primaryID]
                    if info and info.hasAura and not info.selfAura then
                        return
                    end
                end

                local auraEntry = { instanceID = instanceID, unit = auraUnit }
                for id in pairs(allIDs) do
                    castPending[id] = nil
                    local existing = spellToAura[id]
                    if not existing
                        or auraUnit == "target"
                        or (existing.unit ~= "target") then
                        spellToAura[id] = auraEntry
                    end
                end
            else
                for id in pairs(allIDs) do
                    local existing = spellToAura[id]
                    if existing and existing.unit == auraUnit then
                        spellToAura[id] = nil
                    end
                end
            end

            for id in pairs(allIDs) do
                local ok, err = pcall(UpdateEntryFromCDM, frame, id, isAuraActive)
                if not ok and KCDM.Error then
                    KCDM.Error.LogError("CDMBridge.OnActiveStateChanged", tostring(err))
                end
            end
        end)
    end
end

-- Set up hooks on a CDM viewer.
local function SetupViewerHooks(viewerName)
    local viewer = _G[viewerName]
    if not viewer then return end

    -- Hook existing frames
    if viewer.itemFramePool then
        for frame in viewer.itemFramePool:EnumerateActive() do
            HookItemFrame(frame, viewerName)
        end
    end

    -- Hook future frame acquisitions
    if type(viewer.OnAcquireItemFrame) == "function" then
        hooksecurefunc(viewer, "OnAcquireItemFrame", function(_, itemFrame)
            HookItemFrame(itemFrame, viewerName)
        end)
    elseif viewer.itemFramePool then
        hooksecurefunc(viewer.itemFramePool, "Acquire", function()
            for frame in viewer.itemFramePool:EnumerateActive() do
                HookItemFrame(frame, viewerName)
            end
        end)
    end
end

-- Hook the global mixin methods (covers all CDM buff frames regardless of
-- when the viewer frames are created). This is critical because CDM viewer
-- frames may not exist when CDMBridge.Init() runs (0.5s creation delay).
local function SetupMixinHook()
    local mixin = _G.CooldownViewerBuffIconItemMixin
    if not mixin then return end

    -- OnCooldownIDSet: CDM assigned a cooldownID to a frame.
    -- Only capture spellID + instanceID if present. Do NOT clear activeAuras
    -- (the frame may not have auraInstanceID yet at this point).
    -- Additive only: never overwrites a target entry with a non-target one
    -- (mixin hook fires for ALL viewers — Essential/Utility included).
    if type(mixin.OnCooldownIDSet) == "function" then
        hooksecurefunc(mixin, "OnCooldownIDSet", function(frame)
            local allIDs = GetFrameAllSpellIDs(frame)
            if not allIDs then return end
            local instanceID = frame.auraInstanceID
            if instanceID then
                local auraUnit = frame.auraDataUnit
                local auraEntry = { instanceID = instanceID, unit = auraUnit }
                for id in pairs(allIDs) do
                    local existing = spellToAura[id]
                    if not existing or existing.unit ~= "target" or auraUnit == "target" then
                        spellToAura[id] = auraEntry
                    end
                    local ok, err = pcall(UpdateEntryFromCDM, frame, id, true)
                    if not ok and KCDM.Error then
                        KCDM.Error.LogError("CDMBridge.OnCooldownIDSet", tostring(err))
                    end
                end
            end
        end)
    end

    -- OnActiveStateChanged: handled by per-frame hooks in HookItemFrame with
    -- isBuffViewer guard. Mixin-level hook removed — it fired for ALL viewers
    -- (including Essential/Utility) without viewer-type awareness, clobbering
    -- spellToAura entries set by Buff viewer frames (e.g. Haunt: Essential
    -- viewer frame with nil auraInstanceID would clear the target debuff entry
    -- correctly set by the Buff viewer frame).
end

-- Initialize CDM hooks. Called from Init.lua after CDM is enabled.
-- Hooks mixin methods immediately (global, works before frames exist).
-- Defers per-viewer hooks via a short timer to ensure CDM frames are created
-- (enableAndPositionStockCDM has a 0.5s delay).
function CDMBridge.Init()
    SetupMixinHook()

    -- Try immediate hook (frames may already exist)
    for _, viewerName in ipairs(VIEWERS) do
        pcall(SetupViewerHooks, viewerName)
    end

    -- Retry after 1s to catch frames created by the CDM delayed init
    local C_Timer = _G.C_Timer
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(1, function()
            for _, viewerName in ipairs(VIEWERS) do
                pcall(SetupViewerHooks, viewerName)
            end
        end)
    end
end

-- Query: is a spell currently active per CDM?
function CDMBridge.IsSpellActive(spellID)
    return activeAuras[spellID] == true
end

-- Cast-pending: suppress cooldown display during projectile travel time.
-- Set on UNIT_SPELLCAST_SUCCEEDED for maintenance spells only.
-- Cleared by CDM hook when aura arrives. 5s safety timeout.
function CDMBridge.SetCastPending(spellID)
    if type(spellID) ~= "number" then return end
    local info = spellAuraInfo[spellID]
    if not info or not info.hasAura or info.selfAura then return end
    castPending[spellID] = GetTime()
end

function CDMBridge.IsCastPending(spellID)
    local t = castPending[spellID]
    if not t then return false end
    if GetTime() - t > CAST_PENDING_TIMEOUT then
        castPending[spellID] = nil
        return false
    end
    return true
end

-- Get DurationObject for a tracked spell.
-- Called from Entry:GetCooldown at render time.
function CDMBridge.GetTargetAuraDuration(spellID)
    if not activeAuras[spellID] then return nil end

    local auraInfo = spellToAura[spellID]
    if not auraInfo then return nil end

    local C_UA = _G.C_UnitAuras
    if type(C_UA) ~= "table" or type(C_UA.GetAuraDuration) ~= "function" then
        return nil
    end

    local unit = auraInfo.unit or "target"
    local ok, durObj = pcall(C_UA.GetAuraDuration, unit, auraInfo.instanceID)
    if ok and durObj then
        return durObj, unit, auraInfo.instanceID
    end

    return nil
end

-- Resolve target nameplate (exposed for other modules).
CDMBridge.ResolveTargetNameplate = ResolveTargetNameplate

-- Populate spellAuraInfo from CDM configuration. Called at login and spec change.
-- Uses C_CooldownViewer.GetCooldownViewerCategorySet + GetCooldownViewerCooldownInfo
-- to discover which spells have auras (hasAura) and whether they're self-buffs
-- (selfAura) — no cast needed, all non-secret.
function CDMBridge.PopulateAuraInfo()
    for k in pairs(spellAuraInfo) do spellAuraInfo[k] = nil end

    local C_CDM = _G.C_CooldownViewer
    if type(C_CDM) ~= "table"
        or type(C_CDM.GetCooldownViewerCategorySet) ~= "function"
        or type(C_CDM.GetCooldownViewerCooldownInfo) ~= "function" then
        return
    end

    local Enum_CDM = _G.Enum and _G.Enum.CooldownViewerCategory
    if not Enum_CDM then return end

    local auraMapping = KCDM.AuraMapping
    local hasMapping = type(auraMapping) == "table" and type(auraMapping.SetMapping) == "function"

    -- Iterate all CDM categories: Essential, Utility, Buff
    for _, category in pairs(Enum_CDM) do
        if type(category) == "number" then
            local ok, ids = pcall(C_CDM.GetCooldownViewerCategorySet, category, true)
            if ok and type(ids) == "table" then
                for _, cooldownID in ipairs(ids) do
                    local infoOk, info = pcall(C_CDM.GetCooldownViewerCooldownInfo, cooldownID)
                    if infoOk and type(info) == "table" and IsSafeNumber(info.spellID) then
                        local entry = {
                            hasAura = info.hasAura == true,
                            selfAura = info.selfAura == true,
                        }
                        spellAuraInfo[info.spellID] = entry
                        -- Also index override spell ID
                        if IsSafeNumber(info.overrideSpellID) then
                            spellAuraInfo[info.overrideSpellID] = entry
                        end
                        if IsSafeNumber(info.overrideTooltipSpellID) then
                            spellAuraInfo[info.overrideTooltipSpellID] = entry
                        end

                        -- Register cast→aura mappings so FindPlayerAura can
                        -- resolve entries stored under the CDM display ID
                        -- (tooltip/override) to the real aura spellID that
                        -- arrives in UNIT_AURA. Register regardless of hasAura:
                        -- proc auras like Icicles report hasAura=false in CDM
                        -- config but still have a real buff with the base spellID.
                        if hasMapping then
                            local baseID = info.spellID
                            if IsSafeNumber(info.overrideSpellID)
                                and info.overrideSpellID ~= baseID then
                                auraMapping.SetMapping(info.overrideSpellID, baseID)
                            end
                            if IsSafeNumber(info.overrideTooltipSpellID)
                                and info.overrideTooltipSpellID ~= baseID then
                                auraMapping.SetMapping(info.overrideTooltipSpellID, baseID)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Query: does a spell have an associated aura per CDM configuration?
-- Returns true for DoTs, buffs, etc. False for pure cooldowns.
function CDMBridge.SpellHasAura(spellID)
    local info = spellAuraInfo[spellID]
    return info and info.hasAura == true or false
end

-- Query: is a spell's aura a self-buff (vs target debuff)?
function CDMBridge.IsSpellSelfAura(spellID)
    local info = spellAuraInfo[spellID]
    return info and info.selfAura == true or false
end

-- Set a spell as active (for testing / manual override).
function CDMBridge.SetSpellActive(spellID, active)
    if active then
        activeAuras[spellID] = true
    else
        activeAuras[spellID] = nil
    end
end

-- Set aura info for a spell (for testing).
function CDMBridge.SetSpellAuraInfo(spellID, hasAura, selfAura)
    spellAuraInfo[spellID] = { hasAura = hasAura == true, selfAura = selfAura == true }
end

-- Set spellToAura mapping (for testing).
function CDMBridge.SetSpellToAura(spellID, unit, instanceID)
    spellToAura[spellID] = { unit = unit, instanceID = instanceID }
end

function CDMBridge.ClearRuntimeAuraState(spellID)
    if type(spellID) ~= "number" then
        return
    end

    activeAuras[spellID] = nil
    spellToAura[spellID] = nil
    castPending[spellID] = nil
end

-- Clear all state.
function CDMBridge.Clear()
    for k in pairs(activeAuras) do activeAuras[k] = nil end
    for k in pairs(spellToAura) do spellToAura[k] = nil end -- luacheck: ignore
    for k in pairs(spellAuraInfo) do spellAuraInfo[k] = nil end
    for k in pairs(castPending) do castPending[k] = nil end
end

-- Get active aura state (for debug).
function CDMBridge.GetDebugState()
    return activeAuras, hookedFrames, spellAuraInfo, spellToAura
end

KCDM.CDMBridge = CDMBridge
