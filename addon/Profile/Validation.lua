local internal = KCDM.Module("ProfileInternal")

local Shared = internal.Shared or {}
local Validation = internal.Validation or {}

local CURRENT_PROFILE_VERSION = 23
local LEGACY_RESOURCE_BAR_COLOR = { 0.6, 0.2, 0.9, 1.0 }




local function applyTableDefaults(target, defaults, path, fixes)
    for key, value in pairs(defaults) do
        local fieldPath = path .. "." .. tostring(key)
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = Shared.DeepCopy(value)
                table.insert(fixes, fieldPath)
            else
                applyTableDefaults(target[key], value, fieldPath, fixes)
            end
        elseif target[key] == nil or type(target[key]) ~= type(value) then
            target[key] = value
            table.insert(fixes, fieldPath)
        end
    end
end

local function migrateBarLabelFormat(barConfig)
    if type(barConfig) ~= "table" then
        return false
    end

    local changed = false

    if type(barConfig.text) ~= "table" then
        barConfig.text = {}
        changed = true
    end
    if type(barConfig.text.main) ~= "table" then
        barConfig.text.main = {}
        changed = true
    end
    if type(barConfig.text.additional) ~= "table" then
        barConfig.text.additional = {}
        changed = true
    end

    if type(barConfig.mainText) == "table" then
        for key, value in pairs(barConfig.mainText) do
            if barConfig.text.main[key] == nil then
                barConfig.text.main[key] = Shared.DeepCopy(value)
            end
        end
        barConfig.mainText = nil
        changed = true
    end

    if type(barConfig.additionalText) == "table" then
        for key, value in pairs(barConfig.additionalText) do
            if barConfig.text.additional[key] == nil then
                barConfig.text.additional[key] = Shared.DeepCopy(value)
            end
        end
        barConfig.additionalText = nil
        changed = true
    end

    if barConfig.text.main.labelFormat == nil then
        barConfig.text.main.labelFormat = barConfig.labelFormat
        changed = barConfig.labelFormat ~= nil or changed
    end
    if barConfig.text.additional.labelFormat == nil and barConfig.additionalLabelFormat ~= nil then
        barConfig.text.additional.labelFormat = barConfig.additionalLabelFormat
        changed = true
    end

    barConfig.labelFormat = nil
    barConfig.additionalLabelFormat = nil
    return changed
end

local function migrateLegacyResourceBar(profile)
    if type(profile) ~= "table" or profile.resourceBar == nil then
        return false
    end

    if type(profile.resourceBar) ~= "table" then
        profile.resourceBar = nil
        return true
    end

    if type(profile.secondaryResourceBar) ~= "table" then
        profile.secondaryResourceBar = {}
    end

    local secondary = profile.secondaryResourceBar
    for key, value in pairs(profile.resourceBar) do
        if key ~= "labelFormat" and secondary[key] == nil then
            secondary[key] = Shared.DeepCopy(value)
        end
    end

    if type(secondary.text) ~= "table" then
        secondary.text = {}
    end
    if type(secondary.text.main) ~= "table" then
        secondary.text.main = {}
    end
    if secondary.text.main.labelFormat == nil and profile.resourceBar.labelFormat ~= nil then
        secondary.text.main.labelFormat = profile.resourceBar.labelFormat
    end

    profile.resourceBar = nil
    return true
end

local LABEL_FORMAT_TO_TEMPLATE = {
    none = "",
    current = "{cur}",
    currentMax = "{cur} / {max}",
    missing = "-{deficit}",
    percentage = "{pct}%",
}

local function migrateBarTrackerFields(barConfig, barKey)
    if type(barConfig) ~= "table" then
        return false
    end

    local changed = false

    if barConfig.reverseFill == nil then
        -- Default all bars to normal fill direction (anchored left, retreats
        -- from right as value drops) — matches Blizzard mana/HP convention.
        -- Users opt into reverse fill per bar via config.
        barConfig.reverseFill = false
        changed = true
    end

    -- Drop any legacy `drains` key from earlier dev iterations.
    if barConfig.drains ~= nil then
        barConfig.drains = nil
        changed = true
    end

    if type(barConfig.separators) ~= "table" then
        -- Secondary retained hardcoded 20%-step separators pre-v22.
        if barKey == "secondaryResourceBar" then
            barConfig.separators = { mode = "percent", step = 20, values = {} }
        else
            barConfig.separators = { mode = "none", step = 20, values = {} }
        end
        changed = true
    else
        local sep = barConfig.separators
        if type(sep.mode) ~= "string" then
            sep.mode = "none"
            changed = true
        end
        if type(sep.step) ~= "number" or sep.step <= 0 then
            sep.step = 20
            changed = true
        end
        if type(sep.values) ~= "table" then
            sep.values = {}
            changed = true
        end
    end

    if type(barConfig.text) == "table" then
        for _, textKey in ipairs({ "main", "additional" }) do
            local tc = barConfig.text[textKey]
            if type(tc) == "table" and tc.template == nil and tc.labelFormat ~= nil then
                local tpl = LABEL_FORMAT_TO_TEMPLATE[tc.labelFormat]
                if tpl ~= nil then
                    tc.template = tpl
                    changed = true
                end
            end
        end
    end

    return changed
end

local function ensureResourceBarConfig(profile, key, defaults, fixes)
    if type(profile[key]) ~= "table" then
        profile[key] = Shared.DeepCopy(defaults)
        table.insert(fixes, key)
        return
    end

    if migrateBarLabelFormat(profile[key]) then
        table.insert(fixes, key .. ".text.main.labelFormat (migrated from labelFormat)")
    end

    applyTableDefaults(profile[key], defaults, key, fixes)
end

local function canonicalizeCastBarConfig(profile, defaults, fixes)
    if type(profile.castBar) ~= "table" then
        profile.castBar = Shared.DeepCopy(defaults)
        table.insert(fixes, "castBar")
        return
    end

    applyTableDefaults(profile.castBar, defaults, "castBar", fixes)

    profile.castBar.text = type(profile.castBar.text) == "table" and profile.castBar.text or {}
    local textCfg = profile.castBar.text
    textCfg.spellName = type(textCfg.spellName) == "table" and textCfg.spellName or {}
    textCfg.castTime = type(textCfg.castTime) == "table" and textCfg.castTime or {}

    if profile.castBar.text.point ~= nil then
        profile.castBar.text.point = nil
        table.insert(fixes, "castBar.text.point (removed)")
    end
    if profile.castBar.text.relativePoint ~= nil then
        profile.castBar.text.relativePoint = nil
        table.insert(fixes, "castBar.text.relativePoint (removed)")
    end
    if profile.castBar.text.offsetX ~= nil then
        profile.castBar.text.offsetX = nil
        table.insert(fixes, "castBar.text.offsetX (removed)")
    end
    if profile.castBar.text.offsetY ~= nil then
        profile.castBar.text.offsetY = nil
        table.insert(fixes, "castBar.text.offsetY (removed)")
    end
end

local function colorsMatch(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then
        return false
    end
    return left[1] == right[1] and left[2] == right[2] and left[3] == right[3] and (left[4] or 1) == (right[4] or 1)
end

local function migrateResourceBarColorDefaults(profile)
    local changed = false

    if type(profile.primaryResourceBar) == "table" then
        if profile.primaryResourceBar.useClassColor == true then
            profile.primaryResourceBar.useClassColor = false
            changed = true
        end
        if colorsMatch(profile.primaryResourceBar.foregroundColor, LEGACY_RESOURCE_BAR_COLOR) then
            profile.primaryResourceBar.foregroundColor = nil
            changed = true
        end
    end

    if type(profile.secondaryResourceBar) == "table" and profile.secondaryResourceBar.useClassColor == nil then
        profile.secondaryResourceBar.useClassColor = true
        changed = true
    end

    return changed
end

local function getCurrentClassFile()
    local classFile
    local _
    if type(UnitClass) == "function" then
        _, classFile = UnitClass("player")
    end
    return type(classFile) == "string" and classFile or "UNKNOWN"
end

local function createEntryKey(entryType, id, unit)
    return KCDM.Entry.ComposeKey(entryType, id, unit)
end

local function migrateLegacyEntriesToKeys(group)
    if type(group) ~= "table" then
        return false
    end

    local changed = false
    if type(group.entries) ~= "table" or #group.entries == 0 then
        return false
    end

    local classFile = getCurrentClassFile()
    group.classEntries = group.classEntries or {}
    group.classEntries[classFile] = group.classEntries[classFile] or {}

    for _, entry in ipairs(group.entries) do
        if type(entry) == "table" and entry.type ~= nil and entry.id ~= nil then
            group.classEntries[classFile][#group.classEntries[classFile] + 1] =
                createEntryKey(entry.type, entry.id, entry.unit)
            changed = true
        end
    end

    group.entries = nil
    return changed
end

local function removeDeadAuraData(profile)
    -- v21 rewrite handles classEntries / chargeTracking / periodicTracking.
    -- This narrow cleanup only strips fields that have no spell equivalent.
    local changed = false

    if profile.config and profile.config.auraMappings ~= nil then
        profile.config.auraMappings = nil
        changed = true
    end

    if profile.seenAuras ~= nil then
        profile.seenAuras = nil
        changed = true
    end

    return changed
end

local function migrateBuffTextConfig(profile)
    local changed = false

    if type(profile.config) == "table" then
        profile.config.text = type(profile.config.text) == "table" and profile.config.text or {}
        if type(profile.config.text.buff) ~= "table" then
            profile.config.text.buff = {
                fontFace = "Fonts\\FRIZQT__.TTF",
                fontSize = 14,
                fontFlags = "OUTLINE",
                scaleWithIcon = false,
                color = { r = 1.0, g = 0.72, b = 0.22, a = 1.0 },
                point = "CENTER",
                relativePoint = "CENTER",
                offsetX = 0,
                offsetY = 0,
            }
            changed = true
        end
    end

    if type(profile.groups) == "table" then
        for _, group in ipairs(profile.groups) do
            if type(group) == "table" then
                group.text = type(group.text) == "table" and group.text or {}
                if type(group.text.buff) ~= "table" then
                    group.text.buff = {}
                    changed = true
                end
            end
        end
    end

    return changed
end

local function migrateTextConfigKeys(profile)
    local changed = false
    local function renameKeys(textTable)
        if type(textTable) ~= "table" then return end
        if textTable.cooldown ~= nil and textTable.primaryText == nil then
            textTable.primaryText = textTable.cooldown
            textTable.cooldown = nil
            changed = true
        end
        if textTable.charges ~= nil and textTable.altText == nil then
            textTable.altText = textTable.charges
            textTable.charges = nil
            changed = true
        end
    end
    if type(profile.config) == "table" then
        renameKeys(type(profile.config.text) == "table" and profile.config.text or nil)
    end
    if type(profile.groups) == "table" then
        for _, group in ipairs(profile.groups) do
            if type(group) == "table" then
                renameKeys(type(group.text) == "table" and group.text or nil)
            end
        end
    end
    return changed
end

function Validation.Bind()
    local Profile = internal.Facade
    if type(Profile) ~= "table" then return end
    function Profile.GetDefaultProfile()
        return {
            version = CURRENT_PROFILE_VERSION,
            locked = true,
            config = {
                iconSize = 35,
                padding = 0,
                zoomedIcons = true,
                outOfRangeAlpha = 0.5,
                fontFace = "Fonts\\FRIZQT__.TTF",
                fontSize = 14,
                fontOutline = "OUTLINE",
                periodicTracking = {},
                chargeTracking = {},
                misc = {
                    procEffect = "pixel_default",
                    autocastEffect = "autocast_default",
                },
                hideOnMount = true,
                hideInVehicle = true,
                text = {
                    primaryText = {
                        scaleWithIcon = true,
                    },
                    altText = {
                        scaleWithIcon = true,
                    },
                    buff = {
                        fontFace = "Fonts\\FRIZQT__.TTF",
                        fontSize = 14,
                        fontFlags = "OUTLINE",
                scaleWithIcon = true,
                color = { r = 1.0, g = 0.72, b = 0.22, a = 1.0 },
                        point = "CENTER",
                        relativePoint = "CENTER",
                        offsetX = 0,
                        offsetY = 0,
                    },
                },
            },
            primaryResourceBar = internal.Defaults.ResourceBar(
                false, "currentMax", false, nil, nil,
                { reverseFill = false }
            ),
            secondaryResourceBar = internal.Defaults.ResourceBar(
                false, nil, true, nil, nil,
                { reverseFill = false, separatorMode = "percent", separatorStep = 20 }
            ),
            healthBar = internal.Defaults.ResourceBar(
                false,
                "currentMax",
                false,
                { 0.85, 0.2, 0.2, 1.0 },
                { mode = "disabled", texture = "Solid", color = { r = 0.75, g = 0.9, b = 1.0, a = 0.8 } },
                { reverseFill = false }
            ),
            castBar = internal.Defaults.CastBar(),
            groups = {
                {
                    name = "Main",
                    visibilityMode = "always",
                    anchor = {
                        point = "CENTER",
                        relativeTo = "UIParent",
                        relativePoint = "CENTER",
                        offsetX = 0,
                        offsetY = 0,
                    },
                    layout = {
                        growthDirection = "RIGHT",
                    },
                    classEntries = {},
                },
            },
            activeGroupIndex = 1,
        }
    end

    function Profile.ValidateProfile(profile)
        if type(profile) ~= "table" then
            return Profile.GetDefaultProfile(), { "root" }
        end

        local default = Profile.GetDefaultProfile()
        local fixes = {}
        local originalVersion = type(profile.version) == "number" and profile.version or 0
        local needsMigration = originalVersion < CURRENT_PROFILE_VERSION

        if type(profile.version) ~= "number" then
            profile.version = default.version
            table.insert(fixes, "version")
        elseif needsMigration then
            profile.version = default.version
            table.insert(fixes, "version")

            if originalVersion < 9 then
                local classFile = getCurrentClassFile()
                for i, group in ipairs(profile.groups or {}) do
                    if type(group) == "table" and type(group.entryKeys) == "table" then
                        group.classEntries = group.classEntries or {}
                        group.classEntries[classFile] = group.entryKeys
                        group.entryKeys = nil
                        table.insert(fixes, "groups[" .. i .. "].classEntries (migrated from entryKeys)")
                    end
                end
            end

            if removeDeadAuraData(profile) then
                table.insert(fixes, "removed aura data (migrated to v10)")
            end

            if originalVersion < 11 and migrateBuffTextConfig(profile) then
                table.insert(fixes, "buff text config (migrated to v11)")
            end

            if originalVersion < 13 and migrateResourceBarColorDefaults(profile) then
                table.insert(fixes, "resource bar color defaults (migrated to v13)")
            end

            if originalVersion < 14 then
                table.insert(fixes, "resource/cast bar config canonicalization (migrated to v14)")
            end

            if originalVersion < 15 then
                table.insert(fixes, "health bar defaults (migrated to v15)")
            end

            if originalVersion < 16 then
                table.insert(fixes, "health absorb settings (migrated to v16)")
            end

            if originalVersion < 17 and migrateTextConfigKeys(profile) then
                table.insert(fixes, "text config keys renamed to primaryText/altText (migrated to v17)")
            end

            if originalVersion < 21 then
                -- isMaintenance is now runtime-only (auto-classified). Strip
                -- any persisted overrides plus the dead displayMode field.
                profile._needsMaintenanceMigration = nil
                if type(profile.entryOptions) == "table" then
                    for key, opts in pairs(profile.entryOptions) do
                        if type(opts) == "table" then
                            opts.isMaintenance = nil
                            opts.displayMode = nil
                            if next(opts) == nil then
                                profile.entryOptions[key] = nil
                            end
                        end
                    end
                end
                table.insert(fixes, "entryOptions isMaintenance/displayMode dropped (v21)")

                -- Aura entry type dropped. CDM-sourced aura entries already
                -- use the cast spell ID (via ScanCDMAuras), so a straight
                -- prefix rewrite is safe. Dedup against existing spell: keys.
                local auraRewrites = 0
                local function rewriteKey(k)
                    if type(k) == "string" and k:sub(1, 5) == "aura:" then
                        auraRewrites = auraRewrites + 1
                        return "spell:" .. k:sub(6)
                    end
                    return k
                end

                if type(profile.groups) == "table" then
                    for _, group in ipairs(profile.groups) do
                        if type(group) == "table" and type(group.classEntries) == "table" then
                            for classKey, entryKeys in pairs(group.classEntries) do
                                if type(entryKeys) == "table" then
                                    local seen = {}
                                    local filtered = {}
                                    for _, key in ipairs(entryKeys) do
                                        local newKey = rewriteKey(key)
                                        if not seen[newKey] then
                                            seen[newKey] = true
                                            table.insert(filtered, newKey)
                                        else
                                            auraRewrites = auraRewrites + 1
                                        end
                                    end
                                    group.classEntries[classKey] = filtered
                                end
                            end
                        end
                    end
                end

                if type(profile.entryOptions) == "table" then
                    local renamed = {}
                    for key, opts in pairs(profile.entryOptions) do
                        if type(key) == "string" and key:sub(1, 5) == "aura:" then
                            renamed[key] = opts
                        end
                    end
                    for oldKey, opts in pairs(renamed) do
                        profile.entryOptions[oldKey] = nil
                        local newKey = rewriteKey(oldKey)
                        -- Keep first wins on collision
                        if profile.entryOptions[newKey] == nil then
                            profile.entryOptions[newKey] = opts
                        end
                        auraRewrites = auraRewrites + 1
                    end
                end

                if type(profile.config) == "table" and type(profile.config.chargeTracking) == "table" then
                    local renamed = {}
                    for sourceKey, targetKey in pairs(profile.config.chargeTracking) do
                        local newSource = rewriteKey(sourceKey)
                        local newTarget = rewriteKey(targetKey)
                        if newSource ~= sourceKey or newTarget ~= targetKey then
                            renamed[sourceKey] = { newSource, newTarget }
                        end
                    end
                    for oldKey, pair in pairs(renamed) do
                        profile.config.chargeTracking[oldKey] = nil
                        profile.config.chargeTracking[pair[1]] = pair[2]
                    end
                end

                if type(profile.config) == "table" and type(profile.config.periodicTracking) == "table" then
                    for _, item in ipairs(profile.config.periodicTracking) do
                        if type(item) == "table" and item.type == "aura" then
                            item.type = "spell"
                            auraRewrites = auraRewrites + 1
                        end
                    end
                end

                if auraRewrites > 0 then
                    table.insert(fixes, "aura entry type rewritten to spell (v21)")
                end
            end

            if originalVersion < 22 then
                local trackerChanged = false
                for _, barKey in ipairs({ "primaryResourceBar", "secondaryResourceBar", "healthBar" }) do
                    if migrateBarTrackerFields(profile[barKey], barKey) then
                        trackerChanged = true
                    end
                end
                if trackerChanged then
                    table.insert(fixes, "resource bars reverseFill/separators/text.template seeded (v22)")
                end
            end

            if originalVersion < 23 then
                local rewrote = false
                if type(profile.groups) == "table" then
                    for _, group in ipairs(profile.groups) do
                        if type(group) == "table" and group.visibilityMode == "onCooldown" then
                            group.visibilityMode = "active"
                            rewrote = true
                        end
                    end
                end
                for _, barKey in ipairs({ "primaryResourceBar", "secondaryResourceBar", "healthBar" }) do
                    if type(profile[barKey]) == "table" and profile[barKey].visibilityMode == "onCooldown" then
                        profile[barKey].visibilityMode = "active"
                        rewrote = true
                    end
                end
                if type(profile.castBar) == "table" and profile.castBar.visibilityMode == "onCooldown" then
                    profile.castBar.visibilityMode = "active"
                    rewrote = true
                end
                if rewrote then
                    table.insert(fixes, "visibilityMode onCooldown renamed to active (v23)")
                end
            end
        end

        if type(profile.locked) ~= "boolean" then
            profile.locked = default.locked
            table.insert(fixes, "locked")
        end

        if type(profile.activeGroupIndex) ~= "number" or profile.activeGroupIndex < 1 then
            profile.activeGroupIndex = default.activeGroupIndex
            table.insert(fixes, "activeGroupIndex")
        end

        if profile.sources ~= nil then
            profile.sources = nil
            table.insert(fixes, "sources (removed)")
        end

        if type(profile.config) ~= "table" then
            profile.config = Shared.DeepCopy(default.config)
            table.insert(fixes, "config")
        else
            if profile.config.procEffect ~= nil or profile.config.autocastEffect ~= nil then
                profile.config.misc = profile.config.misc or {}
                if profile.config.procEffect ~= nil then
                    profile.config.misc.procEffect = profile.config.procEffect
                    profile.config.procEffect = nil
                    table.insert(fixes, "config.procEffect (migrated to misc)")
                end
                if profile.config.autocastEffect ~= nil then
                    profile.config.misc.autocastEffect = profile.config.autocastEffect
                    profile.config.autocastEffect = nil
                    table.insert(fixes, "config.autocastEffect (migrated to misc)")
                end
            end

            if type(profile.config.misc) ~= "table" then
                profile.config.misc = Shared.DeepCopy(default.config.misc)
                table.insert(fixes, "config.misc")
            else
                for key, val in pairs(default.config.misc) do
                    if profile.config.misc[key] == nil then
                        profile.config.misc[key] = val
                        table.insert(fixes, "config.misc." .. key)
                    end
                end
            end

            for key, val in pairs(default.config) do
                if key ~= "misc" and (profile.config[key] == nil or type(profile.config[key]) ~= type(val)) then
                    profile.config[key] = val
                    table.insert(fixes, "config." .. key)
                end
            end

            if type(profile.config.periodicTracking) == "table" then
                for idx, item in ipairs(profile.config.periodicTracking) do
                    if type(item) == "table" and item.type ~= nil and item.id ~= nil and item.unit == nil then
                        item.unit = "player"
                        table.insert(fixes, "config.periodicTracking[" .. idx .. "].unit (migrated)")
                    end
                end
            end

            if type(profile.config.procTracking) == "table" then
                profile.config.chargeTracking = type(profile.config.chargeTracking) == "table"
                    and profile.config.chargeTracking
                    or {}
                for sourceID, targetID in pairs(profile.config.procTracking) do
                    if type(sourceID) == "number" and type(targetID) == "number" then
                        profile.config.chargeTracking["spell:" .. sourceID .. ":player"] =
                            "spell:" .. targetID .. ":player"
                    end
                end
                profile.config.procTracking = nil
                table.insert(fixes, "config.procTracking (migrated to chargeTracking)")
            end
        end

        if migrateLegacyResourceBar(profile) then
            table.insert(fixes, "secondaryResourceBar (migrated from resourceBar)")
        end

        ensureResourceBarConfig(profile, "primaryResourceBar", default.primaryResourceBar, fixes)
        ensureResourceBarConfig(profile, "secondaryResourceBar", default.secondaryResourceBar, fixes)
        ensureResourceBarConfig(profile, "healthBar", default.healthBar, fixes)
        canonicalizeCastBarConfig(profile, default.castBar, fixes)

        if type(profile.groups) ~= "table" then
            profile.groups = Shared.DeepCopy(default.groups)
            table.insert(fixes, "groups")
        elseif #profile.groups == 0 then
            profile.groups = Shared.DeepCopy(default.groups)
            table.insert(fixes, "groups")
        else
            for i, group in ipairs(profile.groups) do
                if type(group) ~= "table" then
                    profile.groups[i] = Shared.DeepCopy(default.groups[1])
                    table.insert(fixes, "groups[" .. i .. "]")
                else
                    if type(group.name) ~= "string" or group.name == "" then
                        group.name = "Group " .. i
                        table.insert(fixes, "groups[" .. i .. "].name")
                    end
                    if migrateLegacyEntriesToKeys(group) then
                        table.insert(fixes, "groups[" .. i .. "].classEntries")
                    end

                    local classFile = getCurrentClassFile()
                    local keysToValidate = group.classEntries and group.classEntries[classFile]
                    if type(keysToValidate) == "table" then
                        for keyIdx, key in ipairs(keysToValidate) do
                            if type(key) == "string" then
                                local entryType, entryId, _ = key:match("^([^:]+):([^:]+):([^:]+)$")
                                if entryType then
                                    -- Migrate old "pet:id:player" format to "spell:id:pet" format
                                    if entryType == "pet" then
                                        keysToValidate[keyIdx] = "spell:" .. entryId .. ":pet"
                                        table.insert(
                                            fixes,
                                            "groups[" .. i .. "].classEntries[" .. classFile .. "][" .. keyIdx
                                                .. "] (migrated pet type)"
                                        )
                                    end
                                else
                                    local shortType, shortId = key:match("^([^:]+):([^:]+)$")
                                    if shortType and shortId and tonumber(shortId) then
                                        if shortType == "pet" then
                                            keysToValidate[keyIdx] = "spell:" .. shortId .. ":pet"
                                        else
                                            keysToValidate[keyIdx] = shortType .. ":" .. shortId .. ":player"
                                        end
                                        table.insert(
                                            fixes,
                                            "groups[" .. i .. "].classEntries[" .. classFile .. "][" .. keyIdx
                                                .. "] (migrated)"
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        if profile.activeGroupIndex > #profile.groups then
            profile.activeGroupIndex = #profile.groups
            table.insert(fixes, "activeGroupIndex")
        end

        return profile, #fixes > 0 and fixes or nil
    end

    function Profile.OnProfileDeleted(_)
    end
end

internal.Validation = Validation
