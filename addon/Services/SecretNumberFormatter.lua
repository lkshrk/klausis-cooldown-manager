-- luacheck: globals C_StringUtil AbbreviateLargeNumbers AbbreviateNumbers issecretvalue
local SecretNumberFormatter = KCDM.Module("SecretNumberFormatter")

local TruncateWhenZero = C_StringUtil and C_StringUtil.TruncateWhenZero

-- Clean scalar abbreviation. Retail's AbbreviateLargeNumbers only kicks in at
-- 8+ digits (>=10M → "M"), returning thousand-separated strings below that —
-- useless for <100k values like absorbs or small resource totals.
local function formatScalar(value)
    if type(value) ~= "number" then return tostring(value) end
    if value >= 1e9 then return string.format("%.1fB", value / 1e9) end
    if value >= 1e6 then return string.format("%.1fM", value / 1e6) end
    if value >= 1e3 then return string.format("%.0fk", value / 1e3) end
    return tostring(value)
end

local function FormatNumber(value)
    if value == nil then return "", true end

    -- Zero detection is secret-safe via TruncateWhenZero: "" means zero (for
    -- both secret and scalar inputs). We only read the result's string value
    -- to detect zero — never to render.
    if TruncateWhenZero then
        local truncated = TruncateWhenZero(value)
        if not issecretvalue(truncated) and truncated == "" then
            return "", true
        end
    end

    -- Non-secret scalar: custom abbreviation with clean thresholds.
    if not (issecretvalue and issecretvalue(value)) and type(value) == "number" then
        return formatScalar(value), false
    end

    -- Secret value: AbbreviateNumbers is SecretArguments-safe AND abbreviates
    -- at 1k threshold, unlike AbbreviateLargeNumbers (8-digit threshold).
    if type(AbbreviateNumbers) == "function" then
        return AbbreviateNumbers(value), false
    end
    if type(AbbreviateLargeNumbers) == "function" then
        return AbbreviateLargeNumbers(value), false
    end
    return tostring(value), false
end

function SecretNumberFormatter.Analyze(secretNumber)
    if secretNumber == nil then
        return "zero", nil
    end

    if TruncateWhenZero then
        local result, isZero = FormatNumber(secretNumber)
        if isZero == true then
            return "zero", nil
        elseif isZero == false then
            return "value", result
        end
    end

    local ok, isZero = pcall(function() return secretNumber == 0 end)

    if ok then
        if isZero then
            return "zero", nil
        else
            local result, _ = FormatNumber(secretNumber)
            return "value", result
        end
    end

    return "unknown", FormatNumber(secretNumber)
end

function SecretNumberFormatter.SetFormattedText(fontString, secretNumber)
    if not fontString or type(fontString.SetText) ~= "function" then
        return
    end

    local status, displayValue = SecretNumberFormatter.Analyze(secretNumber)

    if status == "zero" then
        fontString:SetText("")
        fontString:SetAlpha(0)
    elseif status == "value" then
        fontString:SetText(displayValue)
        fontString:SetTextColor(1, 1, 1)
        fontString:SetAlpha(1)
    else
        fontString:SetText(displayValue)
        fontString:SetTextColor(0.5, 0.5, 0.5)
        fontString:SetAlpha(0.6)
    end
end

KCDM.SecretNumberFormatter = SecretNumberFormatter