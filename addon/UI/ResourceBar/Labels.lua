-- UI/ResourceBar/Labels.lua — Resource bar label and text formatting.
-- luacheck: globals UnitHealthPercent UnitPowerPercent UnitHealthMissing UnitPowerMissing
-- luacheck: globals AbbreviateLargeNumbers C_StringUtil CurveConstants C_CurveUtil Enum

local UI = KCDM.Module("UI")
UI.ResourceBar = UI.ResourceBar or {}

local SecretNumberFormatter = KCDM.SecretNumberFormatter
local Secret = KCDM.Secret

local function getFrame(barType)
    return UI.ResourceBar._getFrame and UI.ResourceBar._getFrame(barType)
end

-- === TEXT HELPERS ===

-- Integer-step curve for percentage rendering.
-- UnitHealth/PowerPercent evaluates the supplied curve at the 0..1 ratio.
-- Per 12.0 contract (API_UnitHealthPercent SecretWhenCurveSecret predicate):
--   * If the curve itself has no secret values, evaluating it on a SECRET input
--     produces a NON-SECRET result — the curve "launders" the secret.
--   * CurveConstants.ScaleTo100 is Linear (0,0)→(1,100) and returns a float; we
--     then cannot apply "%.0f" to a secret fallthrough without hitting the
--     arithmetic gate ("%.0f" on a secret number throws).
-- A Step curve with integer breakpoints at (i/100, i) for i=0..100 quantizes
-- the ratio to an integer bucket, so the evaluated result is already an integer
-- (and non-secret when the curve is non-secret). Floor behavior: 32.9% → 32.
-- Offset x by -1e-5 so that exact boundary inputs (x = i/100) fall into the
-- correct bucket under the "returns previous.y when x <= current.x" step rule.
local integerPercentCurve

local function getIntegerPercentCurve()
    if integerPercentCurve ~= nil then
        return integerPercentCurve
    end
    if type(C_CurveUtil) ~= "table" or type(C_CurveUtil.CreateCurve) ~= "function" then
        return nil
    end
    if type(Enum) ~= "table" or type(Enum.LuaCurveType) ~= "table" then
        return nil
    end
    local curve = C_CurveUtil.CreateCurve()
    if not curve then return nil end
    curve:SetType(Enum.LuaCurveType.Step)
    local epsilon = 1e-5
    for i = 0, 100 do
        curve:AddPoint(i / 100 - epsilon, i)
    end
    -- Cap past 100% (overheal / full) so evaluations at x >= 1 return 100.
    curve:AddPoint(1 + epsilon, 100)
    integerPercentCurve = curve
    return curve
end

local function getDisplayPercentage(powerType)
    ---@diagnostic disable-next-line: param-type-mismatch
    local curve = getIntegerPercentCurve()
        or (type(CurveConstants) == "table" and CurveConstants.ScaleTo100 or nil)

    if powerType == "HEALTH" then
        if type(UnitHealthPercent) ~= "function" then
            return
        end
        ---@diagnostic disable-next-line: param-type-mismatch
        return UnitHealthPercent("player", nil, curve)
    end

    if type(UnitPowerPercent) ~= "function" or powerType == nil then
        return
    end
    ---@diagnostic disable-next-line: param-type-mismatch
    return UnitPowerPercent("player", powerType, nil, curve)
end

local function formatLargeNumberValue(value)
    if value == nil then
        return
    end
    if type(AbbreviateLargeNumbers) == "function" then
        local ok, formatted = pcall(AbbreviateLargeNumbers, value)
        if ok and formatted ~= nil then
            return formatted
        end
    end
    return value
end

local function getMissingValue(powerType)
    if powerType == "HEALTH" then
        return type(UnitHealthMissing) == "function" and UnitHealthMissing("player") or nil
    end
    return type(UnitPowerMissing) == "function" and UnitPowerMissing("player", powerType) or nil
end

-- Prepare a token arg for delivery through FontString:SetFormattedText("%s", ...).
-- AbbreviateLargeNumbers is SecretArguments in 12.0 — accepts secret scalars and
-- returns a secret abbreviated string. Route EVERYTHING through it (secrets too);
-- fall back to raw only if the call fails.
local function prepareArgForWidget(raw)
    if raw == nil then return "" end
    if type(AbbreviateLargeNumbers) == "function" then
        local ok, abbreviated = pcall(AbbreviateLargeNumbers, raw)
        if ok and abbreviated ~= nil then
            return abbreviated
        end
    end
    return raw
end

local function prepareTokenArg(name, current, max, powerType)
    if name == "cur" then
        return prepareArgForWidget(current)
    elseif name == "max" then
        return prepareArgForWidget(max)
    elseif name == "pct" then
        local pct = getDisplayPercentage(powerType)
        if pct == nil then return "" end
        -- pct is already an integer (Step curve quantized the ratio to 0..100).
        -- Non-secret path: %.0f is a no-op but guards against trailing ".0" in
        -- some Lua implementations. Secret path: forward opaquely — the Step
        -- curve should have laundered most secrets, but defend against engines
        -- where the secret predicate still fires.
        if Secret and Secret.Is(pct) then
            return pct
        end
        local ok, formatted = pcall(string.format, "%.0f", pct)
        if ok and type(formatted) == "string" then
            return formatted
        end
        return pct
    elseif name == "deficit" then
        return prepareArgForWidget(getMissingValue(powerType))
    end
    return ""
end

local TOKEN_PATTERN = "{(%w+)}"

-- Render template by concatenating literal segments with token values. Secret
-- values concatenate with strings (12.0 contract) and the resulting (possibly
-- secret) string is passed to the widget's native %s path via SetFormattedText.
-- NEVER compare the token result with "" or any string literal — secret strings
-- from AbbreviateLargeNumbers(secret) reject equality comparison. Treat nil as
-- empty; always concat non-nil (empty string concats to no-op).
local function renderTemplate(template, current, max, powerType)
    local out = ""
    local cursor = 1
    while true do
        local s, e, name = template:find(TOKEN_PATTERN, cursor)
        if not s then
            out = out .. template:sub(cursor)
            return out
        end
        if s > cursor then
            out = out .. template:sub(cursor, s - 1)
        end
        local value = prepareTokenArg(name, current, max, powerType)
        if value ~= nil then
            out = out .. value
        end
        cursor = e + 1
    end
end

local function setLabelOnRegion(fontString, current, max, format, powerType)
    if not fontString then return end

    if format == "none" then
        fontString:Hide()
        return
    end

    local formatted = nil

    if format == "current" then
        formatted = formatLargeNumberValue(current)
        if formatted ~= nil then
            fontString:SetText(formatted)
            fontString:Show()
            return
        end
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
        local missing
        if powerType == "HEALTH" then
            missing = type(UnitHealthMissing) == "function" and UnitHealthMissing("player") or nil
        else
            missing = type(UnitPowerMissing) == "function" and UnitPowerMissing("player", powerType) or nil
        end

        if missing == nil then
            formatted = ""
        else
            local isNonZero = false
            if type(C_StringUtil) == "table" and type(C_StringUtil.TruncateWhenZero) == "function" then
                local ok, result = pcall(C_StringUtil.TruncateWhenZero, missing)
                -- TruncateWhenZero may return a secret string — never compare secrets to "".
                -- A secret result means non-zero (TruncateWhenZero returns "" for zero, secret for non-zero).
                if ok and result ~= nil then
                    if _G.issecretvalue(result) then
                        isNonZero = true
                    else
                        isNonZero = result ~= ""
                    end
                end
            end
            if isNonZero then
                -- Route through AbbreviateLargeNumbers (SecretArguments-safe)
                -- so missing renders as "-150k" not "-150000". Secrets pass
                -- through the C++ path; scalars abbreviate locally.
                ---@type any
                local missingArg = missing
                if type(AbbreviateLargeNumbers) == "function" then
                    local ok, abbreviated = pcall(AbbreviateLargeNumbers, missing)
                    if ok and abbreviated ~= nil then
                        missingArg = abbreviated
                    end
                end
                fontString:SetFormattedText("-%s", missingArg)
                fontString:Show()
                return
            else
                formatted = ""
            end
        end
    elseif format == "percentage" then
        local pct = getDisplayPercentage(powerType)
        if pct ~= nil and type(fontString.SetFormattedText) == "function" then
            -- Secret values reject %.Nf precision specifiers. Forward opaquely
            -- via %s%% so the widget's native render path handles secrets.
            if Secret and Secret.Is(pct) then
                local ok = pcall(fontString.SetFormattedText, fontString, "%s%%", pct)
                if ok then
                    fontString:Show()
                    return
                end
            else
                local ok = pcall(fontString.SetFormattedText, fontString, "%.0f%%", pct)
                if ok then
                    fontString:Show()
                    return
                end
            end
        end
        if pct ~= nil then
            fontString:SetText(tostring(pct))
            fontString:Show()
            return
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

local function applyTextRegion(fontString, textSubConfig, current, max, powerType, fallbackFormat)
    if not fontString then return end
    if type(textSubConfig) == "table" and type(textSubConfig.template) == "string" then
        local template = textSubConfig.template
        if template == "" then
            fontString:Hide()
            return
        end
        if type(fontString.SetFormattedText) ~= "function" then
            fontString:Hide()
            return
        end
        -- Route through SetFormattedText("%s", ...) so secret values flow to the
        -- widget's native secret-aware path instead of Lua-level string ops.
        local rendered = renderTemplate(template, current, max, powerType)
        local ok = pcall(fontString.SetFormattedText, fontString, "%s", rendered)
        if ok then
            fontString:Show()
        else
            fontString:Hide()
        end
        return
    end
    setLabelOnRegion(fontString, current, max, fallbackFormat or "currentMax", powerType)
end

local function setLabels(barType, current, max, powerType, textConfig, absorbAmount)
    local f = getFrame(barType)
    if not f then return end

    textConfig = textConfig or {}
    local mainConfig = textConfig.main or {}
    local additionalConfig = textConfig.additional or {}
    local mainFormat = mainConfig.labelFormat
    local additionalFormat = additionalConfig.labelFormat

    if UI.ResourceBar.GetResolvedLabelFormat then
        mainFormat = UI.ResourceBar.GetResolvedLabelFormat(barType, "main", powerType)
        additionalFormat = UI.ResourceBar.GetResolvedLabelFormat(barType, "additional", powerType)
    end

    applyTextRegion(f.MainText, mainConfig, current, max, powerType, mainFormat or "currentMax")
    applyTextRegion(f.AdditionalText, additionalConfig, current, max, powerType, additionalFormat or "none")

    if barType == "health" and absorbAmount ~= nil then
        local config = UI.ResourceBar.GetConfig and UI.ResourceBar.GetConfig(barType) or {}
        local absorb = type(config.absorb) == "table" and config.absorb or {}
        if absorb.showAmount == true then
            -- Analyze unwraps the secret contract: "zero" → hide, "value"/"unknown"
            -- → abbreviated display string (SecretArguments-safe via C_StringUtil +
            -- AbbreviateLargeNumbers). Re-using the already-formatted value avoids
            -- a redundant AbbreviateLargeNumbers call.
            local status, formattedAbsorb = SecretNumberFormatter.Analyze(absorbAmount)
            if status ~= "zero" and formattedAbsorb ~= nil then
                local currentText = f.MainText:GetText() or ""
                -- SetFormattedText with %s is SecretArguments-safe for Text aspect —
                -- secret-wrapped strings flow through the widget's native path.
                pcall(function()
                    f.MainText:SetFormattedText("%s (+%s)", currentText, formattedAbsorb)
                end)
            end
        end
    end
end

local function setTextFont(fontString, fontFace, fontSize, fontFlags)
    local Utils = KCDM.Utils
    if Utils and Utils.SafeSetFont then
        Utils.SafeSetFont(fontString, fontFace, fontSize, fontFlags)
    elseif fontString and type(fontString.SetFont) == "function" then
        fontString:SetFont(fontFace or "Fonts\\FRIZQT__.TTF", fontSize or 12, fontFlags or "OUTLINE")
    end
end

local function setTextColor(fontString, color)
    if fontString and type(fontString.SetTextColor) == "function" then
        fontString:SetTextColor(
            color and color.r or 1,
            color and color.g or 1,
            color and color.b or 1,
            color and color.a or 1
        )
    end
end

local function applyTextAppearance(barType, textConfig)
    local f = getFrame(barType)
    if not f then return end

    textConfig = textConfig or {}
    local mainConfig = textConfig.main or {}
    local additionalConfig = textConfig.additional or {}

    setTextFont(f.MainText, mainConfig.fontFace, mainConfig.fontSize, mainConfig.fontFlags)
    setTextColor(f.MainText, mainConfig.color)
    setTextFont(f.AdditionalText, additionalConfig.fontFace, additionalConfig.fontSize, additionalConfig.fontFlags)
    setTextColor(f.AdditionalText, additionalConfig.color)

    if f.MainText and f.StatusBar then
        f.MainText:ClearAllPoints()
        f.MainText:SetPoint(
            mainConfig.point or "CENTER",
            f.StatusBar,
            mainConfig.relativePoint or "CENTER",
            mainConfig.offsetX or 0,
            mainConfig.offsetY or 0
        )
    end

    if f.AdditionalText and f.StatusBar then
        f.AdditionalText:ClearAllPoints()
        f.AdditionalText:SetPoint(
            additionalConfig.point or "RIGHT",
            f.StatusBar,
            additionalConfig.relativePoint or "RIGHT",
            additionalConfig.offsetX or -6,
            additionalConfig.offsetY or 0
        )
    end
end

local function setText(barType, text)
    local f = getFrame(barType)
    if f and f.MainText then
        f.MainText:SetText(text or "")
    end
end

-- === PUBLIC API ===

function UI.ResourceBar.SetFrameTextForBar(barType, text)
    setText(barType, text)
end

function UI.ResourceBar.SetFrameLabelForBar(barType, current, max, format, powerType)
    local config = UI.ResourceBar.GetConfig and UI.ResourceBar.GetConfig(barType) or {}
    local textConfig = config.text or {
        main = { labelFormat = format },
        additional = { labelFormat = "none" },
    }
    if type(textConfig.main) ~= "table" then
        textConfig.main = { labelFormat = format }
    elseif format ~= nil then
        textConfig.main.labelFormat = format
    end
    if type(textConfig.additional) ~= "table" then
        textConfig.additional = { labelFormat = "none" }
    end
    setLabels(barType, current, max, powerType, textConfig)
end

function UI.ResourceBar.SetFrameLabelsForBar(barType, current, max, powerType, textConfig, absorbAmount)
    setLabels(barType, current, max, powerType, textConfig, absorbAmount)
end

function UI.ResourceBar.SetFrameText(text)
    UI.ResourceBar.SetFrameTextForBar("secondary", text)
end

function UI.ResourceBar.SetFrameLabel(current, max, format)
    UI.ResourceBar.SetFrameLabelForBar("secondary", current, max, format)
end

-- Expose applyTextAppearance for Frame.lua applyAppearance
UI.ResourceBar._applyTextAppearance = applyTextAppearance

KCDM.UI = UI
