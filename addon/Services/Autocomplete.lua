local Autocomplete = KCDM.Module("Autocomplete")
local Utils = KCDM.Utils
local Secret = KCDM.Secret

local function buildResultLabel(result)
    if type(result) ~= "table" then return "" end
    local iconStr = ""
    local iconID = result.iconID
    if type(iconID) == "number" and not Secret.Is(iconID) and iconID > 0 then
        iconStr = string.format("|T%s:14:14:0:0|t ", tostring(result.iconID))
    end

    local entryType = result.type or "spell"
    local typeTag
    if result.unit == "pet" then
        typeTag = "|cff9966ff[Pet]|r "
    elseif entryType == "item" then
        typeTag = "|cffffcc00[Item]|r "
    else
        typeTag = "|cff69ccf0[Spell]|r "
    end

    local idStr = string.format(" |cff808080(#%d)|r", result.id or 0)
    return iconStr .. typeTag .. (result.name or Utils.t("CONFIG_UNKNOWN", "Unknown")) .. idStr
end

local function getSpellIndex()
    local spellIndex = KCDM.SpellIndex:Instance()
    if spellIndex and spellIndex.IsSpellCacheBuilt
        and spellIndex.ScanAll
        and not spellIndex:IsSpellCacheBuilt()
    then
        spellIndex:ScanAll()
    end
    return spellIndex
end

local function isPetSpellbookSpell(spellID)
    if type(spellID) ~= "number" then
        return false
    end

    local api = KCDM.ApiService
    if type(api) ~= "table"
        or type(api.HasPetSpells) ~= "function"
        or type(api.GetPetSpellBookItemInfo) ~= "function"
    then
        return false
    end

    local numPetSpells = api.HasPetSpells()
    if type(numPetSpells) ~= "number" or Secret.Is(numPetSpells) or numPetSpells <= 0 then
        return false
    end

    for index = 1, numPetSpells do
        local info = api.GetPetSpellBookItemInfo(index)
        local petSpellID = KCDM.Spellbook.ResolveSpellBookSpellID(api, info)
        if type(petSpellID) == "number" and not Secret.Is(petSpellID) and petSpellID == spellID then
            return true
        end
    end

    return false
end

local function resolveSpellUnit(spellID)
    if isPetSpellbookSpell(spellID) then
        return "pet"
    end
    return "player"
end

local function searchCooldowns(searchText, limit)
    limit = limit or 10
    local results = {}
    local input = Utils.Trim(searchText)
    local spellIndex = getSpellIndex()

    if input == "" or #input < 2 then
        return results
    end

    local typePrefix, typePrefixedId = input:match("^([a-zA-Z]+):(%d+)$")

    if typePrefix and typePrefixedId then
        local searchType = typePrefix:lower()
        local searchId = tonumber(typePrefixedId)

        if searchType == "spell" then
            local spellName = Utils.GetSpellInfo(searchId)
            local spellIcon = Utils.GetSpellIcon(searchId)
            if not spellName then
                local info = spellIndex:GetSpellInfo(searchId)
                if type(info) == "table" then
                    spellName = spellName or info.name
                    spellIcon = spellIcon or info.iconID
                end
            end
            if type(spellName) == "string" and spellName ~= "" then
                table.insert(results, {
                    type = "spell",
                    id = searchId,
                    name = spellName,
                    iconID = spellIcon,
                    unit = resolveSpellUnit(searchId),
                })
            end
            return results
        end

        if searchType == "item" then
            local itemName = Utils.GetItemInfo(searchId)
            local itemIcon = Utils.GetItemIcon(searchId)
            if type(itemName) == "string" and itemName ~= "" then
                table.insert(results, {
                    type = "item",
                    id = searchId,
                    name = itemName,
                    iconID = itemIcon,
                    unit = "player",
                })
            end
            return results
        end

    end

    -- Numeric IDs are searchable via the "Name (ID)" pattern in searchStore
    if spellIndex.SearchAll then
        local found = spellIndex:SearchAll(input, limit) or {}
        for _, result in ipairs(found) do
            if result.type == "spell" and type(result.id) == "number" then
                table.insert(results, {
                    type = "spell",
                    id = result.id,
                    name = result.name
                        or Utils.GetSpellInfo(result.id)
                        or string.format(Utils.t("CONFIG_SPELL_FALLBACK_FMT", "Spell #%d"), result.id),
                    iconID = result.iconID,
                    unit = result.unit or "player",
                })
            elseif result.type == "item" and type(result.id) == "number" then
                table.insert(results, {
                    type = "item",
                    id = result.id,
                    name = result.name
                        or Utils.GetItemInfo(result.id)
                        or string.format(Utils.t("CONFIG_ITEM_FALLBACK_FMT", "Item #%d"), result.id),
                    iconID = result.iconID,
                    unit = "player",
                })
            end
        end
    end

    return results
end

-- Placeholder state constants
local STATE_PLACEHOLDER = 1
local STATE_USER_TEXT = 2

function Autocomplete.Create(parent, onSelection, placeholder, searchFn)
    local createFrame = _G.CreateFrame
    if type(createFrame) ~= "function" then
        return
    end

    local container = createFrame("Frame", nil, parent)
    container:SetSize(300, 26)

    local editBox = createFrame("EditBox", nil, container, "InputBoxTemplate")
    editBox:SetAutoFocus(false)
    editBox:SetMaxLetters(256)
    editBox:SetPoint("TOPLEFT", container, "TOPLEFT", 6, 0)
    editBox:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -6, 0)

    local placeholderValue = placeholder or Utils.t("CONFIG_ADD_COOLDOWN", "spell name or id")
    local placeholderState = STATE_PLACEHOLDER

    -- Placeholder overlay (child of EditBox for correct layer ordering)
    local placeholderFS = editBox:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    placeholderFS:SetText(placeholderValue)
    placeholderFS:SetTextColor(0.5, 0.5, 0.5)
    placeholderFS:SetPoint("LEFT", editBox, "LEFT", 8, 0)
    placeholderFS:SetPoint("RIGHT", editBox, "RIGHT", -8, 0)
    placeholderFS:SetJustifyH("LEFT")
    placeholderFS:Show()

    local dropdown = createFrame("Frame", nil, container, "BackdropTemplate")
    dropdown:SetFrameStrata("DIALOG")
    dropdown:SetFrameLevel(100)
    dropdown:SetWidth(300)
    dropdown:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", -5, -2)
    dropdown:Hide()

    local backdropInfo = {
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    }
    dropdown:SetBackdrop(backdropInfo)

    local scrollFrame = createFrame("ScrollFrame", nil, dropdown, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", -26, 10)

    local scrollChild = createFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(260)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)

    local currentResults = {}
    local resultButtons = {}
    local selectedIndex = 0
    local maxVisibleResults = 8
    local resultHeight = 20
    local currentSearchText = ""

    local function clearResults()
        for _, button in ipairs(resultButtons) do
            button:Hide()
        end
        currentResults = {}
        selectedIndex = 0
        dropdown:SetHeight(20)
        dropdown:Hide()
    end

    local function showPlaceholder()
        placeholderState = STATE_PLACEHOLDER
        editBox:SetText("")
        placeholderFS:Show()
    end

    local function clearPlaceholder()
        if placeholderState == STATE_PLACEHOLDER then
            placeholderState = STATE_USER_TEXT
            editBox:SetText("")
            placeholderFS:Hide()
        end
    end

    local function updateSelectionVisual()
        for i, button in ipairs(resultButtons) do
            if i <= #currentResults then
                button._selectedTexture:SetShown(i == selectedIndex)
            end
        end
    end

    local function updateDropdown(results)
        currentResults = results or {}
        local count = #currentResults

        if count == 0 then
            dropdown:Hide()
            return
        end

        while #resultButtons < count do
            local idx = #resultButtons + 1
            local button = createFrame("Button", nil, scrollChild)
            button:SetHeight(resultHeight)
            button:SetWidth(260)
            button:SetPoint("TOPLEFT", 0, -(idx - 1) * resultHeight)

            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(1, 1, 1, 0.2)
            button:SetHighlightTexture(highlight)

            local selected = button:CreateTexture(nil, "BACKGROUND")
            selected:SetAllPoints()
            selected:SetColorTexture(0.2, 0.4, 0.8, 0.3)
            selected:Hide()
            button._selectedTexture = selected

            local label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            label:SetPoint("LEFT", 5, 0)
            label:SetPoint("RIGHT", -5, 0)
            label:SetJustifyH("LEFT")
            button._label = label

            button:SetScript("OnClick", function()
                if currentResults[idx] then
                    if type(onSelection) == "function" then
                        onSelection(currentResults[idx])
                    end
                    placeholderFS:Hide()
                    editBox:SetText(buildResultLabel(currentResults[idx]))
                    placeholderState = STATE_USER_TEXT
                    clearResults()
                end
            end)

            table.insert(resultButtons, button)
        end

        for i, result in ipairs(currentResults) do
            local button = resultButtons[i]
            button._label:SetText(buildResultLabel(result))
            button._selectedTexture:Hide()
            button:Show()
        end

        for i = count + 1, #resultButtons do
            resultButtons[i]:Hide()
        end

        local visibleHeight = math.min(count, maxVisibleResults) * resultHeight + 20
        dropdown:SetHeight(visibleHeight)
        scrollChild:SetHeight(count * resultHeight)

        selectedIndex = 0
        dropdown:Show()
    end

    local function doSearch()
        if placeholderState == STATE_PLACEHOLDER then
            clearResults()
            return
        end

        local spellIndexSearch = KCDM.SpellIndex:Instance()
        if spellIndexSearch.IsSpellCacheBuilt
            and spellIndexSearch.ScanAll
            and not spellIndexSearch.IsSpellCacheBuilt(spellIndexSearch)
        then
            spellIndexSearch.ScanAll(spellIndexSearch)
        end

        if spellIndexSearch.OnBagsChanged then
            spellIndexSearch.OnBagsChanged(spellIndexSearch)
        end

        local results = (searchFn or searchCooldowns)(currentSearchText, 10)
        updateDropdown(results)
    end

    local pendingSearch = nil

    editBox:SetScript("OnTextChanged", function()
        if placeholderState == STATE_PLACEHOLDER then return end
        currentSearchText = editBox:GetText() or ""
        local C_Timer = rawget(_G, "C_Timer")
        if pendingSearch and type(pendingSearch.Cancel) == "function" then
            pendingSearch:Cancel()
            pendingSearch = nil
        end
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            pendingSearch = C_Timer.After(0.1, doSearch)
        else
            doSearch()
        end
    end)

    editBox:SetScript("OnEditFocusGained", function()
        clearPlaceholder()
        if currentSearchText ~= "" and #currentResults > 0 then
            dropdown:Show()
        end
    end)

    editBox:SetScript("OnEditFocusLost", function()
        local text = editBox:GetText() or ""
        if Utils.Trim(text) == "" then
            showPlaceholder()
        end
        local C_Timer = rawget(_G, "C_Timer")
        if C_Timer then
            C_Timer.After(0.15, function()
                if not dropdown:IsMouseOver() and not editBox:HasFocus() then
                    dropdown:Hide()
                end
            end)
        end
    end)

    editBox:SetScript("OnKeyDown", function(_, key)
        if key == "UP" then
            if selectedIndex > 1 then
                selectedIndex = selectedIndex - 1
            elseif #currentResults > 0 then
                selectedIndex = #currentResults
            end
            updateSelectionVisual()
        elseif key == "DOWN" then
            if selectedIndex < #currentResults then
                selectedIndex = selectedIndex + 1
            elseif #currentResults > 0 then
                selectedIndex = 1
            end
            updateSelectionVisual()
        elseif key == "ENTER" then
            if selectedIndex > 0 and currentResults[selectedIndex] then
                if type(onSelection) == "function" then
                    onSelection(currentResults[selectedIndex])
                end
                placeholderFS:Hide()
                editBox:SetText(buildResultLabel(currentResults[selectedIndex]))
                placeholderState = STATE_USER_TEXT
                clearResults()
            end
        elseif key == "ESCAPE" then
            clearResults()
            editBox:ClearFocus()
        end
    end)

    container.EditBox = editBox
    container.Dropdown = dropdown

    function container.SetText(_, text)
        if text and text ~= "" then
            placeholderState = STATE_USER_TEXT
            placeholderFS:Hide()
            editBox:SetText(text)
        else
            showPlaceholder()
        end
    end

    function container.GetText(_)
        if placeholderState == STATE_PLACEHOLDER then return "" end
        return editBox:GetText() or ""
    end

    function container.Clear(_)
        showPlaceholder()
        clearResults()
        currentSearchText = ""
    end

    rawset(container, "SetFocus", function(_)
        editBox:SetFocus()
    end)

    rawset(container, "ClearFocus", function(_)
        editBox:ClearFocus()
    end)

    container:HookScript("OnHide", function()
        dropdown:Hide()
        clearResults()
    end)

    return container
end

function Autocomplete.AddCooldownResult(result, groupIndex)
    if type(result) ~= "table" then
        return false
    end

    local entryType = result.type
    local unit = result.unit
    local added = KCDM.DB.Groups.AddEntry(groupIndex, entryType, result.id, unit)

    if result.type == "spell" then
        if added then
            Utils.ShowFeedback(string.format(Utils.t("CONFIG_ADDED_SPELL_FMT", "Added: %s"), result.name))
        else
            Utils.ShowFeedback(Utils.t("CONFIG_SPELL_ALREADY_TRACKED", "Spell already tracked or invalid"), true)
        end
    elseif result.type == "item" then
        if added then
            Utils.ShowFeedback(string.format(Utils.t("CONFIG_ADDED_SPELL_FMT", "Added: %s"), result.name))
        else
            Utils.ShowFeedback(Utils.t("CONFIG_ITEM_ALREADY_TRACKED", "Item already tracked or invalid"), true)
        end
    end

    return added
end

Autocomplete.searchCooldowns = searchCooldowns

KCDM.Autocomplete = Autocomplete
