local _, KCDM = ...
KCDM = KCDM or _G.KCDM

local createFrame = rawget(_G, "CreateFrame")
local frame = createFrame("Frame")
KCDM._eventFrame = frame

local STOCK_CDM_FRAME_NAMES = {
    "EssentialCooldownViewer",
    "UtilityCooldownViewer",
    "BuffIconCooldownViewer",
    "BuffBarCooldownViewer",
    "CooldownViewerFrame",
    "CooldownViewer",
}

local function positionStockCDMFramesOffScreen()
    for _, frameName in ipairs(STOCK_CDM_FRAME_NAMES) do
        local stockFrame = rawget(_G, frameName)
        if type(stockFrame) == "table" then
            if type(stockFrame.ClearAllPoints) == "function" then
                pcall(stockFrame.ClearAllPoints, stockFrame)
            end
            if type(stockFrame.SetPoint) == "function" then
                pcall(stockFrame.SetPoint, stockFrame, "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 10000, -10000)
            end
            if type(stockFrame.SetScale) == "function" then
                pcall(stockFrame.SetScale, stockFrame, 0.001)
            end
            if type(stockFrame.SetAlpha) == "function" then
                pcall(stockFrame.SetAlpha, stockFrame, 0)
            end
            if type(stockFrame.SetFrameStrata) == "function" then
                pcall(stockFrame.SetFrameStrata, stockFrame, "BACKGROUND")
            end
            if type(stockFrame.SetFrameLevel) == "function" then
                pcall(stockFrame.SetFrameLevel, stockFrame, 0)
            end
            if type(stockFrame.Show) == "function" then
                pcall(stockFrame.Show, stockFrame)
            end
        end
    end
end

local function setStockCooldownViewerEnabled(enabled)
    local enable = enabled == true
    local cdmApi = rawget(_G, "C_CooldownViewer")
    if type(cdmApi) == "table" and type(cdmApi.SetEnabled) == "function" then
        pcall(cdmApi.SetEnabled, enable)
    end

    local cvarValue = enable and "1" or "0"
    local cvarApi = rawget(_G, "C_CVar")
    if type(cvarApi) == "table" and type(cvarApi.SetCVar) == "function" then
        pcall(cvarApi.SetCVar, "cooldownViewerEnabled", cvarValue)
    else
        local setCVar = rawget(_G, "SetCVar")
        if type(setCVar) == "function" then
            pcall(setCVar, "cooldownViewerEnabled", cvarValue)
        end
    end
end

KCDM.SetStockCooldownViewerEnabled = setStockCooldownViewerEnabled

local function positionAndShowCDM()
    positionStockCDMFramesOffScreen()
    if KCDM.AuraService and KCDM.AuraService.ShowAllCDMFrames then
        KCDM.AuraService.ShowAllCDMFrames()
    end
end

local function enableAndPositionStockCDM()
    setStockCooldownViewerEnabled(true)

    C_Timer.After(0.5, positionAndShowCDM)
    C_Timer.After(2.5, positionAndShowCDM)
end

local function onPlayerLogin(loginFrame)
    local profile = KCDM.DB.Init()

    KCDM.Profile.ValidateProfile(profile)

    enableAndPositionStockCDM()
    KCDM.DataStore.PopulateFromDB()
    if KCDM.AuraCache then
        KCDM.AuraCache.Clear()
    end
    -- CDMBridge hooks must be installed AFTER enableAndPositionStockCDM ensures
    -- CDM viewers exist. The hooks survive combat lockdown (hooksecurefunc is safe).
    if KCDM.CDMBridge then
        if type(KCDM.CDMBridge.Init) == "function" then
            local cdmOk, cdmErr = pcall(KCDM.CDMBridge.Init)
            if not cdmOk and KCDM.Error then
                KCDM.Error.LogError("CDMBridge.Init", tostring(cdmErr))
            end
        end
        -- Populate hasAura/selfAura info from CDM configuration (non-secret).
        if type(KCDM.CDMBridge.PopulateAuraInfo) == "function" then
            pcall(KCDM.CDMBridge.PopulateAuraInfo)
        end
    end
    -- Auto-classify displayMode now that CDMBridge has CDM data. Runtime-only.
    if KCDM.DataStore and type(KCDM.DataStore.ClassifyAllEntries) == "function" then
        KCDM.DataStore.ClassifyAllEntries()
    end
    if KCDM.AuraMapping then
        if type(KCDM.AuraMapping.PopulateFromDB) == "function" then
            KCDM.AuraMapping.PopulateFromDB()
        end
        if type(KCDM.AuraMapping.ValidateOnLogin) == "function" then
            KCDM.AuraMapping.ValidateOnLogin()
        end
    end
    if type(KCDM.SpecFilter) == "table" and type(KCDM.SpecFilter.RebuildCache) == "function" then
        KCDM.SpecFilter.RebuildCache()
    end
    local spellIndex = KCDM.SpellIndex:Instance()
    spellIndex.ScanAll(spellIndex)
    KCDM.Events.RegisterRuntimeEvents(loginFrame)
    KCDM.Events.UpdateAllEntries()
    KCDM.Events.StartPeriodicTrackingUpdates()
    KCDM.UI.Init()
    KCDM.Slash.Init()
    local ok, err = pcall(KCDM.Config.Init)
    if not ok then
        KCDM.Error.LogError("config_init", tostring(err))
    end
    KCDM.Events.RequestRefresh()
    KCDM.Config.RefreshEntryList()
    KCDM.StockCDM.CheckAuraHelperLayout()
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        onPlayerLogin(self)
        return
    end

    KCDM.Events.OnEvent(self, event, ...)
end)
