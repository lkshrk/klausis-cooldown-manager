---@diagnostic disable: need-check-nil, unused-local, unused-function, duplicate-set-field
describe("UI cooldown and charges display #unit", function()
    local mock, loader
    local originalGetTime

    local function setGlobal(name, value)
        rawset(_G, name, value)
    end

    local function setItemField(field, value)
        if type(_G.C_Item) == "table" then
            rawset(_G.C_Item, field, value)
        end
    end

    local function setApiServiceField(apiService, field, value)
        if type(apiService) == "table" then
            rawset(apiService, field, value)
        end
    end

    local function makeUserdataDurationObject(startTime, duration, modRate)
        local handle = assert(io.tmpfile())
        debug.setmetatable(handle, {
            __index = {
                GetStartTime = function() return startTime end,
                GetTotalDuration = function() return duration end,
                GetModRate = function() return modRate end,
                IsZero = function() return false end,
            },
        })
        return handle
    end

    local function setupAddon()
        loader.reset_addon()
        mock.reset()

        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        KCDM.UI.Init()
        return KCDM
    end

    local function markSpellKnown(KCDM, spellID)
        mock.spellKnown[spellID] = true
        if type(KCDM.SpellIndex) == "table" and type(KCDM.SpellIndex.GetInstance) == "function" then
            KCDM.SpellIndex.GetInstance():ClearKnownCache()
        end
    end

    local function findContainer()
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameName == "KCDMContainer" then
                return frame
            end
        end
        return nil
    end

    local function findFirstIconFrame(container)
        for _, frame in ipairs(mock.createdFrames) do
            if frame._parent == container and frame._acdmentry then
                return frame
            end
        end
        return nil
    end

    local function findCooldownFrame(container)
        for _, frame in ipairs(mock.createdFrames) do
            if frame._frameType == "Cooldown" and frame._parent then
                if frame._parent._parent == container then
                    return frame
                end
            end
        end
        return nil
    end

    local function getCooldownFromIconFrame(frame)
        if not frame then return nil end
        for _, child in ipairs(mock.createdFrames) do
            if child._frameType == "Cooldown" and child._parent == frame then
                return child
            end
        end
        return nil
    end

    local function getCooldownOverlay(frame)
        local cooldown = getCooldownFromIconFrame(frame)
        if not cooldown then return nil end
        return cooldown:GetRegions()
    end

    local function getCooldownTextColor(frame)
        local text = getCooldownOverlay(frame)
        assert.is_truthy(text)
        return text:GetTextColor()
    end

    local function assertColorClose(actual, expected)
        assert.is_true(math.abs(actual - expected) < 0.000001)
    end

    local function setupEntryWithCharges(KCDM, entryType, id, charges)
        local entry = KCDM.Entry.New(entryType, id)
        entry:SetKey("player")
        entry:UpdateCharges(charges)
        if charges and charges > 0 then
            entry.hasChargeSystem = true
        end
        KCDM.DataStore.Set(entry.key, entry)
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        originalGetTime = _G.GetTime
        setGlobal("GetTime", function() return 0 end)
    end)

    after_each(function()
        _G.GetTime = originalGetTime
    end)


    describe("cooldown swipe #cooldown", function()
        it("applies cooldown swipe with raw values", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            local durationObject = KCDM.Duration.CreateFromStart(0, 10, 1)
            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 10,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = durationObject,
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local cooldown = findCooldownFrame(container)
            assert.is_truthy(cooldown)
            assert.equals(1, cooldown._setCooldownFromDurationObjectCount)
            local args = cooldown._setCooldownFromDurationObjectArgs
            assert.is_truthy(args)
            assert.is_truthy(args.snapshot)
            assert.equals(0, args.snapshot.startTime)
            assert.equals(10, args.snapshot.duration)
        end)

        it("hides swipe when no cooldown", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            local durationObject = KCDM.Duration.CreateZero()
            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 0,
                        modRate = 1,
                        enabled = true,
                        isActive = false,
                        isOnGCD = false,
                        durationObject = durationObject,
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local cooldown = findCooldownFrame(container)
            assert.is_truthy(cooldown)
            assert.equals(1, cooldown._setCooldownFromDurationObjectCount)
            local args = cooldown._setCooldownFromDurationObjectArgs
            assert.is_truthy(args)
            assert.is_truthy(args.durationObject)
            assert.is_truthy(args.durationObject.IsZero())
        end)

        it("applies aura timing with special texture for hasAura spells", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            -- Aura state via AuraCache + CDMBridge
            KCDM.AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { {
                    spellId = 12345,
                    auraInstanceID = 1,
                    isFromPlayerOrPlayerPet = true,
                    applications = 1,
                } },
            })
            KCDM.AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellAuraInfo(12345, true, false)
            KCDM.CDMBridge.SetSpellToAura(12345, "nameplate4", 1)
            KCDM.CDMBridge.SetSpellActive(12345, true)
            mock.override_aura_duration({
                ["nameplate4"] = { [1] = mock.makeDurationObject(1) },
            })
            mock.spellCooldowns[12345] = {
                startTime = 10, duration = 30, isActive = true,
            }

            KCDM.UI.Refresh()

            local container = findContainer()
            local cooldown = findCooldownFrame(container)
            assert.is_truthy(cooldown)
            assert.equals("Interface\\Buttons\\WHITE8X8", cooldown._swipeTexture)
            assert.are.equal(0.88, cooldown._swipeColor.r)
            assert.are.equal(0.88, cooldown._swipeColor.g)
            assert.are.equal(0.88, cooldown._swipeColor.b)
        end)
    end)

    describe("countdown text #cooldown", function()
        it("sets countdown text for active cooldown", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            setGlobal("GetTime", function() return 10 end)

            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 30,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateFromStart(0, 30, 1),
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local cooldown = findCooldownFrame(container)
            local text = cooldown:GetRegions()
            assert.is_truthy(text)
            assert.equals(59, cooldown._countdownAbbrevThreshold)
            assert.equals("Fonts\\FRIZQT__.TTF", cooldown._countdownFontFace)
        end)

        it("applies BCM countdown styling", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            setApiServiceField(KCDM.ApiService, "GetSpellCooldown", function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 30,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateFromStart(0, 30, 1),
                    },
                }
            end)

            KCDM.UI.Refresh()

            local container = findContainer()
            local cooldown = findCooldownFrame(container)
            assert.is_truthy(cooldown._countdownAbbrevThreshold)
            assert.equals(59, cooldown._countdownAbbrevThreshold)
            assert.is_truthy(cooldown._countdownFontFace)
            assert.equals("Fonts\\FRIZQT__.TTF", cooldown._countdownFontFace)
            assert.equals(14, cooldown._countdownFontSize)
            assert.equals("OUTLINE", cooldown._countdownFontFlags)
        end)

        it("uses aura timing text color when entry has active aura", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            KCDM.AuraCache.OnUnitAura("nameplate4", {
                addedAuras = { {
                    spellId = 12345,
                    auraInstanceID = 1,
                    isFromPlayerOrPlayerPet = true,
                    applications = 1,
                } },
            })
            KCDM.AuraCache.AliasUnit("target", "nameplate4")
            KCDM.CDMBridge.SetSpellAuraInfo(12345, true, false)
            KCDM.CDMBridge.SetSpellToAura(12345, "nameplate4", 1)
            KCDM.CDMBridge.SetSpellActive(12345, true)
            mock.override_aura_duration({
                ["nameplate4"] = { [1] = mock.makeDurationObject(1) },
            })
            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 10, isActive = true,
            }

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            local r, g, b, a = getCooldownTextColor(frame)
            assertColorClose(r, 1)
            assertColorClose(g, 0.72)
            assertColorClose(b, 0.22)
            assertColorClose(a, 1)
        end)

        it("uses fallback text color when no duration", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = false,
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            local r, g, b, a = getCooldownTextColor(frame)
            assertColorClose(r, 1)
            assertColorClose(g, 1)
            assertColorClose(b, 1)
            assertColorClose(a, 1)
        end)

        it("hides unknown indicator for valid entries", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 10,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateFromStart(0, 10, 1),
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            local cooldown = getCooldownFromIconFrame(frame)
            assert.is_truthy(cooldown)
            local iconData = cooldown._kcdmIconData
            assert.is_truthy(iconData)
            assert.is_truthy(iconData.unknown)
            assert.is_true(iconData.unknown._hidden)
        end)

        it("hides unknown indicator for inactive spell cooldowns", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 0,
                        modRate = 1,
                        enabled = true,
                        isActive = false,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateZero(),
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            local cooldown = getCooldownFromIconFrame(frame)
            assert.is_truthy(cooldown)
            local iconData = cooldown._kcdmIconData
            assert.is_truthy(iconData)
            assert.is_truthy(iconData.unknown)
            assert.is_true(iconData.unknown._hidden)
        end)

        it("refreshes countdown overlay on cooldown update", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            KCDM.ApiService.GetSpellCooldown = function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 0,
                        duration = 30,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateFromStart(0, 30, 1),
                    },
                }
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            local cooldown = findCooldownFrame(container)
            assert.is_truthy(cooldown)

            assert.equals(1, cooldown._setCooldownFromDurationObjectCount)

            setApiServiceField(KCDM.ApiService, "GetSpellCooldown", function()
                return {
                    ok = true,
                    cooldownTiming = {
                        startTime = 10,
                        duration = 30,
                        modRate = 1,
                        enabled = true,
                        isActive = true,
                        isOnGCD = false,
                        durationObject = KCDM.Duration.CreateFromStart(10, 30, 1),
                    },
                }
            end)

            KCDM.UI.Refresh()

            assert.equals(2, cooldown._setCooldownFromDurationObjectCount)
        end)
    end)

    describe("charges display #charges", function()
        it("shows charges for multi-charge items", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            setupEntryWithCharges(KCDM, "item", 5512, 3)

            setItemField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 20
                end
                return nil
            end)

            KCDM.ApiService.GetItemCooldown = function()
                return {
                    ok = true,
                    startTime = 0,
                    duration = 30,
                    modRate = 1,
                    enabled = 1,
                    charges = { current = 3 },
                }
            end

            KCDM.ApiService.GetItemCount = function()
                return 3
            end

            KCDM.ApiService.GetIconByID = function(id)
                return 136048
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            assert.is_truthy(frame)
            assert.equals("3", frame._acdmAltText:GetText())
            assert.is_falsy(frame._acdmAltText._hidden)
        end)

        it("shows charges for items with one use left", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            setupEntryWithCharges(KCDM, "item", 5512, 1)

            setItemField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 20
                end
                return nil
            end)

            KCDM.ApiService.GetItemCooldown = function()
                return {
                    ok = true,
                    startTime = 0,
                    duration = 30,
                    modRate = 1,
                    enabled = 1,
                    charges = { current = 1 },
                }
            end

            KCDM.ApiService.GetItemCount = function()
                return 1
            end

            KCDM.ApiService.GetIconByID = function(id)
                return 136048
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            assert.is_truthy(frame)
            assert.equals("1", frame._acdmAltText:GetText())
            assert.is_falsy(frame._acdmAltText._hidden)
        end)

        it("hides charges text when all charges depleted", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            setupEntryWithCharges(KCDM, "item", 5512, 0)

            setItemField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 20
                end
                return nil
            end)

            KCDM.ApiService.GetItemCooldown = function()
                return {
                    ok = true,
                    startTime = 10,
                    duration = 30,
                    modRate = 1,
                    enabled = 1,
                    charges = { current = 0 },
                }
            end

            KCDM.ApiService.GetItemCount = function()
                return 0
            end

            KCDM.ApiService.GetIconByID = function(id)
                return 136048
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            assert.is_truthy(frame)
            assert.is_true(frame._acdmAltText._hidden)
        end)

        it("shows spell charges", function()
            local KCDM = setupAddon()
            mock.spellNames[12345] = "Test Spell"
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "spell", id = 12345 } }
            markSpellKnown(KCDM, 12345)

            setupEntryWithCharges(KCDM, "spell", 12345, 2)

            setApiServiceField(KCDM.ApiService, "GetSpellCooldown", function()
                return {
                    ok = true,
                    startTime = 0,
                    duration = 10,
                    modRate = 1,
                    enabled = 1,
                    charges = { current = 2 },
                }
            end)

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            assert.is_truthy(frame)
            assert.equals("2", frame._acdmAltText:GetText())
            assert.is_falsy(frame._acdmAltText._hidden)
        end)

        it("updates item charges text when stacks change without other icon state changes", function()
            local KCDM = setupAddon()
            local db = KCDM.DB.Get()

            db.groups[1].enabled = true
            db.groups[1].visibilityMode = "always"
            db.groups[1].entries = { { type = "item", id = 5512 } }

            setupEntryWithCharges(KCDM, "item", 5512, 3)

            setItemField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 20
                end
                return nil
            end)

            local itemCount = 3

            KCDM.ApiService.GetItemCooldown = function()
                return {
                    ok = true,
                    startTime = 0,
                    duration = 0,
                    modRate = 1,
                    enabled = false,
                    isActive = false,
                    durationObject = KCDM.Duration.CreateZero(),
                }
            end

            KCDM.ApiService.GetItemCount = function()
                return itemCount
            end

            KCDM.ApiService.GetIconByID = function(id)
                return 136048
            end

            KCDM.UI.Refresh()

            local container = findContainer()
            local frame = findFirstIconFrame(container)
            assert.is_truthy(frame)
            assert.equals("3", frame._acdmAltText:GetText())
            assert.is_falsy(frame._acdmAltText._hidden)

            itemCount = 2

            KCDM.UI.Refresh()

            assert.equals("2", frame._acdmAltText:GetText())
            assert.is_falsy(frame._acdmAltText._hidden)
        end)

        it("returns charges from result", function()
            local KCDM = setupAddon()
            local entry = {
                GetAltValue = function()
                    return nil
                end,
            }

            local getAltValue = KCDM.UI.IconPool.GetAltValue
            assert.is_nil(getAltValue(nil, nil, 12345))
            assert.is_nil(getAltValue({ charges = { current = 1 } }, nil, 12345))
            assert.is_nil(getAltValue({ charges = { current = 3 } }, entry, 12345))
        end)

        it("prefers entry charge text over raw result charges", function()
            local KCDM = setupAddon()

            local getAltValue = KCDM.UI.IconPool.GetAltValue
            local entry = {
                GetAltValue = function()
                    return nil
                end,
            }

            assert.is_nil(getAltValue({ charges = { current = 1 } }, entry, 5512))
        end)

        it("entry charge display policy hides non-stackable item counts", function()
            local KCDM = setupAddon()
            local entry = KCDM.Entry.New("item", 19019)

            entry:UpdateCharges(1)
            setItemField("GetItemInfo", function(itemID)
                if itemID == 19019 then
                    return "Trinket", nil, 4, 200, 60, "Armor", "Trinket", 1
                end
                return nil
            end)

            assert.is_false(entry:ShouldShowCharges())
            assert.is_nil(entry:GetAltValue())
        end)

        it("entry charge display policy allows healthstone uses even when not stackable", function()
            local KCDM = setupAddon()
            local entry = KCDM.Entry.New("item", 5512)

            entry:UpdateCharges(1)
            setItemField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 1
                end
                return nil
            end)

            assert.is_true(entry:ShouldShowCharges())
            assert.equals(1, entry:GetAltValue())
        end)

        it("returns nil when no result and no charges", function()
            local KCDM = setupAddon()

            local text = KCDM.UI.IconPool.GetAltValue(nil, {}, 12345)
            assert.is_nil(text)
        end)

        it("returns nil when result is nil", function()
            local KCDM = setupAddon()

            local text = KCDM.UI.IconPool.GetAltValue(nil, {}, 12345)
            assert.is_nil(text)
        end)
    end)
end)
