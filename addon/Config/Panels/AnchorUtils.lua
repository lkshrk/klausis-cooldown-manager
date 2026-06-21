-- Config/Panels/AnchorUtils.lua — Anchor parent frame detection and anchor config utilities.
local Config = KCDM.Module("Config")
local internal = Config._internal or {}

function internal.GetAnchorPointValues()
    return {
        CENTER = internal.t("CONFIG_ANCHOR_CENTER"),
        TOPLEFT = internal.t("CONFIG_ANCHOR_TOPLEFT"),
        TOP = internal.t("CONFIG_ANCHOR_TOP"),
        TOPRIGHT = internal.t("CONFIG_ANCHOR_TOPRIGHT"),
        LEFT = internal.t("CONFIG_ANCHOR_LEFT"),
        RIGHT = internal.t("CONFIG_ANCHOR_RIGHT"),
        BOTTOMLEFT = internal.t("CONFIG_ANCHOR_BOTTOMLEFT"),
        BOTTOM = internal.t("CONFIG_ANCHOR_BOTTOM"),
        BOTTOMRIGHT = internal.t("CONFIG_ANCHOR_BOTTOMRIGHT"),
    }
end

local function detectUnitFrames()
    local frames = {}
    local unitFramePatterns = {
        { frameName = "PlayerFrame", addonName = "Blizzard", unitName = "Player" },
        { frameName = "TargetFrame", addonName = "Blizzard", unitName = "Target" },
        { frameName = "FocusFrame", addonName = "Blizzard", unitName = "Focus" },
        { frameName = "PetFrame", addonName = "Blizzard", unitName = "Pet" },
        { frameName = "PartyMemberFrame1", addonName = "Blizzard", unitName = "Party 1" },
        { frameName = "PartyMemberFrame2", addonName = "Blizzard", unitName = "Party 2" },
        { frameName = "PartyMemberFrame3", addonName = "Blizzard", unitName = "Party 3" },
        { frameName = "PartyMemberFrame4", addonName = "Blizzard", unitName = "Party 4" },
        { frameName = "ElvUF_Player", addonName = "ElvUI", unitName = "Player" },
        { frameName = "ElvUF_Target", addonName = "ElvUI", unitName = "Target" },
        { frameName = "ElvUF_Focus", addonName = "ElvUI", unitName = "Focus" },
        { frameName = "ElvUF_Pet", addonName = "ElvUI", unitName = "Pet" },
        { frameName = "ElvUF_PartyGroup1", addonName = "ElvUI", unitName = "Party" },
        { frameName = "ElvUF_RaidGroup1", addonName = "ElvUI", unitName = "Raid" },
        { frameName = "SUFUnitplayer", addonName = "ShadowedUF", unitName = "Player" },
        { frameName = "SUFUnittarget", addonName = "ShadowedUF", unitName = "Target" },
        { frameName = "SUFUnitfocus", addonName = "ShadowedUF", unitName = "Focus" },
        { frameName = "SUFUnitpet", addonName = "ShadowedUF", unitName = "Pet" },
        { frameName = "PitBull4_Frames_Player", addonName = "PitBull", unitName = "Player" },
        { frameName = "PitBull4_Frames_Target", addonName = "PitBull", unitName = "Target" },
        { frameName = "PitBull4_Frames_Focus", addonName = "PitBull", unitName = "Focus" },
        { frameName = "PitBull4_Frames_Pet", addonName = "PitBull", unitName = "Pet" },
        { frameName = "oUF_Player", addonName = "oUF", unitName = "Player" },
        { frameName = "oUF_Target", addonName = "oUF", unitName = "Target" },
        { frameName = "oUF_Focus", addonName = "oUF", unitName = "Focus" },
        { frameName = "oUF_Pet", addonName = "oUF", unitName = "Pet" },
        { frameName = "oUF_Party", addonName = "oUF", unitName = "Party" },
        { frameName = "oUF_Raid", addonName = "oUF", unitName = "Raid" },
        { frameName = "GW2_PlayerFrame", addonName = "GW2 UI", unitName = "Player" },
        { frameName = "GW2_TargetFrame", addonName = "GW2 UI", unitName = "Target" },
        { frameName = "TukuiPlayerFrame", addonName = "Tukui", unitName = "Player" },
        { frameName = "TukuiTargetFrame", addonName = "Tukui", unitName = "Target" },
        { frameName = "SpartanUI_PlayerFrame", addonName = "SpartanUI", unitName = "Player" },
        { frameName = "SpartanUI_TargetFrame", addonName = "SpartanUI", unitName = "Target" },
    }

    for _, pattern in ipairs(unitFramePatterns) do
        local frame = _G[pattern.frameName]
        if frame and type(frame) == "table" and type(frame.GetObjectType) == "function" then
            table.insert(frames, {
                key = "FRAME:" .. pattern.frameName,
                label = "UF: " .. pattern.unitName,
                sortKey = pattern.addonName .. " " .. pattern.unitName,
            })
        end
    end
    return frames
end

local function detectActionBars()
    local frames = {}
    local actionBarPatterns = {
        { frameName = "MainMenuBar", addonName = "Blizzard", barName = "Main Bar" },
        { frameName = "MultiBarBottomLeft", addonName = "Blizzard", barName = "Bottom Left" },
        { frameName = "MultiBarBottomRight", addonName = "Blizzard", barName = "Bottom Right" },
        { frameName = "MultiBarLeft", addonName = "Blizzard", barName = "Right Bar 1" },
        { frameName = "MultiBarRight", addonName = "Blizzard", barName = "Right Bar 2" },
        { frameName = "MultiBar5", addonName = "Blizzard", barName = "Bar 5" },
        { frameName = "MultiBar6", addonName = "Blizzard", barName = "Bar 6" },
        { frameName = "MultiBar7", addonName = "Blizzard", barName = "Bar 7" },
        { frameName = "MultiBar8", addonName = "Blizzard", barName = "Bar 8" },
        { frameName = "BT4Bar1", addonName = "Bartender4", barName = "Bar 1" },
        { frameName = "BT4Bar2", addonName = "Bartender4", barName = "Bar 2" },
        { frameName = "BT4Bar3", addonName = "Bartender4", barName = "Bar 3" },
        { frameName = "BT4Bar4", addonName = "Bartender4", barName = "Bar 4" },
        { frameName = "BT4Bar5", addonName = "Bartender4", barName = "Bar 5" },
        { frameName = "BT4Bar6", addonName = "Bartender4", barName = "Bar 6" },
        { frameName = "BT4Bar7", addonName = "Bartender4", barName = "Bar 7" },
        { frameName = "BT4Bar8", addonName = "Bartender4", barName = "Bar 8" },
        { frameName = "BT4Bar9", addonName = "Bartender4", barName = "Bar 9" },
        { frameName = "BT4Bar10", addonName = "Bartender4", barName = "Bar 10" },
        { frameName = "DominosActionBar1", addonName = "Dominos", barName = "Bar 1" },
        { frameName = "DominosActionBar2", addonName = "Dominos", barName = "Bar 2" },
        { frameName = "DominosActionBar3", addonName = "Dominos", barName = "Bar 3" },
        { frameName = "DominosActionBar4", addonName = "Dominos", barName = "Bar 4" },
        { frameName = "DominosActionBar5", addonName = "Dominos", barName = "Bar 5" },
        { frameName = "DominosActionBar6", addonName = "Dominos", barName = "Bar 6" },
        { frameName = "DominosActionBar7", addonName = "Dominos", barName = "Bar 7" },
        { frameName = "DominosActionBar8", addonName = "Dominos", barName = "Bar 8" },
        { frameName = "DominosActionBar9", addonName = "Dominos", barName = "Bar 9" },
        { frameName = "DominosActionBar10", addonName = "Dominos", barName = "Bar 10" },
        { frameName = "ElvUI_Bar1", addonName = "ElvUI", barName = "Bar 1" },
        { frameName = "ElvUI_Bar2", addonName = "ElvUI", barName = "Bar 2" },
        { frameName = "ElvUI_Bar3", addonName = "ElvUI", barName = "Bar 3" },
        { frameName = "ElvUI_Bar4", addonName = "ElvUI", barName = "Bar 4" },
        { frameName = "ElvUI_Bar5", addonName = "ElvUI", barName = "Bar 5" },
        { frameName = "ElvUI_Bar6", addonName = "ElvUI", barName = "Bar 6" },
        { frameName = "ElvUI_Bar7", addonName = "ElvUI", barName = "Bar 7" },
        { frameName = "ElvUI_Bar8", addonName = "ElvUI", barName = "Bar 8" },
        { frameName = "ElvUI_Bar9", addonName = "ElvUI", barName = "Bar 9" },
        { frameName = "ElvUI_Bar10", addonName = "ElvUI", barName = "Bar 10" },
        { frameName = "TukuiBar1", addonName = "Tukui", barName = "Bar 1" },
        { frameName = "TukuiBar2", addonName = "Tukui", barName = "Bar 2" },
        { frameName = "TukuiBar3", addonName = "Tukui", barName = "Bar 3" },
        { frameName = "TukuiBar4", addonName = "Tukui", barName = "Bar 4" },
        { frameName = "TukuiBar5", addonName = "Tukui", barName = "Bar 5" },
        { frameName = "GW2_ActionBar1", addonName = "GW2 UI", barName = "Bar 1" },
        { frameName = "SpartanUI_ActionBar", addonName = "SpartanUI", barName = "Action Bar" },
    }

    for _, pattern in ipairs(actionBarPatterns) do
        local frame = _G[pattern.frameName]
        if frame and type(frame) == "table" and type(frame.GetObjectType) == "function" then
            table.insert(frames, {
                key = "FRAME:" .. pattern.frameName,
                label = "AB: " .. pattern.barName,
                sortKey = pattern.addonName .. " " .. pattern.barName,
            })
        end
    end
    return frames
end

local function detectMiscFrames()
    local frames = {}
    local miscPatterns = {
        { frameName = "Minimap", addonName = "UI", displayName = "Minimap" },
        { frameName = "PlayerCastingBarFrame", addonName = "Blizzard", displayName = "Cast Bar" },
        { frameName = "BuffFrame", addonName = "Blizzard", displayName = "Buffs" },
        { frameName = "DebuffFrame", addonName = "Blizzard", displayName = "Debuffs" },
        { frameName = "ElvUI_MinimapHolder", addonName = "ElvUI", displayName = "Minimap" },
        { frameName = "ElvUI_BottomPanel", addonName = "ElvUI", displayName = "Bottom Panel" },
        { frameName = "ElvUI_TopPanel", addonName = "ElvUI", displayName = "Top Panel" },
    }

    for _, pattern in ipairs(miscPatterns) do
        local frame = _G[pattern.frameName]
        if frame and type(frame) == "table" and type(frame.GetObjectType) == "function" then
            table.insert(frames, {
                key = "FRAME:" .. pattern.frameName,
                label = "UI: " .. pattern.displayName,
                sortKey = pattern.addonName .. " " .. pattern.displayName,
            })
        end
    end
    return frames
end

function internal.ResolveParentKeyFromRelativeTo(relativeTo)
    if relativeTo == nil or relativeTo == "" or relativeTo == "UIParent" then
        return "SCREEN_CENTER"
    end
    if type(relativeTo) == "string" then
        return "FRAME:" .. relativeTo
    end
    return "SCREEN_CENTER"
end

function internal.BuildAnchorParentValues(selectedKey, excludeGroupIndex)
    local entries = {}

    entries[#entries + 1] = {
        key = "SCREEN_CENTER",
        label = internal.t("CONFIG_ANCHOR_PARENT_SCREEN"),
        sortKey = "0000",
    }

    entries[#entries + 1] = { key = "FRAME:KCDM_CastBar", label = "KCDM: Cast Bar", sortKey = "KCDM Cast Bar" }
    entries[#entries + 1] = {
        key = "FRAME:KCDM_PrimaryResourceBar",
        label = "KCDM: Primary Resource Bar",
        sortKey = "KCDM Primary Resource Bar",
    }
    entries[#entries + 1] = {
        key = "FRAME:KCDM_ResourceBar",
        label = "KCDM: Secondary Resource Bar",
        sortKey = "KCDM Secondary Resource Bar",
    }
    entries[#entries + 1] = {
        key = "FRAME:KCDM_HealthBar",
        label = "KCDM: Health Bar",
        sortKey = "KCDM Health Bar",
    }

    local unitFrames = detectUnitFrames()
    for _, frame in ipairs(unitFrames) do
        entries[#entries + 1] = frame
    end

    local actionBars = detectActionBars()
    for _, frame in ipairs(actionBars) do
        entries[#entries + 1] = frame
    end

    local miscFrames = detectMiscFrames()
    for _, frame in ipairs(miscFrames) do
        entries[#entries + 1] = frame
    end

    local groups = KCDM.DB.Groups.GetAll and KCDM.DB.Groups.GetAll() or {}
    for i, group in ipairs(groups) do
        if i ~= excludeGroupIndex then
            local groupName = group.name or ("Group " .. i)
            entries[#entries + 1] = {
                key = "GROUP:" .. groupName,
                label = "KCDM: " .. groupName,
                sortKey = "KCDM " .. groupName,
            }
        end
    end

    table.sort(entries, function(a, b) return a.label:lower() < b.label:lower() end)

    local values = {}
    local sorting = {}
    for _, entry in ipairs(entries) do
        values[entry.key] = entry.label
        sorting[#sorting + 1] = entry.key
    end

    if type(selectedKey) == "string" and selectedKey ~= "" and values[selectedKey] == nil then
        local selectedFrameName = selectedKey:match("^FRAME:(.+)$")
        local selectedGroupName = selectedKey:match("^GROUP:(.+)$")
        if selectedFrameName then
            values[selectedKey] = "Missing: " .. selectedFrameName
        elseif selectedGroupName then
            values[selectedKey] = "KCDM: " .. selectedGroupName
        else
            values[selectedKey] = "Custom: " .. selectedKey
        end
        sorting[#sorting + 1] = selectedKey
    end

    return values, sorting
end

function internal.EnsureGroupAnchor(group)
    if not group then
        return
    end

    group.anchor = group.anchor or {}
    local anchor = group.anchor
    anchor.point = anchor.point or "CENTER"
    anchor.relativePoint = anchor.relativePoint or anchor.point
    anchor.offsetX = anchor.offsetX or 0
    anchor.offsetY = anchor.offsetY or 0
    anchor.parentKey = anchor.parentKey or internal.ResolveParentKeyFromRelativeTo(anchor.relativeTo)
    anchor.frameStrata = anchor.frameStrata or "MEDIUM"
    return anchor
end

Config._internal = internal
KCDM.Config = Config
