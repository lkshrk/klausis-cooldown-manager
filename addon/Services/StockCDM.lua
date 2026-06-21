-- luacheck: globals StaticPopupDialogs ReloadUI StaticPopup_Show
local _, KCDM = ...
KCDM = KCDM or _G.KCDM

local StockCDM = KCDM.StockCDM or {}

local SAVE_FIELD_ID_VERSION = 1
local SAVE_FIELD_ID_ACTIVE_LAYOUT_NAMES = 2
local SAVE_FIELD_ID_LAYOUTS = 3
local SAVE_FIELD_ID_LAYOUT_ID_DATA = 4
local LAYOUT_FIELD_COOLDOWN_ORDER = 1
local LAYOUT_FIELD_CATEGORY_OVERRIDES = 2
local LAYOUT_FIELD_ALERT_OVERRIDES = 3

local LAYOUT_NAME_PREFIX = "KCDM"

local function makeClassAndSpecTag(classID, specIndex)
    return classID * 10 + specIndex
end

local function decodeLayoutData(serializedData)
    local encodingUtil = rawget(_G, "C_EncodingUtil")
    local enumRoot = rawget(_G, "Enum")
    if not encodingUtil or not enumRoot then
        return nil, "Missing required APIs"
    end

    local delimiterIndex = string.find(serializedData, "|", 1, true)
    local dataPayload = delimiterIndex and string.sub(serializedData, delimiterIndex + 1) or serializedData

    local okDecoded, decoded = pcall(encodingUtil.DecodeBase64, dataPayload)
    if not okDecoded or type(decoded) ~= "string" then
        return nil, "Failed to decode layout data"
    end

    local compressionMethodEnum = enumRoot.CompressionMethod
    if type(compressionMethodEnum) ~= "table" then
        return nil, "Missing compression enum"
    end

    local okDecompressed, decompressed = pcall(encodingUtil.DecompressString, decoded, compressionMethodEnum.Deflate)
    if not okDecompressed or type(decompressed) ~= "string" then
        return nil, "Failed to decompress layout data"
    end

    local okData, dataTable = pcall(encodingUtil.DeserializeCBOR, decompressed)
    if not okData or type(dataTable) ~= "table" then
        return nil, "Failed to deserialize layout data"
    end

    return dataTable
end

local function encodeLayoutData(dataTable)
    local encodingUtil = rawget(_G, "C_EncodingUtil")
    local enumRoot = rawget(_G, "Enum")
    if not encodingUtil or not enumRoot then
        return nil, "Missing required APIs"
    end

    local compressionMethodEnum = enumRoot.CompressionMethod
    if type(compressionMethodEnum) ~= "table" then
        return nil, "Missing compression enum"
    end

    local okSerialized, serialized = pcall(encodingUtil.SerializeCBOR, dataTable)
    if not okSerialized or type(serialized) ~= "string" then
        return nil, "Failed to serialize layout data"
    end

    local okCompressed, compressed = pcall(encodingUtil.CompressString, serialized, compressionMethodEnum.Deflate)
    if not okCompressed or type(compressed) ~= "string" then
        return nil, "Failed to compress layout data"
    end

    local okEncoded, encoded = pcall(encodingUtil.EncodeBase64, compressed)
    if not okEncoded or type(encoded) ~= "string" then
        return nil, "Failed to encode layout data"
    end

    return "1|" .. encoded
end

local function getAllTrackableCooldowns()
    local cdmApi = rawget(_G, "C_CooldownViewer")
    local enumRoot = rawget(_G, "Enum")
    if not cdmApi or not enumRoot then
        return nil, "CDM API not available"
    end

    local categoryEnum = enumRoot.CooldownViewerCategory
    if type(categoryEnum) ~= "table" then
        return nil, "Missing category enum"
    end

    local byCategory = {
        [categoryEnum.Essential] = {},
        [categoryEnum.Utility] = {},
        [categoryEnum.TrackedBuff] = {},
        [categoryEnum.TrackedBar] = {},
    }

    local getCategorySet = cdmApi.GetCooldownViewerCategorySet
    if type(getCategorySet) ~= "function" then
        return nil, "GetCooldownViewerCategorySet not available"
    end

    for category, _ in pairs(byCategory) do
        if type(category) == "number" and category >= 0 then
            local ok, cdIDs = pcall(getCategorySet, category, true)
            if ok and type(cdIDs) == "table" then
                for _, cdID in ipairs(cdIDs) do
                    if type(cdID) == "number" then
                        table.insert(byCategory[category], cdID)
                    end
                end
            end
        end
    end

    return byCategory
end

local function findMaxLayoutID(layoutsBySpecTag)
    local maxID = 0
    if type(layoutsBySpecTag) ~= "table" then
        return maxID
    end
    for _, layouts in pairs(layoutsBySpecTag) do
        if type(layouts) == "table" then
            for layoutID in pairs(layouts) do
                if type(layoutID) == "number" and layoutID > maxID then
                    maxID = layoutID
                end
            end
        end
    end
    return maxID
end

local function removeLayoutsByNameForSpec(data, namePrefix, targetSpecTag)
    local layoutNames = data[SAVE_FIELD_ID_LAYOUT_ID_DATA]
    local layouts = data[SAVE_FIELD_ID_LAYOUTS]
    local activeLayouts = data[SAVE_FIELD_ID_ACTIVE_LAYOUT_NAMES]

    if type(layoutNames) ~= "table" then
        return
    end

    local toRemove = {}
    for layoutID, layoutName in pairs(layoutNames) do
        if type(layoutName) == "string" and string.sub(layoutName, 1, #namePrefix) == namePrefix then
            toRemove[layoutID] = true
        end
    end

    for layoutID in pairs(toRemove) do
        local specLayouts = layouts[targetSpecTag]
        if type(specLayouts) == "table" and specLayouts[layoutID] then
            specLayouts[layoutID] = nil
            layoutNames[layoutID] = nil

            if activeLayouts[targetSpecTag] == layoutID then
                activeLayouts[targetSpecTag] = nil
            end
        end
    end
end


function StockCDM.HasKCDMLayout()
    local cdmApi = rawget(_G, "C_CooldownViewer")
    if type(cdmApi) ~= "table" or type(cdmApi.GetLayoutData) ~= "function" then
        return false
    end

    local okData, dataStr = pcall(cdmApi.GetLayoutData)
    if not okData or type(dataStr) ~= "string" or dataStr == "" then
        return false
    end

    local data = decodeLayoutData(dataStr)
    if not data then
        return false
    end

    local layoutNames = data[SAVE_FIELD_ID_LAYOUT_ID_DATA]
    if type(layoutNames) ~= "table" then
        return false
    end

    -- Build the exact layout name for the current spec
    local unitClass = rawget(_G, "UnitClass")
    local getSpecialization = rawget(_G, "GetSpecialization")
    local getSpecInfo = rawget(_G, "GetSpecializationInfo")
    if type(unitClass) ~= "function" then return false end

    local okClass, _, _, classID = pcall(unitClass, "player")
    if not okClass or type(classID) ~= "number" then return false end

    local specIndex = type(getSpecialization) == "function" and getSpecialization() or 1
    local _, specName
    if type(getSpecInfo) == "function" then
        _, specName = getSpecInfo(specIndex)
    end

    local magicValues = KCDM.MagicValues
    local specAbbr = magicValues and magicValues.GetSpecAbbreviation and magicValues.GetSpecAbbreviation(specName)
        or specName
        or (KCDM.L and KCDM.L.CONFIG_SPEC_FALLBACK)

    local expectedName = LAYOUT_NAME_PREFIX .. " (" .. specAbbr .. ")"

    for _, name in pairs(layoutNames) do
        if name == expectedName then
            return true
        end
    end

    return false
end

function StockCDM.CreateMaxTrackingLayout()
    local Debug = KCDM.Debug
    local isDebugEnabled = Debug and Debug.isEnabled

    local GENERIC_ERROR = "Failed to create Aura Helper layout. Please try again or check debug mode for details."

    local function outputError(detailedMsg)
        if isDebugEnabled then
            print("|cff00ff00[KCDM]|r Error: " .. tostring(detailedMsg))
        else
            print("|cff00ff00[KCDM]|r " .. GENERIC_ERROR)
        end
    end

    local cdmApi = rawget(_G, "C_CooldownViewer")
    if type(cdmApi) ~= "table" then
        outputError("C_CooldownViewer not available")
        return false
    end

    local getLayoutData = cdmApi.GetLayoutData
    local setLayoutData = cdmApi.SetLayoutData
    if type(getLayoutData) ~= "function" or type(setLayoutData) ~= "function" then
        outputError("Layout data API not available")
        return false
    end

    local okCurrent, currentDataStr = pcall(getLayoutData)
    if not okCurrent then
        outputError("Could not get current layout data")
        return false
    end

    -- Empty string / nil = user has no layouts yet. Start from an empty structure
    -- instead of failing — this is the first-run path.
    local data
    if type(currentDataStr) == "string" and currentDataStr ~= "" then
        local decoded, err = decodeLayoutData(currentDataStr)
        if not decoded then
            outputError(err)
            return false
        end
        data = decoded
    else
        data = {}
    end

    data[SAVE_FIELD_ID_VERSION] = data[SAVE_FIELD_ID_VERSION] or 4
    data[SAVE_FIELD_ID_LAYOUTS] = data[SAVE_FIELD_ID_LAYOUTS] or {}
    data[SAVE_FIELD_ID_LAYOUT_ID_DATA] = data[SAVE_FIELD_ID_LAYOUT_ID_DATA] or {}
    data[SAVE_FIELD_ID_ACTIVE_LAYOUT_NAMES] = data[SAVE_FIELD_ID_ACTIVE_LAYOUT_NAMES] or {}

    local cdsByCategory, cdErr = getAllTrackableCooldowns()
    if not cdsByCategory then
        outputError(cdErr)
        return false
    end

    local cooldownOrder = {}
    local categoryOverrides = {}

    local enumRoot = rawget(_G, "Enum")
    local categoryEnum = enumRoot and enumRoot.CooldownViewerCategory
    local essentialCooldowns = {}
    local buffCooldowns = {}

    if type(categoryEnum) == "table" then
        for _, cdID in ipairs(cdsByCategory[categoryEnum.Essential] or {}) do
            table.insert(essentialCooldowns, cdID)
            table.insert(cooldownOrder, cdID)
        end
        for _, cdID in ipairs(cdsByCategory[categoryEnum.Utility] or {}) do
            table.insert(essentialCooldowns, cdID)
            table.insert(cooldownOrder, cdID)
        end

        for _, cdID in ipairs(cdsByCategory[categoryEnum.TrackedBuff] or {}) do
            table.insert(buffCooldowns, cdID)
            table.insert(cooldownOrder, cdID)
        end
        for _, cdID in ipairs(cdsByCategory[categoryEnum.TrackedBar] or {}) do
            table.insert(buffCooldowns, cdID)
            table.insert(cooldownOrder, cdID)
        end

        categoryOverrides[categoryEnum.Essential] = essentialCooldowns
        categoryOverrides[categoryEnum.TrackedBuff] = buffCooldowns
        categoryOverrides[categoryEnum.Utility] = {}
        categoryOverrides[categoryEnum.TrackedBar] = {}
    end

    if #cooldownOrder == 0 then
        outputError("No cooldowns found to track")
        return false
    end

    local unitClass = rawget(_G, "UnitClass")
    local getNumSpecs = rawget(_G, "GetNumSpecializations")

    if type(unitClass) ~= "function" or type(getNumSpecs) ~= "function" then
        outputError("Cannot get class information")
        return false
    end

    local okClass, _, _, classID = pcall(unitClass, "player")
    local okNumSpecs, numSpecs = pcall(getNumSpecs)

    if not okClass or not okNumSpecs or type(classID) ~= "number" or type(numSpecs) ~= "number" then
        outputError("Invalid class/spec information")
        return false
    end

    local getSpecialization = rawget(_G, "GetSpecialization")
    local getSpecInfo = rawget(_G, "GetSpecializationInfo")
    local specIndex = type(getSpecialization) == "function" and getSpecialization() or 1
    local _, specName
    if type(getSpecInfo) == "function" then
        _, specName = getSpecInfo(specIndex)
    end

    local magicValues = KCDM.MagicValues
    local specAbbr = magicValues and magicValues.GetSpecAbbreviation and magicValues.GetSpecAbbreviation(specName)
        or specName
        or (KCDM.L and KCDM.L.CONFIG_SPEC_FALLBACK)

    local specTag = makeClassAndSpecTag(classID, specIndex)

    removeLayoutsByNameForSpec(data, LAYOUT_NAME_PREFIX, specTag)

    local layoutID = findMaxLayoutID(data[SAVE_FIELD_ID_LAYOUTS]) + 1
    local layoutName = LAYOUT_NAME_PREFIX .. " (" .. specAbbr .. ")"

    data[SAVE_FIELD_ID_LAYOUTS][specTag] = data[SAVE_FIELD_ID_LAYOUTS][specTag] or {}
    data[SAVE_FIELD_ID_LAYOUTS][specTag][layoutID] = {
        [LAYOUT_FIELD_COOLDOWN_ORDER] = cooldownOrder,
        [LAYOUT_FIELD_CATEGORY_OVERRIDES] = categoryOverrides,
        [LAYOUT_FIELD_ALERT_OVERRIDES] = {},
    }
    data[SAVE_FIELD_ID_ACTIVE_LAYOUT_NAMES][specTag] = layoutID
    data[SAVE_FIELD_ID_LAYOUT_ID_DATA][layoutID] = layoutName

    local encoded, encErr = encodeLayoutData(data)
    if not encoded then
        outputError(encErr)
        return false
    end

    local okSet, setErr = pcall(setLayoutData, encoded)
    if not okSet then
        outputError(setErr)
        return false
    end

    local essentialCount = #essentialCooldowns
    local buffCount = #buffCooldowns
    local totalCount = essentialCount + buffCount

    print("|cff00ff00[KCDM]|r Created '" .. layoutName .. "' layout with " .. totalCount .. " cooldowns:")
    print("  Spells: " .. essentialCount .. ", Buffs: " .. buffCount)

    C_Timer.After(0.5, function()
        StaticPopupDialogs["KCDM_RELOAD"] = {
            text = KCDM.L and KCDM.L.CONFIG_RELOAD_POPUP_TEXT,
            button1 = KCDM.L and KCDM.L.CONFIG_RELOAD_BTN,
            button2 = KCDM.L and KCDM.L.CONFIG_RELOAD_LATER_BTN,
            OnAccept = function()
                ReloadUI()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
        local popup = StaticPopup_Show("KCDM_RELOAD")
        if popup then
            popup:SetFrameStrata("TOOLTIP")
        end
    end)

    return true
end

function StockCDM.PromptCreateLayout()
    local popupDialogs = rawget(_G, "StaticPopupDialogs")
    local showPopup = rawget(_G, "StaticPopup_Show")
    if type(popupDialogs) ~= "table" or type(showPopup) ~= "function" then
        return
    end

    popupDialogs["KCDM_IMPORT_CONFIRM"] = {
        text = KCDM.L and KCDM.L.CONFIG_IMPORT_AURA_HELPER_CONFIRM,
        button1 = KCDM.L and KCDM.L.CONFIG_YES,
        button2 = KCDM.L and KCDM.L.CONFIG_NO,
        OnAccept = function()
            StockCDM.CreateMaxTrackingLayout()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    local popup = showPopup("KCDM_IMPORT_CONFIRM")
    if type(popup) == "table" and type(popup.SetFrameStrata) == "function" then
        popup:SetFrameStrata("TOOLTIP")
    end
end

function StockCDM.CheckAuraHelperLayout()
    if not StockCDM.HasKCDMLayout() then
        StockCDM.PromptCreateLayout()
    end
end

KCDM.StockCDM = StockCDM

