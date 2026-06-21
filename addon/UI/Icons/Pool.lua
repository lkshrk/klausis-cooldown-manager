local UI = KCDM.Module("UI")
UI.Containers = UI.Containers or {}
UI.IconPool = UI.IconPool or {}
UI.PrimaryText = UI.PrimaryText or {}
local internal = UI._internal or {}
local pooledEntriesArray = {}

local iconStateCache = {}

local ICON_STYLES = {
    default = { texCoords = { 0, 1, 0, 1 } },
    zoomed = { texCoords = { 0.08, 0.92, 0.08, 0.92 } },
}

local issecretvalue = _G.issecretvalue

-- Normalize value for comparison: secrets collapse to sentinel, nil to false.
local SECRET = {}
local function n(v)
    if issecretvalue and issecretvalue(v) then return SECRET end
    if v == nil then return false end
    return v
end

-- Field count per cache entry (must match populate order below)
local FIELD_COUNT = 12

local function populateFields(buf, entry, cooldownResult)
    local entryKey = entry.key or entry.id or ""
    local isOnFallbackUnit = false
    local isStale = false
    if type(cooldownResult) == "table" then
        isOnFallbackUnit = cooldownResult.isOnFallbackUnit == true
        isStale = cooldownResult.isStale == true
    end
    local icon = type(entry.GetIcon) == "function" and entry:GetIcon() or nil
    local chargesText = type(entry.GetAltValue) == "function" and entry:GetAltValue() or nil
    local activeRecord, activeKind = nil, nil
    if type(entry.GetActiveAura) == "function" then
        activeRecord, activeKind = entry:GetActiveAura()
    end
    local activeID = activeRecord and activeRecord.auraInstanceID or false
    buf[1]  = n(entryKey)
    buf[2]  = n(entry.isGlowing)
    buf[3]  = n(entry.isVisible)
    buf[4]  = n(entry:IsUsable())
    buf[5]  = n(entry:IsInRange())
    buf[6]  = n(entry:IsOnCooldown())
    buf[7]  = activeKind or false
    buf[8]  = activeID
    buf[9]  = isOnFallbackUnit
    buf[10] = isStale
    buf[11] = n(icon)
    buf[12] = n(chargesText)
end

-- Scratch buffer reused every call (no alloc)
local scratchBuf = {}

local function hasIconStateChanged(groupIndex, iconIndex, entry, cooldownResult)
    if type(entry) ~= "table" then return false end

    local groupCache = iconStateCache[groupIndex]
    if not groupCache then
        groupCache = {}
        iconStateCache[groupIndex] = groupCache
    end

    populateFields(scratchBuf, entry, cooldownResult)

    local cached = groupCache[iconIndex]
    if cached then
        local changed = false
        for i = 1, FIELD_COUNT do
            if scratchBuf[i] ~= cached[i] then
                changed = true
                break
            end
        end
        if not changed then return false end
        for i = 1, FIELD_COUNT do
            cached[i] = scratchBuf[i]
        end
        return true
    end

    local new = {}
    for i = 1, FIELD_COUNT do
        new[i] = scratchBuf[i]
    end
    groupCache[iconIndex] = new
    return true
end

local function clearIconStateCache(groupIndex)
    iconStateCache[groupIndex] = nil
end

local function applyIconStyle(icon, style)
    if type(icon) ~= "table" or type(icon.SetTexCoord) ~= "function" then
        return
    end
    local coords = (ICON_STYLES[style] or ICON_STYLES.default).texCoords
    icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
end

local function applyRangeAlpha(iconData, entry)
    local db = KCDM.DB.Get()
    local config = db and db.config or {}
    local outOfRangeAlpha = config.outOfRangeAlpha
    if type(outOfRangeAlpha) ~= "number" or outOfRangeAlpha < 0 or outOfRangeAlpha > 1 then
        outOfRangeAlpha = 0.5
    end

    local alpha = entry:IsInRange() and 1.0 or outOfRangeAlpha
    if iconData.icon and type(iconData.icon.SetAlpha) == "function" then
        iconData.icon:SetAlpha(alpha)
    end
end

local function applyTargetBorder(iconData, _, _) -- luacheck: ignore
    local border = iconData.borderOverlay
    if not border then return end
    border:Hide()
end

local function applyIcon(iconData, entry, zoomedIcons, isUsableState, cooldownResult)
    local icon = entry:GetIcon()

    if iconData.icon and type(iconData.icon.SetTexture) == "function" then
        iconData.icon:SetTexture(icon)
    end
    applyIconStyle(iconData.icon, zoomedIcons and "zoomed" or "default")

    if iconData.icon then
        local isGreyedOut = isUsableState == false

        if entry.type == "spell" and cooldownResult then
            isGreyedOut = isGreyedOut or (cooldownResult.isOnFallbackUnit == true and cooldownResult.isStale ~= true)
        end

        if type(iconData.icon.SetDesaturated) == "function" then
            iconData.icon:SetDesaturated(isGreyedOut)
        end
        if type(iconData.icon.SetVertexColor) == "function" then
            if isGreyedOut then
                iconData.icon:SetVertexColor(0.5, 0.5, 0.5)
            else
                iconData.icon:SetVertexColor(1, 1, 1)
            end
        end
    end
end

function UI.IconPool.GetAltValue(_, entry, _)
    if type(entry) ~= "table" then
        return
    end
    if type(entry.GetAltValue) == "function" then
        return entry:GetAltValue()
    end
    return
end
internal.getAltValue = UI.IconPool.GetAltValue

local function createIconFrame(parent)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", 0, 0)

    local createFrame = rawget(_G, "CreateFrame")
    local cooldown = type(createFrame) == "function" and createFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
        or nil
    if type(cooldown) == "table" then
        if type(cooldown.SetAllPoints) == "function" then
            cooldown:SetAllPoints(icon)
        end
        if type(cooldown.SetDrawEdge) == "function" then
            cooldown:SetDrawEdge(false)
        end
        if type(cooldown.SetDrawSwipe) == "function" then
            cooldown:SetDrawSwipe(true)
        end
        -- OnCooldownDone: C++ fires when installed DurationObject reaches zero.
        -- Clears cached aura result for non-maintenance spells so the icon
        -- transitions from aura display to cooldown display on natural expiry.
        if type(cooldown.SetScript) == "function" then
            cooldown:SetScript("OnCooldownDone", function(cd)
                local iData = cd._kcdmIconData
                if type(iData) == "table" and iData._lastAuraResult then
                    iData._lastAuraResult = nil
                    KCDM.Events.RequestRefresh()
                end
            end)
        end
        local PrimaryText = UI.PrimaryText
        if type(PrimaryText.Setup) == "function" then
            PrimaryText.Setup(cooldown)
        end
    else
        cooldown = {}
    end

    local altText = parent:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    altText:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    altText:SetPoint("BOTTOMRIGHT", -2, 2)
    altText:Hide()

    local unknown = parent:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    unknown:SetText("?")
    unknown:SetPoint("CENTER", 0, 0)
    unknown:Hide()

    local borderOverlay = parent:CreateTexture(nil, "OVERLAY")
    borderOverlay:SetAllPoints(parent)
    borderOverlay:SetColorTexture(0, 0, 0, 0)
    borderOverlay:Hide()

    parent._acdmAltText = altText
    parent._acdmIconTexture = icon

    return {
        frame = parent,
        icon = icon,
        cooldown = cooldown,
        altText = altText,
        unknown = unknown,
        borderOverlay = borderOverlay,
    }
end

function UI.IconPool.Create(groupIndex)
    if type(groupIndex) ~= "number" then
        return
    end

    local iconPool = internal.groupIconPools[groupIndex]
    if type(iconPool) ~= "table" then
        iconPool = {}
        internal.groupIconPools[groupIndex] = iconPool
    end

    return iconPool
end
internal.CreateIconPool = UI.IconPool.Create

function UI.IconPool.GetIcon(groupIndex, container, index)
    local iconPool = UI.IconPool.Create(groupIndex)
    if type(iconPool) ~= "table" or type(container) ~= "table" then
        return
    end

    if type(index) == "number" and iconPool[index] then
        return iconPool[index]
    end

    local createFrameFn = rawget(_G, "CreateFrame")
    if type(createFrameFn) ~= "function" then
        return
    end

    local frame = createFrameFn("Frame", nil, container)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            local parent = self:GetParent()
            if parent then
                internal.OnDragStart(parent)
            end
        end
    end)
    frame:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            local parent = self:GetParent()
            if parent then
                internal.OnDragStop(parent)
            end
        end
    end)
    frame:SetScript("OnEnter", internal.OnEnter)
    frame:SetScript("OnLeave", internal.OnLeave)

    local iconData = createIconFrame(frame)
    iconData.frame._acdmIconData = iconData
    if type(iconData.cooldown) == "table" then
        iconData.cooldown._kcdmIconData = iconData
        iconData.cooldown._kcdmElapsed = 0
        if type(iconData.cooldown.SetScript) == "function" then
            iconData.cooldown:SetScript("OnUpdate", function(self, dt)
                self._kcdmElapsed = (self._kcdmElapsed or 0) + dt
                if self._kcdmElapsed < 0.1 then return end
                self._kcdmElapsed = 0
                local PrimaryText = UI.PrimaryText
                if type(PrimaryText) == "table" and type(PrimaryText.RefreshOverlay) == "function" then
                    PrimaryText.RefreshOverlay(self._kcdmIconData)
                end
            end)
        end
    end
    iconPool[#iconPool + 1] = iconData

    return iconData
end
internal.GetIconFromPool = UI.IconPool.GetIcon

function UI.IconPool.ReleaseIcon(iconData)
    if type(iconData) ~= "table" then
        return
    end

    if type(iconData.frame) == "table" then
        iconData.frame:Hide()
        iconData.frame._acdmentry = nil
    end

    iconData._lastAuraResult = nil
    iconData.altTextValue = nil
    if type(iconData.altText) == "table" then
        if type(iconData.altText.SetText) == "function" then
            iconData.altText:SetText("")
        end
        iconData.altText:Hide()
    end
    if type(iconData.unknown) == "table" then
        iconData.unknown:Hide()
    end
end
internal.ReleaseIconToPool = UI.IconPool.ReleaseIcon

function UI.IconPool.RefreshGroup(groupIndex, group)
    local db = KCDM.DB.Get()
    local globalConfig = db and db.config or {}
    local display = group.display or {}
    local zoomedIcons = globalConfig.zoomedIcons == true
    if type(display.zoomedIcons) == "boolean" then
        zoomedIcons = display.zoomedIcons
    end

    local swipeColor = display.swipeColor or globalConfig.swipeColor or nil
    local misc = type(globalConfig.misc) == "table" and globalConfig.misc or {}
    local procEffect = misc.procEffect or "pixel_default"
    local autocastEffect = misc.autocastEffect or "autocast_default"

    local dbModule = KCDM.DB
    local checkGroupVisibility = UI.Containers.CheckGroupVisibility or internal.CheckGroupVisibility
    local getGroupFrame = UI.Containers.GetGroupFrame or internal.GetGroupFrame or internal.GetOrCreateGroupContainer
    local safeSetShown = UI.Containers.SafeSetShown or internal.SafeSetShown
    local applyPrimaryText = UI.PrimaryText.Update or internal.UpdatePrimaryText or internal.ApplyPrimaryText

    local isVisible = true
    if type(checkGroupVisibility) == "function" then
        isVisible = checkGroupVisibility(group, groupIndex)
    end

    local container = type(getGroupFrame) == "function" and getGroupFrame(groupIndex, group) or nil
    if not container then
        return
    end

    if not isVisible then
        if not container._acdmDragging then
            if type(safeSetShown) == "function" then
                safeSetShown(container, false)
            else
                container:Hide()
            end
        end
        return
    end

    local iconPool = UI.IconPool.Create(groupIndex)
    if type(iconPool) ~= "table" then
        return
    end

    local showActiveOnly = group.visibilityMode == "active" or group.visibilityMode == "onCooldown"

    local entries = pooledEntriesArray
    for i = #entries, 1, -1 do
        entries[i] = nil
    end
    local baseEntries
    if type(dbModule) == "table"
        and type(dbModule.Groups) == "table"
        and type(dbModule.Groups.GetEntries) == "function" then
        baseEntries = dbModule.Groups.GetEntries(groupIndex)
    else
        baseEntries = group.entries or {}
    end

    for _, entry in ipairs(baseEntries) do
        local spellIndex = KCDM.SpellIndex:Instance()
        local isKnown = true
        if
            entry.type == "spell"
            and type(spellIndex) == "table"
            and type(spellIndex.IsKnown) == "function"
        then
            isKnown = spellIndex.IsKnown(spellIndex, entry.key)
        end
        local isActive = type(entry.HasActiveAura) == "function" and entry:HasActiveAura()
        local passesFilter = isKnown and (not showActiveOnly or isActive)

        -- Debug logging for filtered-out aura entries
        if passesFilter then
            entries[#entries + 1] = entry
        end
    end

    if showActiveOnly then
        container._prevEntryCount = #entries
    end

    local prevCount = container._kcdmEntryCount or 0
    local entryCountChanged = prevCount ~= #entries
    container._kcdmEntryCount = #entries

    if entryCountChanged then
        for _, iconData in ipairs(iconPool) do
            UI.IconPool.ReleaseIcon(iconData)
        end
        clearIconStateCache(groupIndex)
    end

    while #iconPool < #entries do
        local iconData = UI.IconPool.GetIcon(groupIndex, container, #iconPool + 1)
        if type(iconData) ~= "table" then
            break
        end
    end

    for i, entry in ipairs(entries) do
        local iconData = iconPool[i]
        if iconData then
            local result = entry:GetCooldown()
            local needsUpdate = entryCountChanged or hasIconStateChanged(groupIndex, i, entry, result)
            iconData._acdmentry = entry
            iconData.frame._acdmentry = entry
            iconData._kcdmSwipeColor = swipeColor

            -- Show before cooldown install: SetCooldownFromDurationObject no-ops
            -- on hidden frames in 12.0+.
            iconData.frame:Show()

            if type(result) == "table" and type(result.charges) == "table" then
                entry.hasChargeSystem = true
                if result.charges.current ~= nil and type(entry.UpdateCharges) == "function" then
                    entry:UpdateCharges(result.charges.current)
                end
            end

            if type(entry.GetAltValue) == "function" then
                iconData.altTextValue = entry:GetAltValue()
            end

            -- Apply icon color/desaturation and border every refresh —
            -- these depend on state that can change without triggering needsUpdate
            -- (e.g. aura expiry while off cooldown, target change)
            local usable = entry:IsUsable()
            applyIcon(iconData, entry, zoomedIcons, usable, result)
            applyTargetBorder(iconData, entry, globalConfig)

            if type(applyPrimaryText) == "function" then
                applyPrimaryText(iconData, result)
            end

            UI.Glow.ApplyAutocast(iconData, entry, autocastEffect)
            UI.Glow.ApplyProc(iconData, entry, procEffect)

            if needsUpdate then
                if entry.type == "spell" and entry.id then
                    KCDM.Events.RegisterSpellIcon(entry.id, iconData)
                end

                applyRangeAlpha(iconData, entry)
            end
        end
    end

    if entryCountChanged then
        for i = #entries + 1, #iconPool do
            local iconData = iconPool[i]
            if iconData.frame._acdmentry and iconData.frame._acdmentry.id then
                KCDM.Events.UnregisterSpellIcon(iconData.frame._acdmentry.id)
            end
            UI.Glow.Cleanup(iconData)
            iconData.frame:Hide()
        end
    end

    local layout = group.layout or {}
    local textStyles = type(internal.ResolveGroupTextStyles) == "function"
            and internal.ResolveGroupTextStyles(group, globalConfig, display.iconSize or globalConfig.iconSize or 36)
        or {}

    UI.Layout.GroupIcons(container, iconPool, {
        iconSize = display.iconSize or globalConfig.iconSize or 36,
        padding = display.padding or globalConfig.padding or 4,
        growthDirection = layout.growthDirection or "DOWN",
        primaryTextStyle = textStyles.primaryText,
        altTextStyle = textStyles.altText,
    }, #entries)

    if type(safeSetShown) == "function" then
        safeSetShown(container, true)
    else
        container:Show()
    end
end
internal.RefreshGroup = UI.IconPool.RefreshGroup
UI.Containers.RefreshGroup = UI.IconPool.RefreshGroup

UI._internal = internal
KCDM.UI = UI

function UI.IconPool.ClearStateCache()
    for groupIndex in pairs(iconStateCache) do
        iconStateCache[groupIndex] = nil
    end
end
