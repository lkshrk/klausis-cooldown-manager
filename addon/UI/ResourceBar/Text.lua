-- luacheck: globals AbbreviateLargeNumbers C_StringUtil UnitHealthMissing
local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}
UI.ResourceBar.Text = UI.ResourceBar.Text or {}

local function formatLargeNumberValue(value)
    if value == nil then return nil end

    if type(AbbreviateLargeNumbers) == "function" then
        local ok, formatted = pcall(AbbreviateLargeNumbers, value)
        if ok and formatted ~= nil then
            return formatted
        end
    end

    return value
end

local function truncateWhenZeroValue(value)
    if value == nil then return nil end

    if type(C_StringUtil) == "table" and type(C_StringUtil.TruncateWhenZero) == "function" then
        local ok, truncated = pcall(C_StringUtil.TruncateWhenZero, value)
        if ok and truncated ~= nil then
            return truncated
        end
    end

    return value
end

local function setLabelOnRegion(fontString, current, max, format, _powerType)
    if not fontString or type(fontString.SetText) ~= "function" then
        return
    end

    local formatted = nil

    if format == "current" then
        formatted = formatLargeNumberValue(current)
    elseif format == "currentMax" then
        local currentText = formatLargeNumberValue(current)
        local maxText = formatLargeNumberValue(max)
        if currentText ~= nil and maxText ~= nil and type(fontString.SetFormattedText) == "function" then
            local ok = pcall(fontString.SetFormattedText, fontString, "%s / %s", currentText, maxText)
            if ok then
                fontString:Show()
                return
            end
        end
    elseif format == "missing" then
        local missing = type(UnitHealthMissing) == "function" and UnitHealthMissing("player") or nil
        if missing == nil then
            formatted = ""
        else
            -- TruncateWhenZero detects zero safely for secrets: "" = zero/hide, non-empty = show
            -- Abbreviate the original secret value (not the truncated string) for display
            local truncated = truncateWhenZeroValue(missing)
            -- TruncateWhenZero returns a secret for non-zero values — never compare to "".
            -- Secret result means non-zero; plain "" means zero/hide.
            local isNonZero = truncated ~= nil
                and (_G.issecretvalue(truncated) or truncated ~= "")
            if isNonZero then
                -- Route through AbbreviateLargeNumbers (SecretArguments-safe)
                -- so missing renders abbreviated. Secrets pass through C++;
                -- scalars abbreviate locally.
                ---@type any
                local missingArg = formatLargeNumberValue(missing)
                if missingArg == nil then missingArg = missing end
                fontString:SetFormattedText("-%s", missingArg)
                fontString:Show()
                return
            else
                formatted = ""
            end
        end
    end

    if formatted ~= nil then
        fontString:SetText(formatted)
        fontString:Show()
        return
    end

    fontString:SetText("")
    fontString:Show()
end

function UI.ResourceBar.Text.SetLabel(fontString, current, max, format, powerType)
    setLabelOnRegion(fontString, current, max, format, powerType)
end

function UI.ResourceBar.Text.FormatNumber(value)
    return formatLargeNumberValue(value)
end

function UI.ResourceBar.Text.TruncateZero(value)
    return truncateWhenZeroValue(value)
end

