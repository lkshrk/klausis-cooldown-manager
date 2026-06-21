---@diagnostic disable: need-check-nil
describe("Mock API compliance #unit #mock", function()
    local mock

    setup(function()
        mock = require("tests.mocks.init")
    end)

    before_each(function()
        mock.reset()
    end)

    describe("C_Spell.GetSpellCooldown", function()
        it("returns nil when spell not found (MayReturnNothing)", function()
            local result = _G.C_Spell.GetSpellCooldown(999999)
            assert.is_nil(result)
        end)

        it("returns table with all required fields (secrets-on contract)", function()
            mock.spellCooldowns[12345] = {
                startTime = 100, duration = 30, isEnabled = true, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_table(result)
            -- 12.0 live contract: active-cooldown startTime/duration/modRate are secret.
            assert.is_true(_G.issecretvalue(result.startTime))
            assert.is_true(_G.issecretvalue(result.duration))
            assert.is_true(_G.issecretvalue(result.modRate))
            -- isActive / isEnabled / isOnGCD remain non-secret per 12.0.1 hotfix.
            assert.is_boolean(result.isEnabled)
            assert.is_boolean(result.isOnGCD)
            assert.is_boolean(result.isActive)
            assert.is_true(result.isActive)
        end)

        it("isEnabled is boolean not number", function()
            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, isEnabled = true, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.equals("boolean", type(result.isEnabled))
            assert.is_true(result.isEnabled)
        end)

        it("isEnabled converts number to boolean", function()
            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, isEnabled = 1, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_boolean(result.isEnabled)
            assert.is_true(result.isEnabled)

            mock.spellCooldowns[12345].isEnabled = 0
            result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_false(result.isEnabled)
        end)

        it("defaults isEnabled to true when nil", function()
            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_true(result.isEnabled)
        end)

        it("returns startTime=0, duration=0 for no-cooldown spells", function()
            mock.spellCooldowns[12345] = {
                startTime = 0, duration = 0, isEnabled = true, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.equals(0, result.startTime)
            assert.equals(0, result.duration)
        end)

        it("isOnGCD defaults to false", function()
            mock.spellCooldowns[12345] = {
                startTime = 100, duration = 1.5, isEnabled = true, modRate = 1,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_false(result.isOnGCD)
        end)

        it("isOnGCD passes through when set", function()
            mock.spellCooldowns[12345] = {
                startTime = 100, duration = 1.5, isEnabled = true, modRate = 1,
                isOnGCD = true,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_true(result.isOnGCD)
        end)

        it("modRate defaults to 1 when nil (wrapped as secret on active cooldown)", function()
            mock.spellCooldowns[12345] = {
                startTime = 100, duration = 30, isEnabled = true,
            }
            local result = _G.C_Spell.GetSpellCooldown(12345)
            assert.is_true(_G.issecretvalue(result.modRate))
        end)

        it("supports function overrides for test-specific behavior", function()
            mock.spellCooldowns[12345] = function()
                return { startTime = 200, duration = 60, isEnabled = false, modRate = 2 }
            end
            local result = _G.C_Spell.GetSpellCooldown(12345)
            -- isEnabled=false ⇒ isActive=false ⇒ still-wrapped secrets
            -- (live engine wraps per field, not per active-state).
            assert.is_true(_G.issecretvalue(result.startTime))
            assert.is_true(_G.issecretvalue(result.duration))
            assert.is_false(result.isEnabled)
            assert.is_true(_G.issecretvalue(result.modRate))
        end)
    end)

    describe("C_Spell.GetSpellCharges", function()
        it("returns nil when no charges data (MayReturnNothing)", function()
            local result = _G.C_Spell.GetSpellCharges(999999)
            assert.is_nil(result)
        end)

        it("returns table with all required fields", function()
            mock.spellCharges[12345] = {
                currentCharges = 2, maxCharges = 3,
                cooldownStartTime = 100, cooldownDuration = 10,
                chargeModRate = 1,
            }
            local result = _G.C_Spell.GetSpellCharges(12345)
            assert.is_table(result)
            assert.equals(2, result.currentCharges)
            assert.equals(3, result.maxCharges)
            assert.equals(100, result.cooldownStartTime)
            assert.equals(10, result.cooldownDuration)
            assert.equals(1, result.chargeModRate)
        end)

        it("defaults all numeric fields to 0 when nil", function()
            mock.spellCharges[12345] = {}
            local result = _G.C_Spell.GetSpellCharges(12345)
            assert.equals(0, result.currentCharges)
            assert.equals(0, result.maxCharges)
            assert.equals(0, result.cooldownStartTime)
            assert.equals(0, result.cooldownDuration)
            assert.equals(1, result.chargeModRate)
        end)
    end)

    describe("C_Item.GetItemCooldown", function()
        it("returns 3 values (not a table)", function()
            mock.itemCooldowns[5512] = {
                startTime = 100, duration = 60, enableCooldownTimer = true,
            }
            local start, duration, enable = _G.C_Item.GetItemCooldown(5512)
            assert.equals(100, start)
            assert.equals(60, duration)
            assert.is_true(enable)
        end)

        it("returns 0, 0, false when item not found", function()
            local start, duration, enable = _G.C_Item.GetItemCooldown(999999)
            assert.equals(0, start)
            assert.equals(0, duration)
            assert.is_false(enable)
        end)

        it("enableCooldownTimer is boolean", function()
            mock.itemCooldowns[5512] = {
                startTime = 0, duration = 0, enableCooldownTimer = true,
            }
            local _, _, enable = _G.C_Item.GetItemCooldown(5512)
            assert.equals("boolean", type(enable))
        end)

        it("converts isEnabled to enableCooldownTimer for test compat", function()
            mock.itemCooldowns[5512] = {
                startTime = 0, duration = 0, isEnabled = 1,
            }
            local _, _, enable = _G.C_Item.GetItemCooldown(5512)
            assert.is_true(enable)
        end)
    end)

    describe("FontString compliance", function()
        it("errors on SetText without font", function()
            local frame = mock.makeFrame("Frame", nil, nil)
            local fs = frame:CreateFontString(nil, "OVERLAY")
            assert.has_error(function()
                fs:SetText("test")
            end, "FontString:SetText(): Font not set")
        end)

        it("allows SetText with NumberFontNormal template", function()
            local frame = mock.makeFrame("Frame", nil, nil)
            local fs = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            assert.has_no_error(function()
                fs:SetText("test")
            end)
            assert.equals("test", fs:GetText())
        end)

        it("NumberFontNormal sets font: Fonts\\FRIZQT__.TTF, 14, OUTLINE", function()
            local frame = mock.makeFrame("Frame", nil, nil)
            local fs = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            local face, size, flags = fs:GetFont()
            assert.equals("Fonts\\FRIZQT__.TTF", face)
            assert.equals(14, size)
            assert.equals("OUTLINE", flags)
        end)

        it("allows SetText after explicit SetFont", function()
            local frame = mock.makeFrame("Frame", nil, nil)
            local fs = frame:CreateFontString(nil, "OVERLAY")
            fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
            assert.has_no_error(function()
                fs:SetText("test")
            end)
        end)
    end)

    describe("Cooldown widget compliance", function()
        it("SetCooldown stores args for test verification", function()
            local frame = mock.makeFrame("Cooldown", nil, nil)
            frame:SetCooldown(100, 30, 1)
            assert.equals(100, frame._setCooldownArgs.startTime)
            assert.equals(30, frame._setCooldownArgs.duration)
            assert.equals(1, frame._setCooldownArgs.modRate)
        end)

        it("SetCooldownFromDurationObject stores snapshot for test verification", function()
            local frame = mock.makeFrame("Cooldown", nil, nil)
            local duration = _G.C_DurationUtil.CreateDuration()
            duration:SetTimeFromStart(100, 30, 1)

            frame:SetCooldownFromDurationObject(duration, true)

            assert.equals(100, frame._setCooldownFromDurationObjectArgs.snapshot.startTime)
            assert.equals(30, frame._setCooldownFromDurationObjectArgs.snapshot.duration)
            assert.equals(1, frame._setCooldownFromDurationObjectArgs.snapshot.modRate)
            assert.is_true(frame._setCooldownFromDurationObjectArgs.clearIfZero)
        end)

        it("GetRegions returns FontString for Cooldown frames", function()
            local frame = mock.makeFrame("Cooldown", nil, nil)
            local region = frame:GetRegions()
            assert.is_truthy(region)
            assert.equals("FontString", region:GetObjectType())
        end)

        it("GetRegions returns nil for non-Cooldown frames", function()
            local frame = mock.makeFrame("Frame", nil, nil)
            local region = frame:GetRegions()
            assert.is_nil(region)
        end)

        it("SetHideCountdownNumbers stores flag", function()
            local frame = mock.makeFrame("Cooldown", nil, nil)
            frame:SetHideCountdownNumbers(true)
            assert.is_true(frame._hideCountdown)
            frame:SetHideCountdownNumbers(false)
            assert.is_false(frame._hideCountdown)
        end)

        it("countdown FontString tracks text and visibility", function()
            local frame = mock.makeFrame("Cooldown", nil, nil)
            local region = frame:GetRegions()
            region:Show()
            region:SetText("10")
            assert.equals("10", region:GetText())
            assert.is_false(region._hidden)
            region:Hide()
            assert.is_true(region._hidden)
        end)
    end)
end)
