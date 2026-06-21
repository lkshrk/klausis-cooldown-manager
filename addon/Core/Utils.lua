local Utils = KCDM.Module("Utils")
local Secret = KCDM.Secret

function Utils.GetSpellInfo(spellID)
    local api = KCDM.ApiService
    if not api then return nil end
    return api.GetSpellName(spellID)
end

function Utils.GetItemInfo(itemID)
    local api = KCDM.ApiService
    if not api then return nil end
    return api.GetItemNameByID(itemID)
end

function Utils.GetSpellIcon(spellID)
    local api = KCDM.ApiService
    if not api then return nil end
    if api.GetOriginalSpellTexture then
        return api.GetOriginalSpellTexture(spellID)
    end
    return api.GetSpellTexture(spellID)
end

function Utils.GetItemIcon(itemID)
    local api = KCDM.ApiService
    if not api then return nil end
    return api.GetItemIconByID(itemID)
end

function Utils.IsPositiveInteger(value)
    if type(value) ~= "number" then return false end
    if Secret.Is(value) then return false end
    return value > 0 and value % 1 == 0
end

function Utils.NormalizeUnit(unit)
    if unit == "pet" then
        return "pet"
    end
    return "player"
end

function Utils.Trim(value)
    return tostring(value or ""):gsub("^%s*(.-)%s*$", "%1")
end

function Utils.ShallowCopy(source)
    if type(source) ~= "table" then
        return {}
    end
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

function Utils.NormalizeGroupName(name, fallbackIndex)
    if type(name) ~= "string" then
        name = (name == nil) and "" or tostring(name)
    end
    name = Utils.Trim(name)
    if name == "" then
        local index = tonumber(fallbackIndex) or 1
        name = "Group" .. tostring(index)
    end
    return name
end

function Utils.t(key, fallback)
    local L = KCDM.L
    if type(L) == "table" then
        local value = L[key]
        if value ~= nil and value ~= "" then
            return value
        end
    end
    return fallback or key
end

function Utils.ShowFeedback(message, isError)
    local printFn = _G.print
    if type(printFn) == "function" then
        local prefix = isError and ("|cffff0000" .. Utils.t("ERROR_PREFIX", "KCDM Error:") .. "|r")
            or ("|cff00ff00" .. Utils.t("APP_NAME", "KCDM") .. ":|r")
        printFn(prefix .. " " .. tostring(message))
    end
end

local function resolveRelativeName(relativeTo)
    return type(relativeTo) == "table"
        and type(relativeTo.GetName) == "function"
        and relativeTo:GetName()
        or nil
end

function Utils.GetFramePoint(frame)
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then
        return
    end

    local point, relativeTo, relativePoint, x, y
    if type(frame.GetNumPoints) == "function" then
        local numPoints = frame:GetNumPoints() or 0
        if numPoints > 0 then
            point, relativeTo, relativePoint, x, y = frame:GetPoint(numPoints)
        end
    end

    if not point then
        point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    end

    return point, relativeTo, relativePoint, x, y
end

function Utils.BuildAnchorFromPoint(point, relativeTo, relativePoint, x, y, existingAnchor)
    if not point then
        return
    end

    local anchor = Utils.ShallowCopy(existingAnchor)
    local relativeName = resolveRelativeName(relativeTo)

    anchor.point = point
    anchor.relativeTo = relativeName or "UIParent"
    anchor.parentKey = (relativeName == "UIParent" or not relativeName)
        and "SCREEN_CENTER"
        or ("FRAME:" .. relativeName)
    anchor.relativePoint = relativePoint or point
    anchor.offsetX = x or 0
    anchor.offsetY = y or 0

    return anchor
end

function Utils.SetupDraggableFrame(frame, options)
    if type(frame) ~= "table" then
        return false
    end

    local opts = type(options) == "table" and options or {}
    frame._kcdmDragOptions = opts
    frame._kcdmDragStateKey = type(opts.dragStateKey) == "string" and opts.dragStateKey or "_kcdmDragging"

    if type(frame.SetMovable) == "function" then
        frame:SetMovable(true)
    end
    if type(frame.SetClampedToScreen) == "function" then
        frame:SetClampedToScreen(true)
    end

    frame:SetScript("OnDragStart", function(self)
        Utils.StartFrameDrag(self)
    end)
    frame:SetScript("OnDragStop", function(self)
        Utils.StopFrameDrag(self)
    end)
    frame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            Utils.StartFrameDrag(self)
        end
    end)
    frame:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            Utils.StopFrameDrag(self)
        end
    end)
    frame:SetScript("OnHide", function(self)
        Utils.StopFrameDrag(self)
    end)

    return true
end

function Utils.StartFrameDrag(frame)
    local opts = type(frame) == "table" and frame._kcdmDragOptions or nil
    if type(opts) ~= "table" then
        return false
    end

    local dragStateKey = frame._kcdmDragStateKey or "_kcdmDragging"

    if frame[dragStateKey] then
        return true
    end

    local visibility = KCDM.Visibility
    if type(visibility) == "table"
        and type(visibility.InCombatLockdown) == "function"
        and visibility.InCombatLockdown()
    then
        return false
    end

    local isEnabled = true
    if type(opts.isEnabled) == "function" then
        isEnabled = opts.isEnabled(frame) == true
    elseif type(opts.isEnabled) == "boolean" then
        isEnabled = opts.isEnabled
    end
    if not isEnabled then
        return false
    end

    local isLocked = false
    if type(opts.isLocked) == "function" then
        isLocked = opts.isLocked(frame) == true
    elseif type(opts.isLocked) == "boolean" then
        isLocked = opts.isLocked
    end
    if isLocked then
        return false
    end

    frame[dragStateKey] = true

    if type(opts.onDragStart) == "function" then
        opts.onDragStart(frame)
    end

    if type(frame.StartMoving) == "function" then
        frame:StartMoving()
    end

    return true
end

function Utils.StopFrameDrag(frame)
    local opts = type(frame) == "table" and frame._kcdmDragOptions or nil
    if type(opts) ~= "table" then
        return false
    end

    local dragStateKey = frame._kcdmDragStateKey or "_kcdmDragging"
    if not frame[dragStateKey] then
        return false
    end

    if type(frame.StopMovingOrSizing) == "function" then
        frame:StopMovingOrSizing()
    end

    frame[dragStateKey] = nil

    local point, relativeTo, relativePoint, x, y = Utils.GetFramePoint(frame)
    if point and type(opts.onDragStop) == "function" then
        opts.onDragStop(frame, point, relativeTo, relativePoint, x, y)
    end

    return true
end

function Utils.SyncDraggableFrameMouseState(frame, enabled)
    if type(frame) ~= "table" or type(frame.EnableMouse) ~= "function" then
        return false
    end

    local shouldEnable = enabled == true
    frame:EnableMouse(shouldEnable)

    if not shouldEnable then
        Utils.StopFrameDrag(frame)
    end

    return shouldEnable
end

local BUILTIN_FONT = "Fonts\\FRIZQT__.TTF"
local BUILTIN_TEXTURE = "Interface\\Buttons\\WHITE8x8"

local function getLSM()
    local stub = rawget(_G, "LibStub")
    if not stub then return end
    local ok, lsm = pcall(stub, stub, "LibSharedMedia-3.0", true)
    if ok and lsm then return lsm end
end

local function looksLikePath(value)
    return value:find("\\") ~= nil or value:find("/") ~= nil
end

function Utils.ResolveFontPath(value)
    if type(value) ~= "string" or value == "" then
        return BUILTIN_FONT
    end
    local lsm = getLSM()
    if lsm then
        if lsm:IsValid("font", value) then
            local fetched = lsm:Fetch("font", value, true)
            if type(fetched) == "string" and fetched ~= "" then
                return fetched
            end
        end
    end
    if looksLikePath(value) then
        return value
    end
    return BUILTIN_FONT
end

function Utils.ResolveTexturePath(textureName)
    if type(textureName) ~= "string" or textureName == "" then
        return BUILTIN_TEXTURE
    end
    local lsm = getLSM()
    if lsm then
        local ok, path = pcall(lsm.Fetch, lsm, "statusbar", textureName, true)
        if ok and type(path) == "string" and path ~= "" then
            return path
        end
    end
    return BUILTIN_TEXTURE
end

function Utils.SafeSetFont(fontString, fontFace, fontSize, fontFlags)
    if type(fontString) ~= "table" or type(fontString.SetFont) ~= "function" then
        return false
    end
    local face = Utils.ResolveFontPath(fontFace)
    local size = type(fontSize) == "number" and fontSize > 0 and fontSize or 12
    local flags = type(fontFlags) == "string" and fontFlags or "OUTLINE"
    local ok, result = pcall(fontString.SetFont, fontString, face, size, flags)
    if not ok or result == false then
        pcall(fontString.SetFont, fontString, BUILTIN_FONT, size, flags)
    end
    return true
end

Utils.BUILTIN_FONT = BUILTIN_FONT
Utils.BUILTIN_TEXTURE = BUILTIN_TEXTURE

KCDM.Utils = Utils
