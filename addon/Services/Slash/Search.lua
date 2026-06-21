-- Services/Slash/Search.lua — /kcdm search and /kcdm delete handlers.

local Slash = KCDM.Module("Slash")

local writeLine = Slash._write
local requestRefresh = Slash._requestRefresh

-- === SEARCH HELPERS ===

local function parseTypeAndId(query)
    if not query then
        return nil, nil
    end

    local entryType, idStr = query:match("^(%a+):(%d+)$")
    if entryType and idStr then
        return entryType:lower(), tonumber(idStr)
    end

    local id = tonumber(query)
    return nil, id
end

local function findCooldownsByTypeAndId(entryType, id)
    local db = KCDM.DB
    if type(db) ~= "table"
        or type(db.Groups) ~= "table"
        or type(db.Groups.GetAll) ~= "function" then
        return {}
    end

    local found = {}
    local groups = db.Groups.GetAll()
    if type(groups) ~= "table" then
        return found
    end

    for groupIndex, group in ipairs(groups) do
        if type(group) == "table" then
            local entries = type(db.Groups) == "table"
                and type(db.Groups.GetEntries) == "function"
                and db.Groups.GetEntries(groupIndex) or {}
            for entryIndex, entry in ipairs(entries) do
                if type(entry) == "table"
                    and entry.type == entryType
                    and entry.id == id then
                    local groupName = group.name or string.format("Group %d", groupIndex)
                    table.insert(found, {
                        groupIndex = groupIndex,
                        entryIndex = entryIndex,
                        groupName = groupName,
                        entry = entry,
                    })
                end
            end
        end
    end

    return found
end

local function handleSearch(tokens, slashText)
    local query = tokens[2]

    if not query or query == "" then
        local allText = slashText or ""
        local afterCmd = allText:match("^%s*%S+%s+(.+)$")
        query = afterCmd
    end

    if not query or query == "" then
        writeLine("usage: /kcdm search <name or type:id>")
        return
    end

    local queryLower = query:lower()
    local results = {}

    local spellIndex = KCDM.SpellIndex
    if type(spellIndex) == "table" and type(spellIndex.SearchAll) == "function" then
        results = spellIndex:SearchAll(queryLower)
    end

    if #results == 0 then
        writeLine(string.format("No results for '%s'", query))
        return
    end

    local limit = 10
    writeLine(string.format("Results for '%s' (showing %d of %d):", query, math.min(#results, limit), #results))
    for i = 1, math.min(#results, limit) do
        local r = results[i]
        if type(r) == "table" then
            local entryType = r.type or "spell"
            local id = r.id or 0
            local name = r.name or r.spellName or ""
            writeLine(string.format("  %s:%d %s", entryType, id, name))
        end
    end
end

-- === DELETE HELPERS ===

local function deleteCooldownFromGroup(groupIndex, entryType, id)
    local db = KCDM.DB
    if type(db) ~= "table" or type(db.Groups) ~= "table" then
        return
    end

    local entries = type(db.Groups.GetEntries) == "function" and db.Groups.GetEntries(groupIndex) or {}
    for i, entry in ipairs(entries) do
        if type(entry) == "table"
            and entry.type == entryType
            and entry.id == id then
            db.Groups.RemoveEntry(groupIndex, i)
            return
        end
    end
end

local function handleDelete(tokens)
    local query = tokens[2]
    if not query then
        writeLine("usage: /kcdm delete <type:id> [groupIndex]")
        return
    end

    local entryType, numericId = parseTypeAndId(query)
    if not entryType or not numericId then
        writeLine("usage: /kcdm delete <type:id> [groupIndex]")
        writeLine("  e.g. /kcdm delete spell:12345")
        return
    end

    local targetGroupIndex = tonumber(tokens[3])
    local found = findCooldownsByTypeAndId(entryType, numericId)

    if #found == 0 then
        writeLine(string.format("No %s:%d found in any group", entryType, numericId))
        return
    end

    local deleted = 0
    for _, match in ipairs(found) do
        if not targetGroupIndex or match.groupIndex == targetGroupIndex then
            deleteCooldownFromGroup(match.groupIndex, entryType, numericId)
            writeLine(string.format("Removed %s:%d from group '%s'", entryType, numericId, match.groupName))
            deleted = deleted + 1
        end
    end

    if deleted > 0 then
        requestRefresh()
    else
        writeLine(string.format("Failed to remove %s:%d", entryType, numericId))
    end
end

-- === REGISTER HANDLERS ===

Slash._handlers["search"] = handleSearch
Slash._handlers["delete"] = handleDelete

KCDM.Slash = Slash
