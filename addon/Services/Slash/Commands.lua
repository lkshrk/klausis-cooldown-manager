-- Services/Slash/Commands.lua — Per-command handlers for /kcdm.
-- Each handler is registered in Slash._handlers by command name.

local Slash = KCDM.Module("Slash")
local Utils = KCDM.Utils
local Secret = Slash._secret

local writeLine = Slash._write
local requestRefresh = Slash._requestRefresh

-- === HELP ===

Slash._handlers["help"] = function(_tokens)
    writeLine("Commands:")
    writeLine("  /kcdm                  - Open config UI")
    writeLine("  /kcdm add spell <id> [unit=player|pet] - Add spell to group 1")
    writeLine("  /kcdm remove <index>   - Remove entry by index from group 1")
    writeLine("  /kcdm list             - List entries in group 1")
    writeLine("  /kcdm lock             - Lock UI (disable drag)")
    writeLine("  /kcdm unlock           - Unlock UI (enable drag, show all)")
    writeLine("  /kcdm config <key> <value> - Set a config value")
    writeLine("  /kcdm search <query>   - Search cooldowns by name or type:id")
    writeLine("  /kcdm delete <type>:<id> [group] - Delete cooldown from group(s)")
    writeLine("  /kcdm purge <spellID>  - Remove spell from index cache")
    writeLine("  /kcdm known [spellID]  - Show known spells cache or spell info")
    writeLine("  /kcdm known refresh    - Clear known spells cache")
    writeLine("  /kcdm testdur <spellID> - Test spell cooldown DurationObject")
    writeLine("  /kcdm refresh          - Force UI refresh")
    writeLine("  /kcdm stockcdm         - Toggle stock Cooldown Manager visibility")
    writeLine("  /kcdm debug [...]      - Debug tools (use /kcdm debug for details)")
end

-- === ADD ===

Slash._handlers["add"] = function(tokens)
    local entryType = tokens[2]
    local idStr = tokens[3]
    local unitArg = tokens[4] or "unit=player"

    if not entryType or not idStr then
        writeLine("usage: /kcdm add spell <spellID> [unit=player|pet]")
        return
    end

    local id = tonumber(idStr)
    if not id then
        writeLine("usage: /kcdm add spell <spellID> [unit=player|pet]")
        return
    end

    local unit = unitArg:find("pet") and "pet" or "player"

    local db = KCDM.DB
    if type(db) == "table" and type(db.Groups) == "table" and type(db.Groups.AddEntry) == "function" then
        db.Groups.AddEntry(1, entryType:lower(), id, unit)
        writeLine(string.format("Added %s:%d (%s)", entryType, id, unit))
    end
end

-- === REMOVE ===

Slash._handlers["remove"] = function(tokens)
    local indexStr = tokens[2]
    if not indexStr then
        writeLine("usage: /kcdm remove <index>")
        return
    end

    local index = tonumber(indexStr)
    if not index then
        writeLine("usage: /kcdm remove <index>")
        return
    end

    local db = KCDM.DB
    if type(db) == "table" and type(db.Groups) == "table" and type(db.Groups.RemoveEntry) == "function" then
        if db.Groups.RemoveEntry(1, index) then
            writeLine(string.format("Removed entry %d", index))
        else
            writeLine(string.format("Failed to remove entry %d", index))
        end
    end
end

-- === LIST ===

Slash._handlers["list"] = function(_tokens)
    local db = KCDM.DB
    if type(db) ~= "table"
        or type(db.Groups) ~= "table"
        or type(db.Groups.GetEntries) ~= "function" then
        return
    end

    local entries = db.Groups.GetEntries(1)
    for i, entry in ipairs(entries) do
        writeLine(string.format(
            "%d: %s %d unit=%s",
            i,
            tostring(entry.type),
            tonumber(entry.id) or 0,
            tostring(entry.unit or "player")
        ))
    end
end

-- === LOCK / UNLOCK ===

Slash._handlers["lock"] = function(_tokens)
    local db = KCDM.DB
    if type(db) == "table" and type(db.Get) == "function" then
        db.Get().locked = true
        writeLine("UI locked")
    end
end

Slash._handlers["unlock"] = function(_tokens)
    local db = KCDM.DB
    if type(db) == "table" and type(db.Get) == "function" then
        db.Get().locked = false
        writeLine("UI unlocked")
    end
end

-- === CONFIG ===

Slash._handlers["config"] = function(tokens)
    local key = tokens[2]
    local value = tokens[3]

    if not key or key == "showCharges" then
        writeLine("usage: /kcdm config iconSize|padding <value>")
        return
    end

    local db = KCDM.DB
    if type(db) == "table" and type(db.Get) == "function" then
        local config = db.Get().config
        if type(config) == "table" then
            config[key] = tonumber(value) or value
            writeLine(string.format("Config %s set to %s", key, tostring(value)))
        end
    end
end

-- === REFRESH ===

Slash._handlers["refresh"] = function()
    requestRefresh()
    writeLine(Utils.t("SLASH_REFRESHED", "refreshed"))
end

-- === PURGE ===

-- === INDEX (debug searchStore) ===

Slash._handlers["index"] = function(tokens)
    local query = tokens[2]
    local spellIndex = KCDM.SpellIndex:Instance()
    if type(spellIndex) ~= "table" or type(spellIndex.searchStore) ~= "table" then
        writeLine("Spell index not available")
        return
    end

    if query == "rescan" then
        local visibility = KCDM.Visibility
        if type(visibility) == "table"
            and type(visibility.InCombatLockdown) == "function"
            and visibility.InCombatLockdown()
        then
            writeLine("cannot rescan in combat")
            return
        end

        if type(spellIndex.ScanAll) == "function" then
            if spellIndex:ScanAll() then
                writeLine("rescanned")
            else
                writeLine("cannot rescan in combat")
            end
        else
            writeLine("Spell index not available")
        end
        return
    end

    if query == "cdm" then
        local C_CDM = _G.C_CooldownViewer
        if type(C_CDM) ~= "table" then
            writeLine("C_CooldownViewer not available")
            return
        end
        local api = KCDM.ApiService
        local filter = tokens[3] and string.lower(tokens[3]) or nil
        local catNames = { [-2] = "HiddenAura", [-1] = "HiddenSpell",
            [0] = "Essential", [1] = "Utility",
            [2] = "TrackedBuff", [3] = "TrackedBar" }
        for _, cat in ipairs({ -2, -1, 0, 1, 2, 3 }) do
            local ok, ids = pcall(C_CDM.GetCooldownViewerCategorySet, cat, true)
            if ok and type(ids) == "table" then
                for _, cdID in ipairs(ids) do
                    local okI, info = pcall(C_CDM.GetCooldownViewerCooldownInfo, cdID)
                    if okI and type(info) == "table" then
                        local name = "?"
                        if api then
                            local si = api.GetSpellInfo(info.spellID)
                            if si and si.name then name = si.name end
                        end
                        if not filter or string.find(string.lower(name), filter, 1, true) then
                            writeLine(string.format(
                                "  [%s] name=%s spellID=%s override=%s tooltip=%s isKnown=%s selfAura=%s hasAura=%s",
                                catNames[cat] or tostring(cat),
                                name,
                                tostring(info.spellID),
                                tostring(info.overrideSpellID),
                                tostring(info.overrideTooltipSpellID),
                                tostring(info.isKnown),
                                tostring(info.selfAura),
                                tostring(info.hasAura)))
                        end
                    end
                end
            end
        end
        return
    end

    if not query or query == "" then
        writeLine("usage: /kcdm index <name> | /kcdm index rescan")
        return
    end

    local q = string.lower(query)
    local found = 0
    for nameLower, list in pairs(spellIndex.searchStore) do
        if string.find(nameLower, q, 1, true) then
            for _, entry in ipairs(list) do
                writeLine(string.format("  %s  id=%d  type=%s  unit=%s  source=%s",
                    entry.name or "?",
                    entry.id or 0,
                    tostring(entry.type),
                    tostring(entry.unit),
                    tostring(entry.source)))
                found = found + 1
            end
        end
    end
    if found == 0 then
        writeLine("no matches for '" .. query .. "'")
    end
end

Slash._handlers["purge"] = function(tokens)
    local query = tokens[2]
    if not query or query == "" then
        writeLine("usage: /kcdm purge <spellID>")
        return
    end
    local spellID = tonumber(query)
    if not spellID then
        writeLine("usage: /kcdm purge <spellID>")
        return
    end
    local spellIndex = KCDM.SpellIndex:Instance()
    if type(spellIndex) ~= "table" or type(spellIndex.RemoveFromCache) ~= "function" then
        writeLine("Spell index not available")
        return
    end
    spellIndex:RemoveFromCache(spellID)
    writeLine(string.format("Purged spell %d from spell index cache", spellID))
end

-- === KNOWN ===

Slash._handlers["known"] = function(tokens)
    local subCommand = tokens[2]
    local api = KCDM.ApiService
    local spellIndex = KCDM.SpellIndex:Instance()

    if not api or not spellIndex then
        writeLine("Spell services not available")
        return
    end

    if subCommand == "refresh" then
        if spellIndex:ClearKnownCache() then
            writeLine("known cache cleared")
        else
            writeLine("cannot clear known cache in combat")
        end
        return
    end

    local spellID = tonumber(subCommand)
    if spellID then
        local spellName = api.GetSpellName(spellID)
        if type(spellName) == "string" and spellName ~= "" and not Secret.Is(spellName) then
            writeLine(string.format("Spell: %s (ID:%d)", spellName, spellID))
        else
            writeLine(string.format("Spell: ??? (ID:%d)", spellID))
        end

        local baseID = api.FindBaseSpellByID(spellID)
        writeLine(string.format(
            "  Base spell ID: %d%s",
            baseID,
            baseID ~= spellID and " (resolved)" or " (same)"
        ))

        local playerKey = "spell:" .. spellID .. ":player"
        local petKey    = "spell:" .. spellID .. ":pet"
        local basePlayerKey = "spell:" .. baseID .. ":player"
        local basePetKey    = "spell:" .. baseID .. ":pet"

        writeLine(string.format("  IsKnown(spellID:player): %s", tostring(spellIndex:IsKnown(playerKey))))
        writeLine(string.format("  IsKnown(spellID:pet):    %s", tostring(spellIndex:IsKnown(petKey))))
        writeLine(string.format("  IsKnown(baseID:player): %s", tostring(spellIndex:IsKnown(basePlayerKey))))
        writeLine(string.format("  IsKnown(baseID:pet):    %s", tostring(spellIndex:IsKnown(basePetKey))))
        return
    end

    local count = spellIndex:GetKnownCount()
    writeLine(string.format("Known spells cache: %d entries", count))
end

-- === HASAURA ===

-- === DISPLAY MODE ===

Slash._handlers["displaymode"] = function(tokens)
    local idStr = tokens[2]
    local modeStr = tokens[3] and tostring(tokens[3]):lower() or nil

    local VALID_MODES = { maintenance = true, cooldown = true, auto = true }

    if not idStr or not modeStr or not VALID_MODES[modeStr] then
        writeLine("Usage: /kcdm displaymode <spellID|itemID> <maintenance|cooldown|auto>")
        writeLine("  maintenance = show aura, warn when missing")
        writeLine("  cooldown    = show CD timer")
        writeLine("  auto        = reclassify from CDM data")
        writeLine("  Runtime only, resets on reload.")
        return
    end

    local spellID = tonumber(idStr)
    if not spellID then
        writeLine("Invalid ID: " .. tostring(idStr))
        return
    end

    local dataStore = KCDM.DataStore
    if not dataStore then
        writeLine("DataStore not available")
        return
    end

    local entries = dataStore.GetEntriesBySpellID(spellID)
    if type(entries) ~= "table" or not next(entries) then
        writeLine("No tracked entry for " .. spellID)
        return
    end

    for key, entry in pairs(entries) do
        local resolved
        if modeStr == "auto" then
            resolved = dataStore.ClassifyDisplayMode(entry.type, entry.id)
        else
            resolved = modeStr
        end
        entry.displayMode = resolved
        writeLine(string.format("%s: displayMode=%s (%s)", key, resolved, modeStr))
    end
    requestRefresh()
end

-- === STOCK CDM TOGGLE ===

Slash._handlers["stockcdm"] = function(_tokens)
    local STOCK_CDM_FRAME_NAMES = {
        "EssentialCooldownViewer",
        "UtilityCooldownViewer",
        "BuffIconCooldownViewer",
        "BuffBarCooldownViewer",
        "CooldownViewerFrame",
        "CooldownViewer",
    }
    local anyFound = false
    for _, frameName in ipairs(STOCK_CDM_FRAME_NAMES) do
        local f = rawget(_G, frameName)
        if type(f) == "table" then
            anyFound = true
            local isHidden = type(f.GetScale) == "function" and f:GetScale() < 0.01
            if isHidden then
                if type(f.SetScale) == "function" then pcall(f.SetScale, f, 1) end
                if type(f.SetAlpha) == "function" then pcall(f.SetAlpha, f, 1) end
                if type(f.ClearAllPoints) == "function" then pcall(f.ClearAllPoints, f) end
                if type(f.SetPoint) == "function" then
                    pcall(f.SetPoint, f, "CENTER", _G.UIParent, "CENTER", 0, 0)
                end
                if type(f.SetFrameStrata) == "function" then pcall(f.SetFrameStrata, f, "MEDIUM") end
            else
                if type(f.SetScale) == "function" then pcall(f.SetScale, f, 0.001) end
                if type(f.SetAlpha) == "function" then pcall(f.SetAlpha, f, 0) end
                if type(f.ClearAllPoints) == "function" then pcall(f.ClearAllPoints, f) end
                if type(f.SetPoint) == "function" then
                    pcall(f.SetPoint, f, "BOTTOMRIGHT", _G.UIParent, "BOTTOMRIGHT", 10000, -10000)
                end
                if type(f.SetFrameStrata) == "function" then pcall(f.SetFrameStrata, f, "BACKGROUND") end
            end
        end
    end
    if anyFound then
        local sample = rawget(_G, "EssentialCooldownViewer")
        local nowHidden = sample and type(sample.GetScale) == "function" and sample:GetScale() < 0.01
        writeLine("Stock CDM: " .. (nowHidden and "hidden" or "visible"))
    else
        writeLine("No stock CDM frames found")
    end
end

-- === DEBUG ===

Slash._handlers["debug"] = function(tokens)
    local subCommand = tokens[2]
    local Debug = KCDM.Debug
    if not Debug then
        writeLine("Debug module not available")
        return
    end

    if subCommand == "on" or subCommand == "enable" then
        writeLine("Debug mode " .. (Debug.SetEnabled(true) and "enabled" or "disabled"))
    elseif subCommand == "off" or subCommand == "disable" then
        writeLine("Debug mode " .. (Debug.SetEnabled(false) and "enabled" or "disabled"))
    elseif subCommand == nil or subCommand == "" then
        writeLine("Debug mode " .. (Debug.Toggle() and "enabled" or "disabled"))
    elseif subCommand == "search" then
        Debug.Search(tokens[3], tonumber(tokens[4]) or 20)
    elseif subCommand == "id" then
        Debug.FindById(tonumber(tokens[3]))
    elseif subCommand == "type" then
        Debug.ListByType(tokens[3])
    elseif subCommand == "cdminfo" then
        Debug.ShowCDMFrames()
    elseif subCommand == "cooldown" or subCommand == "cd" then
        Debug.ShowCooldownState(tonumber(tokens[3]))
    elseif subCommand == "bars" or subCommand == "resourcebar" then
        Debug.ShowResourceBarState()
    elseif subCommand == "cdm" then
        local STOCK_CDM_FRAME_NAMES = {
            "EssentialCooldownViewer",
            "UtilityCooldownViewer",
            "BuffIconCooldownViewer",
            "BuffBarCooldownViewer",
            "CooldownViewerFrame",
            "CooldownViewer",
        }
        local anyFound = false
        for _, frameName in ipairs(STOCK_CDM_FRAME_NAMES) do
            local f = rawget(_G, frameName)
            if type(f) == "table" then
                anyFound = true
                local isHidden = type(f.GetScale) == "function" and f:GetScale() < 0.01
                if isHidden then
                    if type(f.SetScale) == "function" then pcall(f.SetScale, f, 1) end
                    if type(f.SetAlpha) == "function" then pcall(f.SetAlpha, f, 1) end
                    if type(f.ClearAllPoints) == "function" then pcall(f.ClearAllPoints, f) end
                    if type(f.SetPoint) == "function" then
                        pcall(f.SetPoint, f, "CENTER", _G.UIParent, "CENTER", 0, 0)
                    end
                    if type(f.SetFrameStrata) == "function" then pcall(f.SetFrameStrata, f, "MEDIUM") end
                    writeLine(frameName .. ": shown")
                else
                    if type(f.SetScale) == "function" then pcall(f.SetScale, f, 0.001) end
                    if type(f.SetAlpha) == "function" then pcall(f.SetAlpha, f, 0) end
                    if type(f.ClearAllPoints) == "function" then pcall(f.ClearAllPoints, f) end
                    if type(f.SetPoint) == "function" then
                        pcall(f.SetPoint, f, "BOTTOMRIGHT", _G.UIParent, "BOTTOMRIGHT", 10000, -10000)
                    end
                    if type(f.SetFrameStrata) == "function" then pcall(f.SetFrameStrata, f, "BACKGROUND") end
                    writeLine(frameName .. ": hidden")
                end
            end
        end
        if not anyFound then
            writeLine("No stock CDM frames found")
        end
    else
        writeLine("Debug commands:")
        writeLine("  /kcdm debug [on|off|enable|disable] - Toggle debug mode")
        writeLine("  /kcdm debug search <text> [limit]   - Search text index")
        writeLine("  /kcdm debug id <spellID>             - Find all matches for ID")
        writeLine("  /kcdm debug type <spell|aura|pet>    - List entries by type")
        writeLine("  /kcdm debug cdm                      - Toggle stock CDM frame visibility")
        writeLine("  /kcdm debug cdminfo                  - Show CDM frame contents")
        writeLine("  /kcdm debug cooldown <spellID>       - Show cooldown state for spell")
        writeLine("  /kcdm debug bars                     - Show resource bar state")
    end
end

-- === SPELL DURATION TEST ===

Slash._handlers["charges"] = function(tokens)
    local spellID = tonumber(tokens[2])
    if not spellID then
        writeLine("Usage: /kcdm charges <spellID>")
        return
    end

    -- Secret-safe: tostring(secret) / concat in AddMessage will crash chat frame.
    -- Stringify only after type check + secret guard.
    local function s(v)
        if v == nil then return "nil" end
        if issecretvalue(v) then return "<secret>" end
        local t = type(v)
        if t == "number" or t == "boolean" or t == "string" then
            return tostring(v)
        end
        return "<" .. t .. ">"
    end

    local C_Spell = _G.C_Spell
    writeLine("spell " .. spellID .. ":")

    if C_Spell and type(C_Spell.GetSpellCharges) == "function" then
        local ok, data = pcall(C_Spell.GetSpellCharges, spellID)
        if ok and type(data) == "table" then
            writeLine("  GetSpellCharges: current=" .. s(data.currentCharges)
                .. " max=" .. s(data.maxCharges)
                .. " cdStart=" .. s(data.cooldownStartTime)
                .. " cdDur=" .. s(data.cooldownDuration))
        else
            writeLine("  GetSpellCharges: nil / not table (ok=" .. s(ok) .. ")")
        end
    end

    if C_Spell and type(C_Spell.GetSpellDisplayCount) == "function" then
        local ok, count = pcall(C_Spell.GetSpellDisplayCount, spellID)
        writeLine("  GetSpellDisplayCount: " .. s(count) .. " (ok=" .. s(ok) .. ")")
    end

    local api = KCDM.ApiService
    if api and type(api.GetSpellCharges) == "function" then
        local charges = api.GetSpellCharges(spellID)
        writeLine("  ApiService.GetSpellCharges: " .. s(charges))
    end

    local DataStore = KCDM.DataStore
    if DataStore and type(DataStore.Get) == "function" then
        local entry = DataStore.Get("spell:" .. spellID .. ":player")
        if type(entry) == "table" then
            writeLine("  Entry state:")
            writeLine("    hasChargeSystem=" .. s(entry.hasChargeSystem))
            writeLine("    charges=" .. s(entry.charges))
            if type(entry.GetAltValue) == "function" then
                local ok, alt = pcall(entry.GetAltValue, entry)
                writeLine("    GetAltValue()=" .. s(alt) .. " (ok=" .. s(ok) .. ")")
            end
            if type(entry.GetActiveAura) == "function" then
                local ok, rec, kind = pcall(entry.GetActiveAura, entry)
                if ok and type(rec) == "table" then
                    -- auraInstanceID is NeverSecret; applications may be secret.
                    writeLine("    GetActiveAura: kind=" .. s(kind)
                        .. " apps=" .. s(rec.applications)
                        .. " id=" .. s(rec.auraInstanceID))
                else
                    writeLine("    GetActiveAura: nil")
                end
            end
        else
            writeLine("  Entry: not in DataStore (spell:" .. spellID .. ":player)")
        end
    end
end

Slash._handlers["testdur"] = function(tokens)
    local spellID = tonumber(tokens[2])
    if not spellID then
        writeLine("Usage: /kcdm testdur <spellID>  (e.g. /kcdm testdur 980)")
        return
    end

    local C_Spell = _G.C_Spell
    if not C_Spell or not C_Spell.GetSpellCooldownDuration then
        writeLine("C_Spell.GetSpellCooldownDuration not available")
        return
    end

    local ok, durObj = pcall(C_Spell.GetSpellCooldownDuration, spellID)
    if not ok then
        writeLine("Error: " .. tostring(durObj))
        return
    end

    if not durObj then
        writeLine("spell " .. spellID .. ": returned nil (no active cooldown/aura)")
        return
    end

    local info = "spell " .. spellID .. ": DurationObject exists"

    -- Probe available methods
    if type(durObj.IsZero) == "function" then
        local zOk, isZero = pcall(durObj.IsZero, durObj)
        info = info .. " | IsZero=" .. (zOk and tostring(isZero) or "err")
    end

    if type(durObj.GetRemainingDuration) == "function" then
        local rOk, remaining = pcall(durObj.GetRemainingDuration, durObj)
        if rOk and remaining then
            if not issecretvalue(remaining) then
                info = info .. " | remaining=" .. string.format("%.1f", remaining)
            else
                info = info .. " | remaining=SECRET"
            end
        else
            info = info .. " | remaining=nil"
        end
    end

    if type(durObj.GetTotalDuration) == "function" then
        local tOk, total = pcall(durObj.GetTotalDuration, durObj)
        if tOk and total then
            if not issecretvalue(total) then
                info = info .. " | total=" .. string.format("%.1f", total)
            else
                info = info .. " | total=SECRET"
            end
        else
            info = info .. " | total=nil"
        end
    end

    -- Test: can we install it on a cooldown widget?
    info = info .. " | type=" .. type(durObj)

    writeLine(info)
end

-- === CDM BRIDGE DEBUG ===

Slash._handlers["cdm"] = function(tokens)
    local spellID = tonumber(tokens[2])
    if not spellID then
        writeLine("Usage: /kcdm cdm <spellID>")
        return
    end

    local CDMBridge = KCDM.CDMBridge
    if not CDMBridge then
        writeLine("CDMBridge not available")
        return
    end

    local isActive = CDMBridge.IsSpellActive(spellID)
    local hasAura = CDMBridge.SpellHasAura(spellID)
    local selfAura = CDMBridge.IsSpellSelfAura(spellID)
    local activeAuras, hookedFrames, spellAuraInfo, spellToInstanceID = CDMBridge.GetDebugState()
    writeLine("spell=" .. spellID)
    writeLine("  isActive=" .. tostring(isActive))
    writeLine("  hasAura=" .. tostring(hasAura) .. " selfAura=" .. tostring(selfAura))
    writeLine("  activeAuras[id]=" .. tostring(activeAuras[spellID]))
    local auraInfo = spellToInstanceID and spellToInstanceID[spellID]
    if type(auraInfo) == "table" then
        writeLine("  instanceID=" .. tostring(auraInfo.instanceID) .. " unit=" .. tostring(auraInfo.unit))
    elseif auraInfo then
        writeLine("  instanceID=" .. tostring(auraInfo) .. " (legacy)")
    else
        writeLine("  instanceID=nil")
    end

    -- Count hooked frames
    local hookCount = 0
    for _ in pairs(hookedFrames) do hookCount = hookCount + 1 end
    writeLine("  hookedFrames=" .. hookCount)

    -- Check if we have aura info
    if spellAuraInfo and spellAuraInfo[spellID] then
        local info = spellAuraInfo[spellID]
        writeLine("  cdmInfo: hasAura=" .. tostring(info.hasAura) .. " selfAura=" .. tostring(info.selfAura))
    else
        writeLine("  cdmInfo: NOT FOUND (PopulateAuraInfo missed this spell)")
    end

    -- Check entry state
    local dataStore = KCDM.DataStore
    if dataStore then
        local entries = dataStore.GetEntriesBySpellID(spellID)
        if entries then
            for key, entry in pairs(entries) do
                local hasActiveAura = type(entry.HasActiveAura) == "function" and entry:HasActiveAura()
                local pending = entry.pendingIntent and "yes" or "no"
                writeLine("  entry " .. key .. ": displayMode=" .. tostring(entry.displayMode)
                    .. " hasActiveAura=" .. tostring(hasActiveAura) .. " pending=" .. pending)
            end
        end
    end

    -- Scan all hooked CDM frames for this spellID in any field
    writeLine("  --- CDM frame scan for " .. spellID .. " ---")
    local found = false
    for frame in pairs(hookedFrames) do
        local info = frame.cooldownInfo
            or (type(frame.GetCooldownInfo) == "function" and frame:GetCooldownInfo())
        if type(info) == "table" then
            local match = false
            if info.spellID == spellID then match = true end
            if info.overrideSpellID == spellID then match = true end
            if match then
                found = true
                writeLine(string.format("  MATCH: spell=%s override=%s auraID=%s unit=%s",
                    tostring(info.spellID), tostring(info.overrideSpellID),
                    tostring(frame.auraInstanceID), tostring(frame.auraDataUnit)))
            end
        end
    end
    if not found then
        writeLine("  NO CDM frame contains " .. spellID)
    end

    -- Test nameplate resolution
    local np = CDMBridge.ResolveTargetNameplate()
    writeLine("  nameplate=" .. tostring(np))

    -- Test FetchTargetAuraDuration
    local durObj = CDMBridge.GetTargetAuraDuration(spellID)
    writeLine("  durObj=" .. (durObj and "YES" or "nil"))
end

-- === AURA DURATION TEST (nameplate) ===

Slash._handlers["testaura"] = function(tokens)
    local spellID = tonumber(tokens[2])
    if not spellID then
        writeLine("Usage: /kcdm testaura <spellID>  (e.g. /kcdm testaura 980)")
        writeLine("Tests GetAuraDuration on the target's nameplate for each cached aura")
        return
    end

    -- Resolve target → nameplate
    local AuraCache = KCDM.AuraCache
    if not AuraCache then
        writeLine("AuraCache not available")
        return
    end

    local npUnit = AuraCache.ResolveUnit("target")
    writeLine("resolved target → " .. tostring(npUnit))

    -- Show all cached instances on this unit
    local cacheData, cacheAliases = AuraCache.GetDebugState()
    local ud = cacheData[npUnit]
    if not ud then
        writeLine("no cache data for " .. npUnit)
        return
    end

    local instanceCount = 0
    for id, record in pairs(ud.instances) do
        instanceCount = instanceCount + 1
        local line = "  id=" .. tostring(id)
            .. " spell=" .. tostring(record.spellId)
            .. " mine=" .. tostring(record.isMine)

        -- Test GetAuraDuration on this instance
        local durOk, durObj = pcall(C_UnitAuras.GetAuraDuration, npUnit, id)
        if durOk and durObj then
            local zOk, isZero = pcall(durObj.IsZero, durObj)
            line = line .. " | dur=YES zero=" .. (zOk and tostring(isZero) or "err")
            if type(durObj.GetRemainingDuration) == "function" then
                local rOk, rem = pcall(durObj.GetRemainingDuration, durObj)
                if rOk and rem and not issecretvalue(rem) then
                    line = line .. " rem=" .. string.format("%.1f", rem)
                elseif rOk and rem then
                    line = line .. " rem=SECRET"
                end
            end
        elseif durOk then
            line = line .. " | dur=nil"
        else
            line = line .. " | dur=ERR:" .. tostring(durObj)
        end

        writeLine(line)
    end

    writeLine(instanceCount .. " instances cached for " .. npUnit)

    -- Also show bySpell for requested spell
    local bySpell = ud.bySpell and ud.bySpell[spellID]
    if bySpell then
        local ids = {}
        for id in pairs(bySpell) do ids[#ids + 1] = tostring(id) end
        writeLine("bySpell[" .. spellID .. "] = {" .. table.concat(ids, ", ") .. "}")
    else
        writeLine("bySpell[" .. spellID .. "] = empty")
    end

    -- Show alias state
    writeLine("alias[target] = " .. tostring(cacheAliases and cacheAliases["target"] or "nil"))
end

-- === ERRORS ===

Slash._handlers["errors"] = function(tokens)
    local subCommand = tokens[2]
    local Error = KCDM.Error

    if not Error then
        writeLine("Error module not available")
        return
    end

    if subCommand == "clear" then
        Error.ClearErrors()
        writeLine("Errors cleared")
        return
    end

    if subCommand == "chat" then
        local toggle = tokens[3]
        if toggle == "on" then
            Error.SetChatLoggingEnabled(true)
            writeLine("Chat error logging enabled")
        elseif toggle == "off" then
            Error.SetChatLoggingEnabled(false)
            writeLine("Chat error logging disabled")
        else
            local current = Error.IsChatLoggingEnabled()
            writeLine("Chat logging: " .. (current and "on" or "off") .. " (use /kcdm errors chat on|off)")
        end
        return
    end

    local count = Error.GetErrorCount()
    if count == 0 then
        writeLine("No errors logged")
        return
    end

    writeLine(count .. " error(s):")
    local errors = Error.GetErrors()
    local shown = 0
    for _, entry in pairs(errors) do
        if type(entry) == "table" then
            shown = shown + 1
            if shown > 30 then
                writeLine("... (" .. (count - 30) .. " more, use /kcdm errors clear to reset)")
                break
            end
            local msg = tostring(entry.title)
            if entry.message and entry.message ~= entry.title then
                msg = msg .. " | " .. tostring(entry.message)
            end
            if entry.count and entry.count > 1 then
                msg = msg .. " (x" .. tostring(entry.count) .. ")"
            end
            writeLine("  " .. msg)
        end
    end
end

-- === REVERSEFILL ===

local RESOURCE_BAR_ALIASES = {
    primary = "primaryResourceBar",
    secondary = "secondaryResourceBar",
    health = "healthBar",
    hp = "healthBar",
    mana = "primaryResourceBar",
    power = "primaryResourceBar",
}

local function parseBool(str)
    if type(str) ~= "string" then return nil end
    local s = str:lower()
    if s == "true" or s == "1" or s == "on" or s == "yes" then return true end
    if s == "false" or s == "0" or s == "off" or s == "no" then return false end
    return nil
end

Slash._handlers["reverse"] = function(tokens)
    local resource = tokens[2]
    local valueStr = tokens[3]

    if not resource then
        writeLine("usage: /kcdm reverse <primary|secondary|health> [true|false]")
        writeLine("  omit value to toggle")
        return
    end

    local barKey = RESOURCE_BAR_ALIASES[resource:lower()]
    if not barKey then
        writeLine("unknown resource: " .. resource)
        writeLine("  valid: primary, secondary, health")
        return
    end

    local db = KCDM.DB and KCDM.DB.Get and KCDM.DB.Get()
    if type(db) ~= "table" or type(db[barKey]) ~= "table" then
        writeLine("profile not loaded")
        return
    end

    local current = db[barKey].reverseFill == true
    local nextValue
    if valueStr == nil then
        nextValue = not current
    else
        local parsed = parseBool(valueStr)
        if parsed == nil then
            writeLine("invalid value: " .. valueStr .. " (use true|false)")
            return
        end
        nextValue = parsed
    end

    db[barKey].reverseFill = nextValue
    writeLine(string.format("%s.reverseFill = %s", barKey, tostring(nextValue)))

    if KCDM.UI and KCDM.UI.ResourceBar and KCDM.UI.ResourceBar.Refresh then
        KCDM.UI.ResourceBar.Refresh()
    end
end

KCDM.Slash = Slash
