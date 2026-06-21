local UI = KCDM.Module("UI")
UI.Containers = UI.Containers or {}
UI.IconPool = UI.IconPool or {}
UI.PrimaryText = UI.PrimaryText or {}
UI.ResourceBar = UI.ResourceBar or {}
UI.CastBar = UI.CastBar or {}
local internal = UI._internal or {}

internal.groupContainers = internal.groupContainers or {}
internal.groupIconPools = internal.groupIconPools or {}
internal.initialized = internal.initialized or false

function UI.Init()
    if internal.initialized then
        return
    end
    internal.initialized = true

    if type(internal.InitResourceBar) == "function" then
        internal.InitResourceBar()
    end

    if type(internal.InitCastBar) == "function" then
        internal.InitCastBar()
    end

    UI.Refresh()
end

function UI.Refresh(entries)
    if not internal.initialized then
        return
    end

    local db = KCDM.DB.Get()
    local groups = db and db.groups or {}

    local safeSetShown = UI.Containers.SafeSetShown or internal.SafeSetShown
    local refreshGroup = UI.Containers.RefreshGroup or internal.RefreshGroup
    local checkVisibility = internal.CheckGroupVisibility

    if type(entries) == "table" and #entries > 0 then
        local tempGroup = {
            name = "Temp",
            anchor = {
                point = "CENTER",
                parentKey = "SCREEN_CENTER",
                relativeTo = "UIParent",
                relativePoint = "CENTER",
                offsetX = 0,
                offsetY = 0,
            },
            display = db and db.config or {},
            visibilityMode = "always",
            entries = entries,
        }
        if type(refreshGroup) == "function" then
            refreshGroup(1, tempGroup)
        end
    else
        if type(refreshGroup) == "function" then
            for groupIndex, group in ipairs(groups) do
                refreshGroup(groupIndex, group)
            end
        end
    end

    local resourceLayoutReady = nil

    if type(internal.RefreshResourceBarLayout) == "function" then
        resourceLayoutReady = internal.RefreshResourceBarLayout()
    elseif type(internal.RefreshResourceBar) == "function" then
        internal.RefreshResourceBar()
    end

    local castFrame, castConfig = nil, nil
    if type(internal.RefreshCastBarLayout) == "function" then
        castFrame, castConfig = internal.RefreshCastBarLayout()
    elseif type(internal.RefreshCastBar) == "function" then
        internal.RefreshCastBar()
    end

    for groupIndex, container in pairs(internal.groupContainers) do
        if not container._acdmDragging then
            local group = groups[groupIndex]
            local shouldShow = group and checkVisibility and checkVisibility(group, groupIndex) or true
            if not shouldShow then
                if type(safeSetShown) == "function" then
                    safeSetShown(container, false)
                else
                    container:Hide()
                end
            end
        end
    end

    if type(internal.ApplyResourceBarVisibility) == "function" then
        internal.ApplyResourceBarVisibility(resourceLayoutReady)
    end

    if type(internal.ApplyCastBarVisibility) == "function" then
        internal.ApplyCastBarVisibility(castFrame, castConfig or UI.CastBar.GetConfig())
    end
end

function UI.CleanupGroup(groupIndex)
    if type(groupIndex) ~= "number" then
        return
    end

    local iconPool = internal.groupIconPools[groupIndex]
    if iconPool then
        for _, iconData in ipairs(iconPool) do
            if iconData.frame then
                local libStub = rawget(_G, "LibStub")
                local LibCustomGlow = libStub and libStub("LibCustomGlow-1.0", true)
                if LibCustomGlow then
                    LibCustomGlow.PixelGlow_Stop(iconData.frame, "procGlow")
                    LibCustomGlow.AutoCastGlow_Stop(iconData.frame, "autocastGlow")
                end
                iconData.frame._acdProcGlowState = nil
                iconData.frame._acdAutocastState = nil
                iconData.frame:Hide()
                iconData.frame:SetParent(nil)
            end
        end
        internal.groupIconPools[groupIndex] = nil
    end

    local container = internal.groupContainers[groupIndex]
    if container then
        container:Hide()
        container:SetParent(nil)
        internal.groupContainers[groupIndex] = nil
    end
end

function UI.ReindexGroups(deletedIndex)
    if type(deletedIndex) ~= "number" then
        return
    end

    local maxIndex = 0
    for i in pairs(internal.groupContainers) do
        if i > maxIndex then
            maxIndex = i
        end
    end

    for i = deletedIndex + 1, maxIndex do
        local newIndex = i - 1

        if internal.groupIconPools[i] then
            internal.groupIconPools[newIndex] = internal.groupIconPools[i]
            internal.groupIconPools[i] = nil
        end

        if internal.groupContainers[i] then
            local container = internal.groupContainers[i]
            internal.groupContainers[newIndex] = container
            internal.groupContainers[i] = nil
            container._acdmgcgroupIndex = newIndex
        end
    end
end

internal.CheckGroupVisibility = internal.CheckGroupVisibility or UI.Containers.CheckGroupVisibility
internal.SafeSetShown = internal.SafeSetShown or UI.Containers.SafeSetShown
internal.GetGroupFrame = internal.GetGroupFrame or UI.Containers.GetGroupFrame
internal.GetOrCreateGroupContainer = internal.GetOrCreateGroupContainer or UI.Containers.GetGroupFrame
internal.RefreshGroup = internal.RefreshGroup or UI.Containers.RefreshGroup

internal.CreateIconPool = internal.CreateIconPool or UI.IconPool.Create
internal.GetIconFromPool = internal.GetIconFromPool or UI.IconPool.GetIcon
internal.ReleaseIconToPool = internal.ReleaseIconToPool or UI.IconPool.ReleaseIcon
internal.getAltValue = internal.getAltValue or UI.IconPool.GetAltValue

internal.UpdatePrimaryText = internal.UpdatePrimaryText or UI.PrimaryText.Update
internal.SetPrimaryText = internal.SetPrimaryText or UI.PrimaryText.SetText

internal.RefreshResourceBar = internal.RefreshResourceBar or UI.ResourceBar.Refresh
internal.RefreshResourceBarLayout = internal.RefreshResourceBarLayout or UI.ResourceBar.RefreshLayout
internal.ApplyResourceBarVisibility = internal.ApplyResourceBarVisibility or UI.ResourceBar.ApplyVisibility
internal.InitResourceBar = internal.InitResourceBar or UI.ResourceBar.Init

internal.RefreshCastBar = internal.RefreshCastBar or UI.CastBar.Refresh
internal.RefreshCastBarLayout = internal.RefreshCastBarLayout or UI.CastBar.RefreshLayout
internal.ApplyCastBarVisibility = internal.ApplyCastBarVisibility or UI.CastBar.ApplyVisibility
internal.InitCastBar = internal.InitCastBar or UI.CastBar.Init

UI._internal = internal
KCDM.UI = UI
