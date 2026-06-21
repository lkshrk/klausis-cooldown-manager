local Debug = KCDM.Module("Debug")

Debug.isEnabled = false

function Debug.SetEnabled(enabled)
    Debug.isEnabled = enabled == true
    return Debug.isEnabled
end

function Debug.Toggle()
    Debug.isEnabled = not Debug.isEnabled
    return Debug.isEnabled
end

function Debug.GetEnabled()
    return Debug.isEnabled
end

function Debug.Log(msg)
    if not Debug.isEnabled then return end
    local printFn = rawget(_G, 'print')
    if type(printFn) == 'function' then
        printFn('|cFF00FF00[KCDM]|r ' .. tostring(msg))
    end
end

local function printHeader(title)
    print(string.format("|cFF00FF00[KCDM Debug]|r === %s ===", title))
end

local function printLine(label, value)
    print(string.format("|cFF00FF00[KCDM Debug]|r %s: %s", label, tostring(value)))
end

local function printFooter()
    print("|cFF00FF00[KCDM Debug]|r === End ===")
end

function Debug.Search(text, limit)
    if type(text) ~= "string" or text == "" then
        print("|cFFFF0000[KCDM Debug]|r Usage: /kcdmdebug search <text> [limit]")
        return
    end

    limit = tonumber(limit) or 20
    local SpellIndex = KCDM.SpellIndex
    if not SpellIndex then
        print("|cFFFF0000[KCDM Debug]|r SpellIndex not available")
        return
    end

    printHeader(string.format("Search Results for '%s'", text))

    local results = SpellIndex:SearchAll(text, limit)
    local total = 0
    for _, list in pairs(results) do
        total = total + #list
    end

    printLine("Total matches", total)
    print("")

    for typeName, list in pairs(results) do
        if #list > 0 then
            printLine("Type", typeName)
            for i, entry in ipairs(list) do
                if i > 10 then
                    printLine("...", string.format("+%d more", #list - 10))
                    break
                end
                print(string.format("|cFF00FF00[KCDM Debug]|r   [%d] ID=%d Score=%.2f",
                    i, entry.id, entry.score or 0))
            end
            print("")
        end
    end

    printFooter()
end

function Debug.FindById(id)
    id = tonumber(id)
    if not id then
        print("|cFFFF0000[KCDM Debug]|r Usage: /kcdmdebug id <spellID>")
        return
    end

    printHeader(string.format("All Matches for ID %d", id))

    local DB = KCDM.DB
    local SpellIndex = KCDM.SpellIndex
    local found = false

    if SpellIndex then
        local store = SpellIndex:GetStore()
        if store and store[id] then
            printLine("In SpellIndex", "Yes")
            found = true
        end
    end

    if DB and DB.Groups.GetAll then
        local groups = DB.Groups.GetAll()
        if type(groups) == "table" then
            printLine("Groups searched", #groups)
            for groupIndex, group in ipairs(groups) do
                local entries = type(DB.Groups.GetEntries) == "function" and DB.Groups.GetEntries(groupIndex) or {}
                for _, entry in ipairs(entries) do
                    if entry.id == id then
                        found = true
                        print(string.format("|cFF00FF00[KCDM Debug]|r   Group %d (%s): type=%s unit=%s",
                            groupIndex,
                            group.name or "unnamed",
                            entry.type or "unknown",
                            entry.unit or "player"))
                    end
                end
            end
        end
    end

    if not found then
        printLine("Result", "Not found")
    end

    printFooter()
end

function Debug.ListByType(entryType)
    if type(entryType) ~= "string" or entryType == "" then
        print("|cFFFF0000[KCDM Debug]|r Usage: /kcdmdebug type <spell|item|pet>")
        return
    end

    entryType = entryType:lower()
    if entryType ~= "spell" and entryType ~= "item" and entryType ~= "pet" then
        print("|cFFFF0000[KCDM Debug]|r Type must be: spell, item, or pet")
        return
    end

    printHeader(string.format("All %s Entries", entryType:upper()))

    local DB = KCDM.DB
    if not DB or not DB.Groups.GetAll then
        print("|cFFFF0000[KCDM Debug]|r DB not available")
        return
    end

    local groups = DB.Groups.GetAll()
    if type(groups) ~= "table" then
        print("|cFFFF0000[KCDM Debug]|r No groups found")
        return
    end

    local total = 0
    for groupIndex, group in ipairs(groups) do
        local entries = type(DB.Groups.GetEntries) == "function" and DB.Groups.GetEntries(groupIndex) or {}
        local groupMatches = {}

        for _, entry in ipairs(entries) do
            if entry.type == entryType then
                table.insert(groupMatches, entry)
                total = total + 1
            end
        end

        if #groupMatches > 0 then
            print(string.format("|cFF00FF00[KCDM Debug]|r Group %d (%s): %d entries",
                groupIndex,
                group.name or "unnamed",
                #groupMatches))
            for i, entry in ipairs(groupMatches) do
                if i > 5 then
                    printLine("  ...", string.format("+%d more", #groupMatches - 5))
                    break
                end
                print(string.format("|cFF00FF00[KCDM Debug]|r   ID=%d unit=%s",
                    entry.id,
                    entry.unit or "player"))
            end
        end
    end

    printLine("Total", total .. " " .. entryType .. " entries")
    printFooter()
end

function Debug.ShowCDMFrames()
    printHeader("CDM Frames Display")

    local MagicValues = KCDM.MagicValues
    local viewers = MagicValues and MagicValues.CDM_VIEWERS or {}
    local frameCount = 0

    for _, viewerName in ipairs(viewers) do
        local viewer = _G[viewerName]
        if viewer then
            local ok, children = pcall(function()
                return { viewer:GetChildren() }
            end)

            if ok and children then
                printLine(viewerName, #children .. " children")
                frameCount = frameCount + 1

                for i, child in ipairs(children) do
                    if i <= 3 then
                        local info = ""
                        if child.cooldownInfo then
                            info = string.format(" spellID=%s", tostring(child.cooldownInfo.spellID))
                        end
                        if child.auraInstanceID then
                            info = info .. string.format(" auraID=%s", tostring(child.auraInstanceID))
                        end
                        print(string.format(
                            "|cFF00FF00[KCDM Debug]|r   [%d] %s%s",
                            i, child:GetName() or "unnamed", info
                        ))
                    elseif i == 4 then
                        print(string.format("|cFF00FF00[KCDM Debug]|r   ... and %d more", #children - 3))
                        break
                    end
                end
            else
                printLine(viewerName, "empty or error")
            end
        else
            printLine(viewerName, "not found")
        end
    end

    printLine("Total viewers with frames", frameCount)
    printFooter()
end

function Debug.ShowCooldownState(spellID)
    spellID = tonumber(spellID)
    if not spellID then
        print("|cFFFF0000[KCDM Debug]|r Usage: /kcdm debug cooldown <spellID>")
        return
    end

    printHeader(string.format("Cooldown State for Spell ID %d", spellID))

    local DataStore = KCDM.DataStore
    if not DataStore or not DataStore.GetOrCreate then
        print("|cFFFF0000[KCDM Debug]|r DataStore not available")
        return
    end

    -- Check all units for this spell
    local units = {"player", "pet", "target"}
    for _, unit in ipairs(units) do
        local key = KCDM.Entry and KCDM.Entry.ComposeKey and KCDM.Entry.ComposeKey("spell", spellID, unit)
        if key then
            local entry = DataStore.GetOrCreate(key)
            if entry then
                print(string.format("|cFF00FF00[KCDM Debug]|r Unit: %s", unit))
                printLine("  Key", key)
                printLine("  Configured unit", entry.unit or "nil")
                printLine("  Type", entry.type or "nil")

                local cd = entry.GetCooldown and entry:GetCooldown()
                if cd then
                    printLine("  Cooldown ok", tostring(cd.ok))
                    printLine("  Cooldown has auraTiming", tostring(cd.auraTiming ~= nil))
                    printLine("  Cooldown has cooldownTiming", tostring(cd.cooldownTiming ~= nil))
                    printLine("  Cooldown isOnFallbackUnit", tostring(cd.isOnFallbackUnit))
                    if cd.auraTiming then
                        printLine("  Found on unit", cd.auraTiming.unit or "nil")
                    end
                    printLine("  IsOnCooldown", tostring(entry:IsOnCooldown()))
                else
                    printLine("  Cooldown data", "nil")
                end
                print("")
            end
        end
    end

    printFooter()
end

function Debug.ShowResourceBarState()
    printHeader("Resource Bar State")

    local UI = KCDM.UI
    if not UI or not UI.ResourceBar then
        print("|cFFFF0000[KCDM Debug]|r ResourceBar not initialized")
        printFooter()
        return
    end

    local bars = {
        { key = "primary",   label = "Primary",   frame = "KCDM_PrimaryResourceBar" },
        { key = "secondary", label = "Secondary", frame = "KCDM_ResourceBar" },
        { key = "health",    label = "Health",    frame = "KCDM_HealthBar" },
    }

    for _, bar in ipairs(bars) do
        print(string.format("|cFF00FF00[KCDM Debug]|r --- %s Bar (%s) ---", bar.label, bar.key))

        local enabled = type(UI.ResourceBar.IsEnabled) == "function" and UI.ResourceBar.IsEnabled(bar.key)
        printLine("  Enabled", tostring(enabled))

        local f = type(UI.ResourceBar.GetFrameForBar) == "function" and UI.ResourceBar.GetFrameForBar(bar.key)
        if not f then
            printLine("  Frame", "not found")
        else
            local shown = type(f.IsShown) == "function" and f:IsShown()
            printLine("  Shown", tostring(shown))

            if f.StatusBar then
                local _, maxVal = f.StatusBar:GetMinMaxValues()
                local current = f.StatusBar:GetValue()
                local r, g, b = f.StatusBar:GetStatusBarColor()
                printLine("  StatusBar current/max", string.format("%s / %s",
                    tostring(current), tostring(maxVal)))
                printLine("  StatusBar color", string.format("r=%.2f g=%.2f b=%.2f",
                    r or 0, g or 0, b or 0))
            end

            if f.PredictionBar then
                local predShown = type(f.PredictionBar.IsShown) == "function" and f.PredictionBar:IsShown()
                printLine("  PredictionBar shown", tostring(predShown))
                if predShown then
                    local predVal = f.PredictionBar:GetValue()
                    local pr, pg, pb = f.PredictionBar:GetStatusBarColor()
                    printLine("  PredictionBar value", tostring(predVal))
                    printLine("  PredictionBar color", string.format("r=%.2f g=%.2f b=%.2f",
                        pr or 0, pg or 0, pb or 0))
                end
            end

            if f.AbsorbBar then
                local absShown = type(f.AbsorbBar.IsShown) == "function" and f.AbsorbBar:IsShown()
                printLine("  AbsorbBar shown", tostring(absShown))
                if absShown then
                    local absVal = f.AbsorbBar:GetValue()
                    printLine("  AbsorbBar value", tostring(absVal))
                end
            end
        end
        print("")
    end

    printFooter()
end

KCDM.Debug = Debug
