local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local LibStub = rawget(_G, "LibStub")
local LibSharedMedia = LibStub and LibStub("LibSharedMedia-3.0", true)

function internal.FormatEntryLabel(entry, isDisabled)
    if type(entry) ~= "table" then
        return "|cff808080Invalid entry|r"
    end

    local Utils = KCDM.Utils
    local entryType = entry.type or "unknown"
    local entryID = entry.id or 0
    local unit = entry.unit

    local name
    local icon

    if entryType == "item" then
        name = Utils.GetItemInfo and Utils.GetItemInfo(entryID) or ""
        icon = Utils.GetItemIcon and Utils.GetItemIcon(entryID) or ""
    else
        name = Utils.GetSpellInfo and Utils.GetSpellInfo(entryID) or ""
        icon = Utils.GetSpellIcon and Utils.GetSpellIcon(entryID) or ""
    end

    if name == "" then
        name = string.format("%s #%d", entryType, entryID)
    end

    local iconStr = ""
    if icon ~= "" then
        iconStr = string.format("|T%s:14:14:0:0|t ", tostring(icon))
    end

    local typeTag
    if unit == "pet" then
        typeTag = "|cff9966ff[Pet]|r "
    elseif entryType == "item" then
        typeTag = "|cffffcc00[Item]|r "
    else
        typeTag = "|cff69ccf0[Spell]|r "
    end

    local label = iconStr .. typeTag .. name .. " |cff808080(#" .. tostring(entryID) .. ")|r"

    if isDisabled then
        return "|cff808080" .. label:gsub("|r", "|r|cff808080") .. "|r"
    end

    return label
end

function internal.BuildRemoveButton(order, width, confirmText, onRemove, disabled)
    return {
        type = "execute",
        name = "|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:14:14:0:0|t",
        order = order,
        width = width,
        disabled = disabled,
        func = function()
            onRemove()
            internal.RequestRefresh()
            internal.RefreshConfigUI()
        end,
        confirm = true,
        confirmText = confirmText,
    }
end

function internal.BuildGlobalConfigOption(key, name, default, extra)
    local result = {
        key = key,
        name = name,
        get = function()
            local config = internal.GetDB().config or {}
            return config[key] or default
        end,
        set = function(_, value)
            local db = internal.GetDB()
            db.config = db.config or {}
            db.config[key] = value
            internal.RequestRefresh()
        end,
    }
    if type(extra) == "table" then
        for k, v in pairs(extra) do
            result[k] = v
        end
    end
    return result
end

function internal.GetStatusBarTextureValues(storedValue)
    local solidLabel = internal.t("CONFIG_TEXTURE_SOLID")
    local values = {
        [solidLabel] = solidLabel,
    }
    local names = LibSharedMedia and LibSharedMedia:List("statusbar") or {}
    for _, name in ipairs(names) do
        values[name] = name
    end
    if type(storedValue) == "string" and storedValue ~= "" and values[storedValue] == nil then
        values[storedValue] = storedValue
    end
    return values
end

function internal.GetStatusBarTextureChoice(storedValue)
    if type(storedValue) == "string" and storedValue ~= "" then
        return storedValue
    end
    return internal.t("CONFIG_TEXTURE_SOLID")
end

Config._internal = internal
KCDM.Config = Config
