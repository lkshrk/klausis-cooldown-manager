local UI = KCDM.Module("UI")
UI.Containers = UI.Containers or {}
local internal = UI._internal or {}
local Visibility = KCDM.Visibility
local Utils = KCDM.Utils

function UI.Containers.CheckGroupVisibility(group, groupIndex)
    if type(group) ~= "table" then
        return false
    end

    local db = KCDM.DB.Get()
    if db and db.locked == false then
        return true
    end

    local mode = type(group.visibilityMode) == "string" and group.visibilityMode or "always"

    if not Visibility.CheckMode(mode) then
        return false
    end

    local dbModule = KCDM.DB
    if type(dbModule) == "table"
        and type(dbModule.Config) == "table" and type(dbModule.Config.GetEffective) == "function"
        and type(groupIndex) == "number"
    then
        local isMounted, inVehicle = Visibility.IsMountedOrInVehicle()
        local hideOnMount = dbModule.Config.GetEffective(groupIndex, "hideOnMount", nil, nil, false) == true
        local hideInVehicle = dbModule.Config.GetEffective(groupIndex, "hideInVehicle", nil, nil, false) == true

        if (isMounted and hideOnMount) or (inVehicle and hideInVehicle) then
            return false
        end
    end

    return true
end
internal.CheckGroupVisibility = UI.Containers.CheckGroupVisibility

function UI.Containers.SafeSetShown(frame, shown)
    if type(frame) ~= "table" then
        return false
    end

    if Visibility.InCombatLockdown() then
        if type(frame.IsProtected) == "function" and frame:IsProtected() then
            return false
        end
    end

    if shown then
        if type(frame.Show) == "function" then
            frame:SetAlpha(1)
            frame:Show()
            return true
        end
        return false
    end

    if type(frame.Hide) == "function" then
        frame:Hide()
        return true
    end

    return false
end
internal.SafeSetShown = UI.Containers.SafeSetShown

function UI.Containers.SyncGroupContainerMouseState()
    local db = KCDM.DB.Get()
    local enableMouse = not (db and db.locked == true)
    local timer = rawget(_G, "C_Timer")
    local wasLocked = internal._groupContainerMouseLocked == true

    internal._mouseStateSyncToken = (internal._mouseStateSyncToken or 0) + 1
    local syncToken = internal._mouseStateSyncToken

    local function applyMouseState(shouldEnable)
        if syncToken ~= internal._mouseStateSyncToken then
            return
        end

        for _, container in pairs(internal.groupContainers) do
            Utils.SyncDraggableFrameMouseState(container, shouldEnable)
        end
    end

    if not enableMouse then
        internal._groupContainerMouseEnablePending = nil
        internal._groupContainerMouseLocked = true
        applyMouseState(false)
        return false
    end

    if internal._groupContainerMouseEnablePending == true then
        return true
    end

    if wasLocked and type(timer) == "table" and type(timer.After) == "function" then
        internal._groupContainerMouseEnablePending = true
        timer.After(0, function()
            if syncToken ~= internal._mouseStateSyncToken then
                return
            end

            if internal._groupContainerMouseEnablePending ~= true then
                return
            end

            if not (KCDM.DB.Get() and KCDM.DB.Get().locked == true) then
                internal._groupContainerMouseEnablePending = nil
                internal._groupContainerMouseLocked = false
                applyMouseState(true)
            end
        end)
        internal._groupContainerMouseLocked = false
        return true
    end

    internal._groupContainerMouseEnablePending = nil
    internal._groupContainerMouseLocked = false
    applyMouseState(enableMouse)

    return enableMouse
end
internal.SyncGroupContainerMouseState = UI.Containers.SyncGroupContainerMouseState

function internal.OnDragStart(frame)
    Utils.StartFrameDrag(frame)
end

function internal.OnDragStop(frame)
    Utils.StopFrameDrag(frame)
end

local dragHandlerInitialized = false

local function initGlobalDragHandler()
    if dragHandlerInitialized then return end
    dragHandlerInitialized = true

    local createFrame = rawget(_G, "CreateFrame")
    if type(createFrame) ~= "function" then return end

    local listener = createFrame("Frame")
    listener:RegisterEvent("GLOBAL_MOUSE_UP")
    listener:SetScript("OnEvent", function(_, _, button)
        if button == "LeftButton" then
            for _, container in pairs(internal.groupContainers) do
                if container._acdmDragging then
                    Utils.StopFrameDrag(container)
                end
            end
        end
    end)
end

function internal.OnEnter(frame)
    local gameTooltip = rawget(_G, "GameTooltip")
    if type(gameTooltip) ~= "table" then
        return
    end

    if type(gameTooltip.SetOwner) == "function" then
        gameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    end

    if frame._acdmentry then
        if frame._acdmentry.type == "spell" and type(gameTooltip.SetSpellByID) == "function" then
            gameTooltip:SetSpellByID(frame._acdmentry.id)
        elseif frame._acdmentry.type == "item" and type(gameTooltip.SetItemByID) == "function" then
            gameTooltip:SetItemByID(frame._acdmentry.id)
        end
    end

    if type(gameTooltip.Show) == "function" then
        gameTooltip:Show()
    end
end

function internal.OnLeave()
    local gameTooltip = rawget(_G, "GameTooltip")
    if type(gameTooltip) == "table" and type(gameTooltip.Hide) == "function" then
        gameTooltip:Hide()
    end
end

function UI.Containers.GetGroupFrame(groupIndex, group)
    local createFrame = rawget(_G, "CreateFrame")
    if type(createFrame) ~= "function" then
        return
    end

    local uiParent = rawget(_G, "UIParent")
    local container = internal.groupContainers[groupIndex]

    if not container then
        initGlobalDragHandler()
        local frameName = groupIndex == 1 and "KCDMContainer" or ("KCDMGroup" .. groupIndex)
        container = createFrame("Frame", frameName, uiParent)
        container:SetSize(100, 100)
        container:SetAlpha(0)
        container:Show()
        container._acdmgcgroupIndex = groupIndex
        Utils.SetupDraggableFrame(container, {
            dragStateKey = "_acdmDragging",
            isEnabled = true,
            isLocked = function()
                return KCDM.DB.Get() and KCDM.DB.Get().locked == true
            end,
            onDragStop = function(self, point, relativeTo, relativePoint, x, y)
                local index = self._acdmgcgroupIndex
                if not index then
                    return
                end

                local db = KCDM.DB.Get()
                if not (db and db.groups and db.groups[index]) then
                    return
                end

                local anchor = Utils.BuildAnchorFromPoint(
                    point,
                    relativeTo,
                    relativePoint,
                    x,
                    y,
                    db.groups[index].anchor
                )

                if anchor then
                    db.groups[index].anchor = anchor
                end
            end,
        })
        internal.groupContainers[groupIndex] = container
        internal.groupIconPools[groupIndex] = {}
    end

    internal.SyncGroupContainerMouseState()

    if container._acdmDragging then
        return container
    end

    local anchor = group and group.anchor or {
        point = "CENTER",
        parentKey = "SCREEN_CENTER",
        relativeTo = "UIParent",
        relativePoint = "CENTER",
        offsetX = 0,
        offsetY = 0,
    }

    local parentFrame = uiParent
    if type(anchor) == "table" then
        local parentKey = anchor.parentKey
        if type(parentKey) == "string" then
            if parentKey == "SCREEN_CENTER" then
                parentFrame = uiParent
                anchor.relativeTo = "UIParent"
            else
                local targetGroupName = parentKey:match("^GROUP:(.+)$")
                if targetGroupName then
                    local groups = KCDM.DB.Groups.GetAll()
                    for i, grp in ipairs(groups) do
                        if grp.name == targetGroupName and type(internal.groupContainers[i]) == "table" then
                            parentFrame = internal.groupContainers[i]
                            break
                        end
                    end
                else
                    local frameName = parentKey:match("^FRAME:(.+)$")
                    if frameName and type(rawget(_G, frameName)) == "table" then
                        parentFrame = rawget(_G, frameName)
                        anchor.relativeTo = frameName
                    end
                end
            end
        end
    end

    container:ClearAllPoints()
    container:SetPoint(
        anchor.point or "CENTER",
        parentFrame,
        anchor.relativePoint or anchor.point or "CENTER",
        anchor.offsetX or 0,
        anchor.offsetY or 1
    )

    local strata = type(anchor) == "table" and anchor.frameStrata or nil
    if type(strata) ~= "string" then
        strata = "MEDIUM"
    end
    pcall(container.SetFrameStrata, container, strata)

    return container
end
internal.GetGroupFrame = UI.Containers.GetGroupFrame
internal.GetOrCreateGroupContainer = UI.Containers.GetGroupFrame

UI._internal = internal
KCDM.UI = UI
