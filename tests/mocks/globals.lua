---@diagnostic disable: unused-local
local M = {}

local frame = require("tests.mocks.frame")

M._SecretNumberMeta = frame._SecretNumberMeta

local function noop()
    return nil
end

local function band2(a, b)
    a = math.floor(tonumber(a) or 0)
    b = math.floor(tonumber(b) or 0)

    local result = 0
    local bitValue = 1
    while a > 0 and b > 0 do
        local aBit = a % 2
        local bBit = b % 2
        if aBit == 1 and bBit == 1 then
            result = result + bitValue
        end
        a = math.floor(a / 2)
        b = math.floor(b / 2)
        bitValue = bitValue * 2
    end
    return result
end

local function band(...)
    local argc = select("#", ...)
    if argc == 0 then
        return 0
    end

    local value = select(1, ...)
    for i = 2, argc do
        value = band2(value, select(i, ...))
    end
    return value
end

function M.setup(state)
    local stateRef = state or {}
    stateRef.inventoryItems = stateRef.inventoryItems or {}

    _G.UIParent = frame.makeFrame("UIParent")
    _G.UIParent.firstTimeLoaded = false
    _G.UIParent.variablesLoaded = false
    _G.GameTooltip = frame.makeFrame("GameTooltip")

    _G.Enum = {}
    _G.Enum.SpellBookSpellBank = {
        Player = 0,
        Pet = 1,
    }
    _G.Enum.SpellBookItemType = {
        None = 0,
        Spell = 1,
        FutureSpell = 2,
        PetAction = 3,
        Flyout = 4,
    }
    _G.Enum.LuaCurveType = {
        Linear = 1,
        Step = 2,
    }

    _G.bit = {
        band = band,
    }

    _G.SlashCmdList = {}
    _G.C_EncodingUtil = {}

    rawset(_G, "UnitExists", function()
        return false
    end)

    rawset(_G, "UnitGetIncomingHeals", function()
        return stateRef.incomingHeals
    end)

    rawset(_G, "UnitGetTotalAbsorbs", function()
        return stateRef.totalAbsorbs
    end)

    rawset(_G, "UnitGetTotalHealAbsorbs", function()
        return stateRef.totalHealAbsorbs
    end)

    _G.UnitClass = function()
        return "Warrior", "WARRIOR", 1
    end

    _G.GetNumSpecializationsForClassID = function()
        return 0
    end

    rawset(_G, "GetSpecialization", function()
        return nil
    end)

    _G.GetSpecializationInfo = function()
        return nil
    end

    _G.GetSpecializationInfoForClassID = function()
        return nil
    end

    _G.GetInventoryItemID = function(unit, slotID)
        if unit ~= "player" then
            return nil
        end

        return stateRef.inventoryItems[slotID]
    end

    _G.CooldownFrame_Set = noop
    _G.CooldownFrame_Clear = noop

    _G.CreateColor = function(r, g, b, a)
        return {
            r = r,
            g = g,
            b = b,
            a = a,
            GetRGBA = function(self)
                return self.r, self.g, self.b, self.a
            end,
        }
    end

    _G.C_CurveUtil = {
        CreateColorCurve = function()
            local points = {}
            local curveType = _G.Enum.LuaCurveType.Linear

            local function sortPoints()
                table.sort(points, function(left, right)
                    return left.x < right.x
                end)
            end

            local function lerp(a, b, t)
                return a + ((b - a) * t)
            end

            return {
                SetType = function(self, newType)
                    curveType = newType
                end,
                AddPoint = function(self, x, y)
                    points[#points + 1] = { x = x, y = y }
                    sortPoints()
                end,
                Evaluate = function(self, x)
                    if #points == 0 then
                        return nil
                    end

                    if x <= points[1].x then
                        return points[1].y
                    end

                    local previous = points[1]
                    for index = 2, #points do
                        local current = points[index]
                        if x <= current.x then
                            if curveType == _G.Enum.LuaCurveType.Step or current.x == previous.x then
                                return previous.y
                            end

                            local percent = (x - previous.x) / (current.x - previous.x)
                            return _G.CreateColor(
                                lerp(previous.y.r, current.y.r, percent),
                                lerp(previous.y.g, current.y.g, percent),
                                lerp(previous.y.b, current.y.b, percent),
                                lerp(previous.y.a or 1, current.y.a or 1, percent)
                            )
                        end
                        previous = current
                    end

                    return points[#points].y
                end,
            }
        end,
        CreateCurve = function()
            local points = {}
            local curveType = _G.Enum.LuaCurveType.Linear

            local function sortPoints()
                table.sort(points, function(left, right)
                    return left.x < right.x
                end)
            end

            return {
                SetType = function(self, newType)
                    curveType = newType
                end,
                AddPoint = function(self, x, y)
                    points[#points + 1] = { x = x, y = y }
                    sortPoints()
                end,
                Evaluate = function(self, x)
                    if #points == 0 then
                        return 0
                    end
                    if x <= points[1].x then
                        return points[1].y
                    end

                    local previous = points[1]
                    for index = 2, #points do
                        local current = points[index]
                        if x <= current.x then
                            if curveType == _G.Enum.LuaCurveType.Step or current.x == previous.x then
                                return previous.y
                            end
                            local percent = (x - previous.x) / (current.x - previous.x)
                            return previous.y + ((current.y - previous.y) * percent)
                        end
                        previous = current
                    end

                    return points[#points].y
                end,
            }
        end,
    }

    -- Unwrap SecretNumber wrappers for abbreviation logic. 12.0 contract:
    -- AbbreviateNumbers / AbbreviateLargeNumbers are SecretArguments-safe — they
    -- accept secrets and return abbreviated strings. Mock mirrors that by
    -- reading the underlying scalar from the SecretNumber wrapper.
    local function unwrapSecret(value)
        if type(value) == "table" and type(getmetatable(value)) == "table"
            and getmetatable(value).__index == M._SecretNumberMeta then
            return value._value
        end
        return value
    end

    -- Live WoW AbbreviateNumbers: abbreviates at 1k/1M thresholds (e.g. "500.0k", "1.5m").
    _G.AbbreviateNumbers = function(value)
        value = unwrapSecret(value)
        if type(value) ~= "number" then return tostring(value) end
        if value >= 1000000 then
            return string.format("%.1fm", value / 1000000)
        elseif value >= 1000 then
            return string.format("%.1fk", value / 1000)
        end
        return tostring(value)
    end

    _G.AbbreviateLargeNumbers = function(value)
        value = unwrapSecret(value)
        if type(value) ~= "number" then return tostring(value) end
        if value >= 1000000 then
            return string.format("%.1fM", value / 1000000)
        elseif value >= 1000 then
            return string.format("%.0fk", value / 1000)
        end
        return tostring(value)
    end

    _G.NegateIf = function(value, condition)
        if condition then
            return -value
        end
        return value
    end

    _G.C_StringUtil = {
        TruncateWhenZero = function(value)
            if value == 0 then
                return ""
            end
            return tostring(value)
        end,
        WrapString = function(infix, prefix, suffix)
            if infix == nil or infix == "" then
                return ""
            end
            return (prefix or "") .. tostring(infix) .. (suffix or "")
        end,
    }

    _G.FormattingUtil = {
        FormatPercentage = function(value)
            return string.format("%.1f%%", value)
        end,
    }

    _G.CurveConstants = {
        ScaleTo100 = 1,
    }

    -- Secrets on by default. 12.0+ contract: combat-restricted APIs return
    -- opaque wrappers; production must handle them everywhere, not just in
    -- "combat" branches. Tests mirror that.
    _G._issecretvalueEnabled = true
    _G.issecretvalue = function(value)
        return type(value) == "table" and type(getmetatable(value)) == "table"
            and getmetatable(value).__index == M._SecretNumberMeta
    end

    -- C_UnitAuras mock — comprehensive for AuraCache
    _G.C_UnitAuras = {
        GetAuraDataByIndex = function() return nil end,
        GetAuraDataByAuraInstanceID = function() return nil end,
        GetPlayerAuraBySpellID = function() return nil end,
        GetUnitAuraBySpellID = function() return nil end,
        GetAuraDuration = function() return nil end,
        IsAuraFilteredOutByInstanceID = function() return true end,
        -- 12.0+ secret-safe stack display. Mock resolves via AuraCache so
        -- tests asserting stack text on secret-applications records work.
        -- Returns "" below minCount, stack string otherwise.
        GetAuraApplicationDisplayCount = function(unit, auraInstanceID, minCount, maxCount)
            local AuraCache = _G.KCDM and _G.KCDM.AuraCache
            if type(AuraCache) ~= "table" or type(AuraCache.GetUnitData) ~= "function" then
                return ""
            end
            local unitData = AuraCache.GetUnitData(unit)
            if type(unitData) ~= "table" or type(unitData.instances) ~= "table" then
                return ""
            end
            local record = unitData.instances[auraInstanceID]
            if type(record) ~= "table" then
                return ""
            end
            local apps = record.applications
            if apps == nil then return "" end
            -- Unwrap SecretNumber wrappers so the mock can reason about value.
            if type(apps) == "table" and type(getmetatable(apps)) == "table"
                and getmetatable(apps).__index == M._SecretNumberMeta then
                apps = apps._value
            end
            if type(apps) ~= "number" then return "" end
            if apps < (minCount or 1) then return "" end
            if apps > (maxCount or 999) then apps = maxCount or 999 end
            return tostring(apps)
        end,
    }

    -- C_NamePlate mock — for target → nameplate resolution
    _G.C_NamePlate = {
        GetNamePlateForUnit = function() return nil end,
    }

    -- AuraUtil mock — kept minimal, AuraCache uses GetAuraDataByIndex directly
    _G.AuraUtil = { ForEachAura = function() end }

    -- Resource bar unit mocks
    _G.UnitHealth = function(unit)
        return stateRef.unitHealth or 0
    end

    _G.UnitHealthMissing = function(unit)
        return stateRef.unitHealthMissing or 0
    end

    _G.UnitPowerMissing = function(unit, powerType)
        return stateRef.unitPowerMissing or 0
    end

    -- UnitGUID mock
    _G.unitGuids = {}
    _G.UnitGUID = function(unit)
        return _G.unitGuids[unit]
    end
end

function M.reset(state)
    M.setup(state)
end

return M
