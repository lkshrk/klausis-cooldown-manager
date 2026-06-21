local SpellIndex = KCDM.Module("SpellIndex")
if type(SpellIndex) ~= "table" then
    SpellIndex = {}
    KCDM.SpellIndex = SpellIndex
end
SpellIndex._instance = nil
SpellIndex._initialized = false

local Secret = KCDM.Secret

local searchCache = {}
local SEARCH_CACHE_TTL = 2

local function isCombatLockedDown()
    local visibility = KCDM.Visibility
    return type(visibility) == "table"
        and type(visibility.InCombatLockdown) == "function"
        and visibility.InCombatLockdown()
end

SpellIndex.__index = SpellIndex

function SpellIndex.GetInstance()
    if not SpellIndex._instance then
        SpellIndex._instance = setmetatable({
            searchStore = {},
            cacheBuilt = false,
            knownSpells = {},
            -- CDM-sourced aura entries: keyed by entryKey, marked true when
            -- the CDM category classifies the spell as aura-bearing. These
            -- bypass the normal IsSpellKnown spellbook lookup.
            cdmAuraKeys = {},
        }, SpellIndex)
    end
    return SpellIndex._instance
end

function SpellIndex.Reset(self)
    self.searchStore = {}
    self.cacheBuilt = false
    self.knownSpells = {}
    self.cdmAuraKeys = {}
end

function SpellIndex.Instance()
    if SpellIndex._instance then
        return SpellIndex._instance
    end
    return SpellIndex.GetInstance()
end

function SpellIndex.GetStore()
    local db = KCDM.DB.Get()
    if not db then
        return
    end
    db.spellIndex = db.spellIndex or {}
    return db.spellIndex
end

function SpellIndex.AddToSearchList(self, nameLower, entry)
    local list = self.searchStore[nameLower]
    if not list then
        list = {}
        self.searchStore[nameLower] = list
    end

    for _, existing in ipairs(list) do
        if existing.id == entry.id and existing.type == entry.type then
            return
        end
    end

    list[#list + 1] = entry
end

function SpellIndex.IndexSpell(self, store, spellID, name, iconID, searchType, unit, source)
    if type(spellID) ~= "number" then
        return
    end
    if type(name) ~= "string" or name == "" then
        return
    end

    local nameWithID = name .. " (" .. spellID .. ")"
    local nameLower = string.lower(nameWithID)

    store[spellID] = store[spellID] or { n = name, nl = nameLower, i = iconID }

    local existingList = self.searchStore[nameLower]
    if type(existingList) ~= "table" then
        existingList = {}
        self.searchStore[nameLower] = existingList
    end

    for _, existing in ipairs(existingList) do
        if existing.id == spellID and existing.type == searchType then
            -- Upgrade source if caller passes a higher-priority one
            -- (priority order: cdm > spellbook > talent)
            if source and existing.source ~= source then
                local priority = { cdm = 1, spellbook = 2, talent = 3, item = 4 }
                local pNew = priority[source] or 99
                local pOld = priority[existing.source] or 99
                if pNew < pOld then
                    existing.source = source
                end
            end
            return
        end
    end

    table.insert(existingList, {
        id = spellID,
        name = name,
        iconID = iconID,
        type = searchType,
        unit = unit or "player",
        source = source,
    })
end

function SpellIndex.RecordSpell(self, spellID, name, iconID)
    if type(spellID) ~= "number" then
        return
    end
    if not Secret.Is(spellID) and spellID <= 0 then
        return
    end
    if type(name) ~= "string" or name == "" then
        return
    end
    local store = self:GetStore()
    if not store then
        return
    end
    self:IndexSpell(store, spellID, name, iconID, "spell")
end

local function getEnumValues()
    local enum = _G.Enum
    if type(enum) ~= "table" then
        return nil, nil
    end
    local banks = enum.SpellBookSpellBank
    local types = enum.SpellBookItemType
    return type(banks) == "table" and banks or nil, type(types) == "table" and types or nil
end

function SpellIndex.ScanSpellbook(self, bank, unit)
    local api = KCDM.ApiService
    if not api then
        return
    end

    local _, types = getEnumValues()
    local spellType = types and types.Spell or nil
    local petActionType = types and types.PetAction or nil

    local store = self:GetStore()
    if not store then
        return
    end

    local C_Spell = _G.C_Spell
    local hasGetBaseSpell = type(C_Spell) == "table" and type(C_Spell.GetBaseSpell) == "function"

    local function indexWithBase(spellID, name, iconID, searchType, spellUnit)
        self:IndexSpell(store, spellID, name, iconID, searchType, spellUnit, "spellbook")
        if hasGetBaseSpell then
            local ok, baseID = pcall(C_Spell.GetBaseSpell, spellID)
            if ok and type(baseID) == "number" and not Secret.Is(baseID)
                and baseID ~= spellID and not store[baseID] then
                local infoOk, baseInfo = pcall(C_Spell.GetSpellInfo, baseID)
                baseInfo = infoOk and baseInfo or nil
                local baseName = type(baseInfo) == "table" and baseInfo.name or name
                local baseIcon = type(baseInfo) == "table" and baseInfo.iconID or iconID
                self:IndexSpell(store, baseID, baseName, baseIcon, searchType, spellUnit, "spellbook")
            end
        end
    end

    if bank == "pet" then
        local numPet = api.HasPetSpells()
        if not numPet or Secret.Is(numPet) or numPet <= 0 then
            return
        end

        for i = 1, numPet do
            local info = api.GetPetSpellBookItemInfo(i)
            if info then
                local isPetAction = info.itemType == petActionType
                local isSpell = spellType == nil or info.itemType == spellType or isPetAction
                local resolvedSpellID = KCDM.Spellbook.ResolveSpellBookSpellID(api, info)
                if isSpell and type(resolvedSpellID) == "number" then
                    local name = info.name
                    if Secret.IsPublicNonEmptyString(name) then
                        indexWithBase(
                            resolvedSpellID,
                            name,
                            info.iconID,
                            "spell",
                            unit
                        )
                    end
                end
            end
        end
    else
        local numLines = api.GetNumSpellBookSkillLines()
        if not numLines then
            return
        end

        for li = 1, numLines do
            local line = api.GetSpellBookSkillLineInfo(li)
            if line and not line.shouldHide then
                local offset = line.itemIndexOffset or 0
                local count = line.numSpellBookItems or 0
                for i = 1, count do
                    local info = api.GetSpellBookItemInfo(offset + i, bank)
                    if info then
                        local isSpell = spellType == nil or info.itemType == spellType
                        local resolvedSpellID = KCDM.Spellbook.ResolveSpellBookSpellID(api, info)
                        if isSpell and type(resolvedSpellID) == "number" then
                            local name = info.name
                            if Secret.IsPublicNonEmptyString(name) then
                                indexWithBase(
                                    resolvedSpellID,
                                    name,
                                    info.iconID,
                                    "spell",
                                    unit
                                )
                            end
                        end
                    end
                end
            end
        end
    end
end

function SpellIndex.ScanPlayerSpellbook(self)
    local banks = getEnumValues()
    local playerBank = banks and banks.Player or nil
    self:ScanSpellbook(playerBank, "player")
end

function SpellIndex.ScanPetSpellbook(self)
    self:ScanSpellbook("pet", "pet")
end

function SpellIndex.ScanTalents(self)
    local traits = _G.C_Traits
    local classTalents = _G.C_ClassTalents
    if type(traits) ~= "table" or type(classTalents) ~= "table" then
        return
    end
    if type(classTalents.GetActiveConfigID) ~= "function" then
        return
    end

    local okCfg, configID = pcall(classTalents.GetActiveConfigID)
    if not okCfg or type(configID) ~= "number" then
        return
    end

    local okInfo, config = pcall(traits.GetConfigInfo, configID)
    if not okInfo or type(config) ~= "table" or type(config.treeIDs) ~= "table" then
        return
    end

    local store = self:GetStore()
    if not store then
        return
    end

    local api = KCDM.ApiService

    for _, treeID in ipairs(config.treeIDs) do
        local okNodes, nodes = pcall(traits.GetTreeNodes, treeID)
        if okNodes and type(nodes) == "table" then
            for _, nodeID in ipairs(nodes) do
                local okNode, node = pcall(traits.GetNodeInfo, configID, nodeID)
                if okNode and type(node) == "table" and type(node.entryIDs) == "table" then
                    for _, entryID in ipairs(node.entryIDs) do
                        local okE, entry = pcall(traits.GetEntryInfo, configID, entryID)
                        if okE and type(entry) == "table" and type(entry.definitionID) == "number" then
                            local okD, def = pcall(traits.GetDefinitionInfo, entry.definitionID)
                            if okD and type(def) == "table" and type(def.spellID) == "number" then
                                local sid = def.spellID
                                if not store[sid] then
                                    local name = nil
                                    local icon = nil
                                    if api then
                                        local spellInfo = api.GetSpellInfo(sid)
                                        if spellInfo then
                                            name = spellInfo.name
                                            icon = spellInfo.iconID
                                        end
                                    end
                                    if Secret.IsPublicNonEmptyString(name) then
                                        self:IndexSpell(store, sid, name, icon, "spell", "player", "talent")
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

function SpellIndex.BuildItemCache(self)
    for nameLower, list in pairs(self.searchStore) do
        local filtered = {}
        for _, entry in ipairs(list) do
            if entry.type ~= "item" then
                filtered[#filtered + 1] = entry
            end
        end
        if #filtered > 0 then
            self.searchStore[nameLower] = filtered
        else
            self.searchStore[nameLower] = nil
        end
    end

    local api = KCDM.ApiService
    if not api then
        return
    end

    local bags = { 0, 1, 2, 3, 4 }
    for _, bagID in ipairs(bags) do
        local numSlots = api.GetContainerNumSlots(bagID)
        if type(numSlots) == "number" then
            for slotIndex = 1, numSlots do
                local info = api.GetContainerItemInfo(bagID, slotIndex)
                if type(info) == "table" then
                    local itemID = info.itemID
                    local itemName = info.itemName
                    if type(itemID) == "number" and type(itemName) == "string" and itemName ~= "" then
                        local spellName = api.GetItemSpell(itemID)
                        if type(spellName) == "string" and spellName ~= "" then
                            self:AddToSearchList(string.lower(itemName), {
                                id = itemID,
                                name = itemName,
                                iconID = info.iconFileID,
                                type = "item",
                            })
                        end
                    end
                end
            end
        end
    end

    for slotID = 1, 19 do
        local itemID = api.GetInventoryItemID("player", slotID)
        if type(itemID) == "number" then
            local spellName = api.GetItemSpell(itemID)
            if type(spellName) == "string" and spellName ~= "" then
                local itemInfo = api.GetItemInfo(itemID)
                local iconID = itemInfo and itemInfo.iconFileID or nil
                local name = itemInfo and itemInfo.itemName or nil

                if type(name) == "string" and Secret.IsPublicNonEmptyString(name) then
                    local loweredName = string.lower(name)
                    self:AddToSearchList(loweredName, {
                        id = itemID,
                        name = name,
                        iconID = iconID,
                        type = "item",
                    })
                end
            end
        end
    end
end

function SpellIndex.OnBagsChanged(self)
    self:BuildItemCache()
end

function SpellIndex.IsSpellCacheBuilt(self)
    return self.cacheBuilt
end

function SpellIndex.ClearSpellSearchEntries(self)
    for nameLower, list in pairs(self.searchStore) do
        local filtered = {}
        for _, entry in ipairs(list) do
            if entry.type == "item" then
                filtered[#filtered + 1] = entry
            end
        end
        if #filtered > 0 then
            self.searchStore[nameLower] = filtered
        else
            self.searchStore[nameLower] = nil
        end
    end
end

function SpellIndex.ClearKnownCache(self)
    if isCombatLockedDown() then
        return false
    end

    self.knownSpells = {}
    for key in pairs(searchCache) do
        searchCache[key] = nil
    end

    return true
end

function SpellIndex.IsKnown(self, entryKey)
    local entryType, id, unit = KCDM.Entry.Parse(entryKey)
    if not entryType or not id then
        return false
    end

    if entryType ~= "spell" then
        return false
    end

    -- CDM-sourced aura entries: known if CDM categorizes the spell and no
    -- unwanted override is active.
    if self.cdmAuraKeys and self.cdmAuraKeys[entryKey] == true then
        local api = KCDM.ApiService
        if api and api.FindSpellOverrideByID then
            local overrideID = api.FindSpellOverrideByID(id)
            if overrideID and overrideID ~= id then
                local MV = KCDM.MagicValues
                if not MV or not MV.ShowOnOverride(id) then
                    return false
                end
            end
        end
        return true
    end

    local cached = self.knownSpells[entryKey]
    if cached ~= nil then
        return cached
    end

    local api = KCDM.ApiService
    if not api or not api.IsSpellKnown then
        return false
    end

    local enumApi = _G.Enum
    local petBank = enumApi and enumApi.SpellBookSpellBank and enumApi.SpellBookSpellBank.Pet
    local playerBank = enumApi and enumApi.SpellBookSpellBank and enumApi.SpellBookSpellBank.Player

    local bank = (unit == "pet" and petBank) or playerBank
    local isKnown = api.IsSpellKnown(id, bank)

    if isKnown and unit ~= "pet" then
        local staticOverride = api.GetOverrideSpell(id)
        if staticOverride and staticOverride ~= id then
            local MV = KCDM.MagicValues
            if not MV or not MV.ShowOnOverride(id) then
                isKnown = false
            end
        end
    elseif not isKnown and unit ~= "pet" then
        local baseID = api.FindBaseSpellByID(id)
        if baseID and baseID ~= id then
            if api.IsSpellKnown(baseID, bank) then
                local activeOverride = api.GetOverrideSpell(baseID)
                if activeOverride == id then
                    isKnown = true
                end
            end
        end
    end

    self.knownSpells[entryKey] = isKnown
    return isKnown
end

function SpellIndex.RemoveFromCache(self, spellID)
    spellID = tonumber(spellID)
    if type(spellID) ~= "number" then
        return false
    end

    local store = self:GetStore()
    if store then
        store[spellID] = nil
    end

    self.searchStore = self.searchStore or {}
    for nameLower, list in pairs(self.searchStore) do
        local filtered = {}
        for _, entry in ipairs(list) do
            if entry.id ~= spellID then
                filtered[#filtered + 1] = entry
            end
        end
        if #filtered > 0 then
            self.searchStore[nameLower] = filtered
        else
            self.searchStore[nameLower] = nil
        end
    end

    return true
end

function SpellIndex.GetKnownCount(self)
    local count = 0
    for _ in pairs(self.knownSpells) do
        count = count + 1
    end
    return count
end

function SpellIndex.HasCharges(_, _) -- luacheck: ignore
    return false
end

function SpellIndex.ScanCDMAuras(self)
    if not C_CooldownViewer or not C_CooldownViewer.GetCooldownViewerCategorySet then
        return
    end

    local store = self:GetStore()
    if not store then
        return
    end

    self.cdmAuraKeys = {}

    local categories = {2, 3}

    for _, category in ipairs(categories) do
        local ok, cooldownIDs = pcall(function()
            return C_CooldownViewer.GetCooldownViewerCategorySet(category, false)
        end)

        if ok and cooldownIDs then
            for _, cooldownID in ipairs(cooldownIDs) do
                local ok2, info = pcall(function()
                    return C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
                end)

                if ok2 and info and info.isKnown then
                    -- Blizzard's CDM Buffs tab tooltip shows the spell using
                    -- overrideTooltipSpellID when set, else overrideSpellID,
                    -- else spellID. That's the user-visible identity and the
                    -- ID we store as the entry key.
                    local displayID = info.overrideTooltipSpellID
                        or info.overrideSpellID
                        or info.spellID
                    if type(displayID) == "number" and displayID > 0 then
                        local unit = "player"
                        if info.selfAura then
                            unit = "player"
                        elseif info.hasAura then
                            unit = "target"
                        end

                        local api = KCDM.ApiService
                        local spellInfo = api and api.GetSpellInfo(displayID)
                        if spellInfo and spellInfo.name then
                            self:IndexSpell(store, displayID, spellInfo.name, spellInfo.iconID, "spell", unit, "cdm")
                            local entryKey = KCDM.Entry.ComposeKey("spell", displayID, unit)
                            self.cdmAuraKeys[entryKey] = true
                        end
                    end
                end
            end
        end
    end
end

-- Collapse entries sharing the same display name by source priority.
-- Priority: cdm > spellbook > talent. Only the highest-priority entry per
-- display name survives. Ties (same source, same name, different IDs)
-- resolved by lowest id for determinism.
local SOURCE_PRIORITY = { cdm = 1, spellbook = 2, talent = 3, item = 4 }

function SpellIndex.DedupeByName(self)
    -- Build map: nameLower → list of { bucket, entry }
    local byName = {}
    for nameLower, list in pairs(self.searchStore) do
        for _, entry in ipairs(list) do
            if entry.type == "spell" and type(entry.name) == "string" then
                local key = string.lower(entry.name)
                byName[key] = byName[key] or {}
                table.insert(byName[key], { bucket = nameLower, entry = entry })
            end
        end
    end

    -- Collect removal targets (don't mutate while iterating)
    local toRemove = {}
    for _, records in pairs(byName) do
        if #records > 1 then
            table.sort(records, function(a, b)
                local pa = SOURCE_PRIORITY[a.entry.source] or 99
                local pb = SOURCE_PRIORITY[b.entry.source] or 99
                if pa ~= pb then return pa < pb end
                return (a.entry.id or 0) < (b.entry.id or 0)
            end)
            for i = 2, #records do
                table.insert(toRemove, records[i])
            end
        end
    end

    -- Remove entries from their buckets
    for _, rec in ipairs(toRemove) do
        local list = self.searchStore[rec.bucket]
        if list then
            for j = #list, 1, -1 do
                if list[j] == rec.entry then
                    table.remove(list, j)
                    break
                end
            end
            if #list == 0 then
                self.searchStore[rec.bucket] = nil
            end
        end
    end
end

function SpellIndex.ScanAll(self)
    if isCombatLockedDown() then
        return false
    end

    self.searchStore = {}
    self:ScanCDMAuras()
    self:ScanPlayerSpellbook()
    self:ScanPetSpellbook()
    self:ScanTalents()
    self:BuildItemCache()
    self:DedupeByName()
    self:ClearKnownCache()
    self.cacheBuilt = true

    return true
end

function SpellIndex.OnSpellbookChanged(self)
    if isCombatLockedDown() then
        return
    end

    self:ClearSpellSearchEntries()
    self:ScanCDMAuras()
    self:ScanPlayerSpellbook()
    self:ScanPetSpellbook()
    self:ScanTalents()
    self:DedupeByName()
    self:ClearKnownCache()
end

function SpellIndex.OnPetChanged(self)
    if isCombatLockedDown() then
        return
    end

    self:ClearSpellSearchEntries()
    self:ScanPetSpellbook()
    self:ClearKnownCache()
end

function SpellIndex.GetCount(self)
    local store = self:GetStore()
    if not store then
        return 0
    end
    local count = 0
    for _ in pairs(store) do
        count = count + 1
    end
    return count
end

function SpellIndex.GetSpellCount(self)
    local store = self:GetStore()
    if not store then
        return 0
    end
    local count = 0
    for _ in pairs(store) do
        count = count + 1
    end
    return count
end

function SpellIndex.GetItemCount(self)
    local count = 0
    for _, list in pairs(self.searchStore) do
        for _, entry in ipairs(list) do
            if entry.type == "item" then
                count = count + 1
            end
        end
    end
    return count
end

function SpellIndex.GetSpellInfo(self, spellID)
    if type(spellID) ~= "number" then
        return
    end

    local store = self:GetStore()
    if store and store[spellID] then
        local data = store[spellID]
        local result = { id = spellID, name = data.n, icon = data.i }
        if data.nl then
            local searchList = self.searchStore[data.nl]
            if searchList then
                for _, entry in ipairs(searchList) do
                    if entry.id == spellID then
                        result.type = entry.type
                        result.unit = entry.unit
                        break
                    end
                end
            end
        end
        return result
    end

    local api = KCDM.ApiService
    if api then
        local spellInfo = api.GetSpellInfo(spellID)
        if spellInfo and Secret.IsPublicNonEmptyString(spellInfo.name) then
            return { id = spellID, name = spellInfo.name, icon = spellInfo.iconID }
        end
    end

    return
end

local function scoreMatch(nameLower, queryLower, queryLen)
    if nameLower == queryLower then
        return 100
    elseif string.sub(nameLower, 1, queryLen) == queryLower then
        return 80
    elseif string.find(nameLower, queryLower, 1, true) then
        return 60
    end

    local words = {}
    for w in queryLower:gmatch("%S+") do
        words[#words + 1] = w
    end
    if #words > 1 then
        local allMatch = true
        for _, w in ipairs(words) do
            if not string.find(nameLower, w, 1, true) then
                allMatch = false
                break
            end
        end
        if allMatch then
            return 65
        end
    end

    return 0
end

function SpellIndex.SearchAll(self, searchText, limit, filterType)
    limit = limit or 20

    if type(searchText) ~= "string" or searchText == "" then
        return {}
    end

    local queryLower = string.lower(searchText)
    local queryLen = #queryLower
    if queryLen < 2 then
        return {}
    end

    local cacheKey = queryLower .. ":" .. tostring(limit) .. ":" .. tostring(filterType)
    local cached = searchCache[cacheKey]
    local now = _G.GetTime and _G.GetTime() or 0
    if cached and (now - cached.time) < SEARCH_CACHE_TTL then
        return cached.results
    end

    local results = {}

    for nameLower, list in pairs(self.searchStore) do
        local score = scoreMatch(nameLower, queryLower, queryLen)
        if score > 0 then
            for _, data in ipairs(list) do
                if not filterType or data.type == filterType then
                    results[#results + 1] = {
                        type = data.type,
                        id = data.id,
                        name = data.name,
                        iconID = data.iconID,
                        score = score,
                        unit = data.unit or "player",
                    }
                end
            end
        end
    end

    table.sort(results, function(a, b)
        return a.score > b.score
    end)
    for i = limit + 1, #results do
        results[i] = nil
    end

    searchCache[cacheKey] = { results = results, time = now }
    return results
end

function SpellIndex.SearchSpells(self, searchText, limit)
    return self:SearchAll(searchText, limit, "spell")
end

function SpellIndex.SearchItems(self, searchText, limit)
    return self:SearchAll(searchText, limit, "item")
end

function SpellIndex.Search(self, query, limit)
    limit = limit or 20
    local results = {}
    local store = self:GetStore()
    if not store then
        return results
    end

    local lowerQuery = query:lower()

    for id, data in pairs(store) do
        if type(id) == "number" and type(data) == "table" and type(data.n) == "string" then
            local nl = data.nl or (type(data.n) == "string" and data.n:lower() or nil)
            if nl and nl:find(lowerQuery, 1, true) then
                results[#results + 1] = { id = id, name = data.n, icon = data.i }
                if #results >= limit then
                    break
                end
            end
        end
    end

    table.sort(results, function(a, b)
        return a.name < b.name
    end)
    return results
end

function SpellIndex.GetSpellsByType(self, searchType, unit)
    local results = {}
    if type(searchType) ~= "string" then
        return results
    end

    local seen = {}
    for _, list in pairs(self.searchStore) do
        for _, entry in ipairs(list) do
            if entry.type == searchType then
                local entryUnit = entry.unit or "player"
                if unit == nil or entryUnit == unit then
                    local spellID = entry.id
                    if type(spellID) == "number" and not seen[spellID] then
                        seen[spellID] = true
                        results[#results + 1] = {
                            type = "spell",
                            id = spellID,
                            unit = entryUnit,
                        }
                    end
                end
            end
        end
    end

    return results
end

function SpellIndex.OnSpellLearned(self, spellID)
    if isCombatLockedDown() then
        return
    end

    if type(spellID) ~= "number" then
        return
    end

    local api = KCDM.ApiService
    if not api then
        return
    end

    local spellInfo = api.GetSpellInfo(spellID)
    if not spellInfo or not Secret.IsPublicNonEmptyString(spellInfo.name) then
        return
    end

    local store = self:GetStore()
    if not store then
        return
    end

    if not store[spellID] then
        self:IndexSpell(store, spellID, spellInfo.name, spellInfo.iconID, "spell", "player")
    end

    local playerKey = KCDM.Entry.ComposeKey("spell", spellID, "player")
    self.knownSpells[playerKey] = nil

    local baseID = api.FindBaseSpellByID(spellID)
    if baseID and baseID ~= spellID then
        local baseKey = KCDM.Entry.ComposeKey("spell", baseID, "player")
        self.knownSpells[baseKey] = nil
    end

    local overrideID = api.FindSpellOverrideByID(spellID)
    if overrideID and overrideID ~= spellID then
        local overrideKey = KCDM.Entry.ComposeKey("spell", overrideID, "player")
        self.knownSpells[overrideKey] = nil
    end
end

KCDM.SpellIndex = SpellIndex
