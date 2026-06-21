describe("Spell API module #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    describe("GetCooldown", function()
        it("returns ok=false for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            local result = KCDM.Spell.GetCooldown("invalid")

            assert(result.ok == false)
        end)

        it("returns ok=false when C_Spell is missing", function()
            local KCDM = loader.load_addon()
            _G.C_Spell = nil

            local result = KCDM.Spell.GetCooldown(12345)

            assert(result.ok == false)
        end)

        it("returns ok=true with correct fields from the mock", function()
            local KCDM = loader.load_addon()

            mock.spellCooldowns[12345] = {
                startTime = 100,
                duration = 30,
                isEnabled = true,
                modRate = 1.5,
                isOnGCD = true,
                isActive = true,
            }

            local result = KCDM.Spell.GetCooldown(12345)

            assert(result.ok == true)
            assert(_G.issecretvalue(result.cooldownTiming.startTime))
            assert(_G.issecretvalue(result.cooldownTiming.duration))
            assert(_G.issecretvalue(result.cooldownTiming.modRate))
            assert(result.cooldownTiming.enabled == true)
            assert(result.cooldownTiming.isOnGCD == true)
            assert(result.cooldownTiming.isActive == true)
            -- DurationObject wraps secret start/duration internally — readable via
            -- snapshot getters which return the original secret values.
            assert(_G.issecretvalue(result.cooldownTiming.durationObject:GetStartTime()))
            assert(_G.issecretvalue(result.cooldownTiming.durationObject:GetTotalDuration()))
        end)

        it("handles isEnabled=false", function()
            local KCDM = loader.load_addon()

            mock.spellCooldowns[12345] = {
                startTime = 100,
                duration = 30,
                isEnabled = false,
                modRate = 1,
            }

            local result = KCDM.Spell.GetCooldown(12345)

            assert(result.ok == true)
            assert(result.cooldownTiming.enabled == false)
            assert(result.cooldownTiming.isActive == false)
        end)

        it("handles explicit isActive=false", function()
            local KCDM = loader.load_addon()

            mock.spellCooldowns[12345] = {
                startTime = 100,
                duration = 30,
                isEnabled = true,
                modRate = 1,
                isActive = false,
            }

            local result = KCDM.Spell.GetCooldown(12345)

            assert(result.ok == true)
            assert(result.cooldownTiming.isActive == false)
        end)
    end)

    describe("GetCharges", function()
        it("returns nil for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spell.GetCharges("invalid") == nil)
        end)

        it("returns display string from GetSpellDisplayCount", function()
            local KCDM = loader.load_addon()

            mock.spellCharges[12345] = {
                currentCharges = 2,
                maxCharges = 3,
                cooldownStartTime = 20,
                cooldownDuration = 10,
            }

            assert(KCDM.Spell.GetCharges(12345) == "2")
        end)

        it("returns display string for 0 charges", function()
            local KCDM = loader.load_addon()

            mock.spellCharges[12345] = {
                currentCharges = 0,
                maxCharges = 3,
                cooldownStartTime = 20,
                cooldownDuration = 10,
            }

            assert(KCDM.Spell.GetCharges(12345) == "0")
        end)
    end)

    describe("GetInfo and derived getters", function()
        it("returns nil for non-numeric spellID", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Spell.GetInfo("invalid") == nil)
        end)

        it("returns spell info from the mock", function()
            local KCDM = loader.load_addon()

            mock.spellNames[12345] = "Shield Slam"
            mock.spellTextures[12345] = 789

            local info = KCDM.Spell.GetInfo(12345)

            assert(info ~= nil)
            assert(info.name == "Shield Slam")
            assert(info.iconID == 789)
            assert(info.spellID == 12345)
        end)

        it("returns the spell name", function()
            local KCDM = loader.load_addon()

            mock.spellNames[12345] = "Pummel"

            assert(KCDM.Spell.GetName(12345) == "Pummel")
        end)

        it("returns the spell texture", function()
            local KCDM = loader.load_addon()

            mock.spellNames[12345] = "Charge"
            mock.spellTextures[12345] = 321

            assert(KCDM.Spell.GetTexture(12345) == 321)
        end)
    end)

    describe("other spell wrappers", function()
        it("wraps C_Spell.IsSpellInRange", function()
            local KCDM = loader.load_addon()

            rawset(_G.C_Spell, "IsSpellInRange", function(spellID, targetUnit)
                return spellID == 12345 and targetUnit == "focus"
            end)

            assert(KCDM.Spell.IsInRange(12345, "focus") == true)
        end)

        it("returns the IsSpellUsable tuple", function()
            local KCDM = loader.load_addon()

            mock.spellUsable[12345] = { usable = false, noMana = true }

            local usable, noMana = KCDM.Spell.IsUsable(12345)

            assert(usable == false)
            assert(noMana == true)
        end)

        it("wraps C_SpellBook.IsSpellKnown", function()
            local KCDM = loader.load_addon()

            mock.spellKnown[12345] = true

            assert(KCDM.Spell.IsKnown(12345, _G.Enum.SpellBookSpellBank.Player) == true)
        end)

        it("wraps C_SpellBook.FindBaseSpellByID", function()
            local KCDM = loader.load_addon()

            mock.baseSpellOverrides[12345] = 67890

            assert(KCDM.Spell.FindBaseSpellByID(67890) == 12345)
            assert(KCDM.Spell.FindBaseSpellByID(12345) == 12345)
        end)

        it("wraps C_SpellBook.FindSpellOverrideByID", function()
            local KCDM = loader.load_addon()

            rawset(_G.C_SpellBook, "FindSpellOverrideByID", function(spellID)
                if spellID == 12345 then
                    return 54321
                end
                return spellID
            end)

            assert(KCDM.Spell.FindOverrideByID(12345) == 54321)
        end)
    end)

end)
