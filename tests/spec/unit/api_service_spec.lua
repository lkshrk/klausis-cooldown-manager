describe("ApiService facade #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    describe("spell facades", function()
        it("delegates GetSpellCooldown to KCDM.Spell.GetCooldown", function()
            local KCDM = loader.load_addon()

            mock.spellCooldowns[12345] = {
                startTime = 100,
                duration = 30,
                isEnabled = true,
                modRate = 1.25,
                isOnGCD = true,
                isActive = true,
            }

            local result = KCDM.ApiService.GetSpellCooldown(12345)

            assert(result.ok == true)
            -- Secret-on contract: scalar timings are opaque; only non-secret
            -- bool fields are directly comparable.
            assert(_G.issecretvalue(result.cooldownTiming.startTime))
            assert(_G.issecretvalue(result.cooldownTiming.duration))
            assert(_G.issecretvalue(result.cooldownTiming.modRate))
            assert(result.cooldownTiming.enabled == true)
            assert(result.cooldownTiming.isOnGCD == true)
            assert(result.cooldownTiming.isActive == true)
        end)

        it("delegates GetSpellCharges to KCDM.Spell.GetCharges", function()
            local KCDM = loader.load_addon()

            mock.spellCharges[12345] = {
                currentCharges = 2,
                maxCharges = 3,
                cooldownStartTime = 40,
                cooldownDuration = 12,
            }

            assert(KCDM.ApiService.GetSpellCharges(12345) == "2")
        end)

        it("returns ok=false for invalid spell cooldown input", function()
            local KCDM = loader.load_addon()
            local result = KCDM.ApiService.GetSpellCooldown(nil)

            assert(result.ok == false)
        end)
    end)

    describe("item facades", function()
        it("delegates GetItemCooldown to KCDM.Item.GetCooldown", function()
            local KCDM = loader.load_addon()

            mock.itemCooldowns[5512] = {
                startTime = 25,
                duration = 90,
                isEnabled = true,
            }

            local result = KCDM.ApiService.GetItemCooldown(5512)

            assert(result.ok == true)
            assert(result.startTime == 25)
            assert(result.duration == 90)
            assert(result.modRate == 1)
            assert(result.enabled == true)
            assert(result.isActive == true)
        end)

        it("delegates GetItemInfo to KCDM.Item.GetInfo", function()
            local KCDM = loader.load_addon()

            mock.itemNames[5512] = "Healthstone"
            mock.itemIcons[5512] = 456

            local result = KCDM.ApiService.GetItemInfo(5512)

            assert(result ~= nil)
            assert(result.itemName == "Healthstone")
            assert(result.itemTexture == 456)
        end)
    end)

    describe("spellbook facades", function()
        it("returns spellbook skill line count", function()
            local KCDM = loader.load_addon()

            rawset(_G.C_SpellBook, "GetNumSpellBookSkillLines", function()
                return 4
            end)

            assert(KCDM.ApiService.GetNumSpellBookSkillLines() == 4)
        end)

        it("delegates ResolveSpellBookSpellID to KCDM.Spellbook", function()
            local KCDM = loader.load_addon()

            assert(KCDM.ApiService.ResolveSpellBookSpellID(nil, { spellID = 12345 }) == 12345)
        end)
    end)

    describe("container facades", function()
        it("delegates GetContainerNumSlots to KCDM.Container.GetNumSlots", function()
            local KCDM = loader.load_addon()

            mock.containerBags[0] = {
                [1] = { iconFileID = 111 },
                [3] = { iconFileID = 333 },
            }

            assert(KCDM.ApiService.GetContainerNumSlots(0) == 3)
        end)
    end)

    describe("UnitExists", function()
        it("returns false when no target exists", function()
            local KCDM = loader.load_addon()

            assert(KCDM.ApiService.UnitExists("target") == false)
        end)

        it("returns true when UnitExists returns true", function()
            local KCDM = loader.load_addon()

            rawset(_G, "UnitExists", function(unit)
                return unit == "target"
            end)

            assert(KCDM.ApiService.UnitExists("target") == true)
        end)
    end)
end)
