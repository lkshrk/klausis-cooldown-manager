local UI = KCDM.Module("UI")
UI.Layout = UI.Layout or {}
local internal = UI._internal or {}

function UI.Layout.GroupIcons(container, iconPool, config, visibleCount)
    if not container or not iconPool then
        return
    end

    local internalState = UI._internal or internal

    local iconSize = config.iconSize or 36
    local padding = config.padding or 4
    local growth = config.growthDirection or "DOWN"
    local primaryTextStyle = config.primaryTextStyle
    local altTextStyle = config.altTextStyle

    local count = type(visibleCount) == "number" and visibleCount or #iconPool
    if count == 0 then
        if not container._acdmDragging then
            container:SetSize(iconSize, iconSize)
        end
        return
    end

    local isVertical = growth == "UP" or growth == "DOWN"
    local width = isVertical and iconSize or (count * (iconSize + padding) - padding)
    local height = isVertical and (count * (iconSize + padding) - padding) or iconSize
    if not container._acdmDragging then
        container:SetSize(math.max(width, 1), math.max(height, 1))
    end

    for i, iconData in ipairs(iconPool) do
        local frame = iconData.frame
        frame:SetSize(iconSize, iconSize)
        iconData.icon:SetSize(iconSize, iconSize)

        local x, y = 0, -(i - 1) * (iconSize + padding)
        if growth == "UP" then
            y = (i - 1) * (iconSize + padding)
        elseif growth == "RIGHT" then
            x, y = (i - 1) * (iconSize + padding), 0
        elseif growth == "LEFT" then
            x, y = -(i - 1) * (iconSize + padding), 0
        end

        local point, relPoint = "TOP", "TOP"
        if growth == "UP" then
            point, relPoint = "BOTTOM", "BOTTOM"
        elseif growth == "RIGHT" then
            point, relPoint = "LEFT", "LEFT"
        elseif growth == "LEFT" then
            point, relPoint = "RIGHT", "RIGHT"
        end

        frame:ClearAllPoints()
        frame:SetPoint(point, container, relPoint, x, y)
        frame:SetAlpha(1)

        if type(internalState.ApplyTextStyle) == "function" then
            if type(internalState.ApplyPrimaryTextStyle) == "function" and iconData.cooldown then
                internalState.ApplyPrimaryTextStyle(iconData, iconData.frame, primaryTextStyle)
                if type(internalState.ReapplyPrimaryTextColor) == "function" then
                    internalState.ReapplyPrimaryTextColor(iconData)
                end
            end
            if iconData.altText then
                internalState.ApplyTextStyle(iconData.altText, iconData.frame, altTextStyle)
            end
        end

        if iconData.altText then
            if iconData.altTextValue then
                iconData.altText:SetText(iconData.altTextValue)
                iconData.altText:Show()
            else
                if type(iconData.altText.SetText) == "function" then
                    iconData.altText:SetText("")
                end
                iconData.altText:Hide()
            end
        end

    end
end

internal.LayoutGroupIcons = UI.Layout.GroupIcons

KCDM.UI = UI
