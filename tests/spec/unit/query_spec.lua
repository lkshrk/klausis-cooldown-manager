describe("ApiService module #unit #query", function()
    local mock, loader

    local function setSpellApiField(field, value)
        if type(_G.C_Spell) == "table" then
            rawset(_G.C_Spell, field, value)
        end
    end

    local function setItemApiField(field, value)
        if type(_G.C_Item) == "table" then
            rawset(_G.C_Item, field, value)
        end
    end

    local function makeUserdataDurationObject(startTime, duration, modRate)
        local handle = assert(io.tmpfile())
        debug.setmetatable(handle, {
            __index = {
                GetStartTime = function() return startTime end,
                GetTotalDuration = function() return duration end,
                GetModRate = function() return modRate end,
            },
        })
        return handle
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    describe("GetSpellCooldown #spells", function()
        it("returns ok=false for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            local result = KCDM.ApiService.GetSpellCooldown("invalid")
            assert.is_false(result.ok)
        end)

        it("returns ok=false when C_Spell is missing", function()
            local KCDM = loader.load_addon()
            local saved = _G.C_Spell
            _G.C_Spell = nil
            local result = KCDM.ApiService.GetSpellCooldown(12345)
            _G.C_Spell = saved
            assert.is_false(result.ok)
        end)

        it("returns ok=false when GetSpellCooldown returns nil (spell not found)", function()
            local KCDM = loader.load_addon()
            -- No spell data configured — mock returns nil
            local result = KCDM.ApiService.GetSpellCooldown(99999)
            assert.is_false(result.ok)
        end)

        it("passes through raw API values with boolean isEnabled", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.equals(100, result.cooldownTiming.startTime)
            assert.equals(30, result.cooldownTiming.duration)
            assert.equals(1, result.cooldownTiming.modRate)
            assert.is_true(result.cooldownTiming.enabled)
            assert.is_true(result.cooldownTiming.isActive)
            assert.equals(100, result.cooldownTiming.durationObject:GetStartTime())
            assert.equals(30, result.cooldownTiming.durationObject:GetTotalDuration())
        end)

        it("handles isEnabled=false (spell on hold)", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = false,
                    modRate = 1,
                }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_false(result.cooldownTiming.enabled)
        end)

        it("preserves nil startTime/duration for secret values", function()
            local KCDM = loader.load_addon()

            -- Simulate WoW 12.0+ secret values: API returns nil for restricted fields
            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = nil,
                    duration = nil,
                    isEnabled = true,
                    modRate = 1,
                }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_nil(result.cooldownTiming.startTime)
            assert.is_nil(result.cooldownTiming.duration)
            assert.is_false(result.cooldownTiming.isActive)
            assert.is_true(result.cooldownTiming.durationObject:IsZero())
        end)

        it("passes through isOnGCD field", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 1.5,
                    isEnabled = true,
                    modRate = 1,
                    isOnGCD = true,
                }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.cooldownTiming.isOnGCD)
        end)

        it("prefers GetSpellCooldownDuration when the API provides a duration object", function()
            local KCDM = loader.load_addon()
            local durationObject = _G.C_DurationUtil.CreateDuration()
            durationObject:SetTimeFromStart(100, 30, 1)

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                    isActive = true,
                }
            end)
            setSpellApiField("GetSpellCooldownDuration", function()
                return durationObject
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_true(result.cooldownTiming.isActive)
            assert.are.equal(durationObject, result.cooldownTiming.durationObject)
        end)

        it("accepts userdata duration objects from the spell cooldown API", function()
            local KCDM = loader.load_addon()
            local durationObject = makeUserdataDurationObject(100, 30, 1)

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                    isActive = true,
                }
            end)
            setSpellApiField("GetSpellCooldownDuration", function()
                return durationObject
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_true(result.cooldownTiming.isActive)
            assert.are.equal(durationObject, result.cooldownTiming.durationObject)
        end)

        it("trusts explicit isActive even when startTime and duration are unreadable", function()
            local KCDM = loader.load_addon()
            local durationObject = _G.C_DurationUtil.CreateDuration()
            durationObject:SetTimeFromStart(100, 30, 1)

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = nil,
                    duration = nil,
                    isEnabled = true,
                    modRate = 1,
                    isActive = true,
                }
            end)
            setSpellApiField("GetSpellCooldownDuration", function()
                return durationObject
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_true(result.cooldownTiming.isActive)
            assert.are.equal(durationObject, result.cooldownTiming.durationObject)
        end)
        it("includes charges via GetSpellDisplayCount when spell has charges", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                }
            end)
            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 1, maxCharges = 2 }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_table(result.charges)
            assert.equals("1", result.charges.current)
            assert.equals(2, result.charges.max)
        end)

        it("omits charges when GetSpellCharges returns nil", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_nil(result.charges)
        end)

        it("omits charges when maxCharges <= 1", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCooldown", function()
                return {
                    startTime = 100,
                    duration = 30,
                    isEnabled = true,
                    modRate = 1,
                }
            end)
            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 1, maxCharges = 1 }
            end)

            local result = KCDM.ApiService.GetSpellCooldown(12345)
            assert.is_true(result.ok)
            assert.is_nil(result.charges)
        end)
    end)

    describe("GetSpellCharges #spells", function()
        it("returns display string from GetSpellDisplayCount for charge spells", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 2, maxCharges = 3 }
            end)

            local result = KCDM.ApiService.GetSpellCharges(12345)
            assert.is_truthy(result)
            assert.equals("2", result)
        end)

        it("returns nil when GetSpellCharges returns nil", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCharges", function()
                return nil
            end)

            local result = KCDM.ApiService.GetSpellCharges(12345)
            assert.is_falsy(result)
        end)

        it("returns display string for 0 charges", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 0, maxCharges = 3 }
            end)

            local result = KCDM.ApiService.GetSpellCharges(12345)
            assert.equals("0", result)
        end)

        it("returns nil when maxCharges <= 1", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 1, maxCharges = 1 }
            end)

            local result = KCDM.ApiService.GetSpellCharges(12345)
            assert.is_nil(result)
        end)

        it("returns display string for CAST_COUNT spells", function()
            local KCDM = loader.load_addon()

            setSpellApiField("GetSpellCharges", function()
                return { currentCharges = 5, maxCharges = 10 }
            end)

            local result = KCDM.ApiService.GetSpellCharges(196277)
            assert.is_truthy(result)
            assert.equals("5", result)
        end)

        it("returns nil for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            local result = KCDM.ApiService.GetSpellCharges("invalid")
            assert.is_falsy(result)
        end)
    end)

    describe("GetItemCooldown #items", function()
        it("returns ok=false for non-numeric itemID", function()
            local KCDM = loader.load_addon()
            local result = KCDM.ApiService.GetItemCooldown("invalid")
            assert.is_false(result.ok)
        end)

        it("returns ok=false when C_Item is missing", function()
            local KCDM = loader.load_addon()
            local saved = _G.C_Item
            _G.C_Item = nil
            local result = KCDM.ApiService.GetItemCooldown(5512)
            _G.C_Item = saved
            assert.is_false(result.ok)
        end)

        it("passes through 3-value return from C_Item.GetItemCooldown", function()
            local KCDM = loader.load_addon()

            -- Real API returns 3 values, not a table
            setItemApiField("GetItemCooldown", function()
                return 50, 60, true
            end)

            local result = KCDM.ApiService.GetItemCooldown(5512)
            assert.is_true(result.ok)
            assert.equals(50, result.startTime)
            assert.equals(60, result.duration)
            assert.is_true(result.enabled)
            assert.is_true(result.isActive)
            assert.equals(50, result.durationObject:GetStartTime())
            assert.equals(60, result.durationObject:GetTotalDuration())
        end)

        it("handles enableCooldownTimer=false", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemCooldown", function()
                return 0, 0, false
            end)

            local result = KCDM.ApiService.GetItemCooldown(5512)
            assert.is_true(result.ok)
            assert.is_false(result.enabled)
            assert.is_false(result.isActive)
            assert.is_true(result.durationObject:IsZero())
        end)

        it("returns ok=false when GetItemCooldown errors (combat lockdown)", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemCooldown", function()
                error("cannot call during combat lockdown")
            end)

            local result = KCDM.ApiService.GetItemCooldown(5512)
            assert.is_false(result.ok)
        end)

        it("has modRate=1 (item cooldown API has no modRate field)", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemCooldown", function()
                return 10, 30, true
            end)

            local result = KCDM.ApiService.GetItemCooldown(5512)
            assert.equals(1, result.modRate)
        end)

        it("preserves item count when it is zero", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemCooldown", function()
                return 0, 0, false
            end)
            setItemApiField("GetItemCount", function()
                return 0
            end)

            local result = KCDM.Query.GetItemCooldown(5512)
            assert.is_true(result.ok)
            assert.is_table(result.charges)
            assert.equals(0, result.charges.current)
        end)

        it("wraps item timing in cooldownTiming matching spell shape", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemCooldown", function()
                return 50, 60, true
            end)

            local result = KCDM.Query.GetItemCooldown(5512)
            assert.is_true(result.ok)
            assert.is_table(result.cooldownTiming)
            assert.equals(50, result.cooldownTiming.startTime)
            assert.equals(60, result.cooldownTiming.duration)
            assert.is_true(result.cooldownTiming.isActive)
            assert.is_not_nil(result.cooldownTiming.durationObject)
        end)
    end)

    describe("Item metadata cache", function()
        it("records stackability from item info", function()
            local KCDM = loader.load_addon()

            setItemApiField("GetItemInfo", function(itemID)
                if itemID == 5512 then
                    return "Healthstone", nil, 1, 1, 1, "Consumable", "Other", 20
                end

                if itemID == 19019 then
                    return "Thunderfury", nil, 5, 80, 60, "Weapon", "One-Handed Swords", 1
                end

                return nil
            end)

            assert.equals(20, KCDM.ApiService.GetItemMaxStack(5512))
            assert.is_true(KCDM.ApiService.IsItemStackable(5512))
            assert.equals(1, KCDM.ApiService.GetItemMaxStack(19019))
            assert.is_false(KCDM.ApiService.IsItemStackable(19019))
        end)
    end)

    describe("GetSpellAutoCast", function()
        it("returns nil, nil for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            local allowed, enabled = KCDM.ApiService.GetSpellAutoCast("invalid")
            assert.is_nil(allowed)
            assert.is_nil(enabled)
        end)

        it("returns nil, nil when no autocast data (C_Spell.GetSpellAutoCast returns nil)", function()
            local KCDM = loader.load_addon()
            setSpellApiField("GetSpellAutoCast", function()
                return nil
            end)
            local allowed, enabled = KCDM.ApiService.GetSpellAutoCast(12345)
            assert.is_nil(allowed)
            assert.is_nil(enabled)
        end)

        it("delegates to C_Spell.GetSpellAutoCast", function()
            local KCDM = loader.load_addon()
            setSpellApiField("GetSpellAutoCast", function(spellID)
                if spellID == 89751 then
                    return true, true
                end
                return false, false
            end)
            local allowed, enabled = KCDM.ApiService.GetSpellAutoCast(89751)
            assert.is_true(allowed)
            assert.is_true(enabled)
        end)

        it("returns nil, nil when C_Spell.GetSpellAutoCast errors", function()
            local KCDM = loader.load_addon()
            setSpellApiField("GetSpellAutoCast", function()
                error("some error")
            end)
            local allowed, enabled = KCDM.ApiService.GetSpellAutoCast(89751)
            assert.is_nil(allowed)
            assert.is_nil(enabled)
        end)
    end)
end)
