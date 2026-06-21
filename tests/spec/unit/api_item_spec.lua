describe("Item API module #unit", function()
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
        it("returns ok=false for non-numeric itemID", function()
            local KCDM = loader.load_addon()
            local result = KCDM.Item.GetCooldown("invalid")

            assert(result.ok == false)
        end)

        it("returns ok=true with correct fields from the mock", function()
            local KCDM = loader.load_addon()

            mock.itemCooldowns[5512] = {
                startTime = 50,
                duration = 60,
                isEnabled = true,
            }

            local result = KCDM.Item.GetCooldown(5512)

            assert(result.ok == true)
            assert(result.startTime == 50)
            assert(result.duration == 60)
            assert(result.modRate == 1)
            assert(result.enabled == true)
            assert(result.isActive == true)
            assert(result.durationObject:GetStartTime() == 50)
            assert(result.durationObject:GetTotalDuration() == 60)
        end)

        it("handles isEnabled=false", function()
            local KCDM = loader.load_addon()

            mock.itemCooldowns[5512] = {
                startTime = 50,
                duration = 60,
                isEnabled = false,
            }

            local result = KCDM.Item.GetCooldown(5512)

            assert(result.ok == true)
            assert(result.enabled == false)
            assert(result.isActive == false)
            assert(result.durationObject:IsZero() == true)
        end)
    end)

    describe("GetInfo and derived getters", function()
        it("returns nil for non-numeric itemID", function()
            local KCDM = loader.load_addon()
            assert(KCDM.Item.GetInfo("invalid") == nil)
        end)

        it("returns item info from the mock", function()
            local KCDM = loader.load_addon()

            mock.itemNames[5512] = "Healthstone"
            mock.itemIcons[5512] = 456

            local info = KCDM.Item.GetInfo(5512)

            assert(info ~= nil)
            assert(info.itemName == "Healthstone")
            assert(info.itemTexture == 456)
        end)

        it("returns the icon by ID", function()
            local KCDM = loader.load_addon()

            mock.itemNames[5512] = "Healthstone"
            mock.itemIcons[5512] = 456

            assert(KCDM.Item.GetIconByID(5512) == 456)
        end)

        it("returns the item name by ID", function()
            local KCDM = loader.load_addon()

            mock.itemNames[5512] = "Healthstone"

            assert(KCDM.Item.GetNameByID(5512) == "Healthstone")
        end)
    end)

    describe("other item wrappers", function()
        it("returns the item spell", function()
            local KCDM = loader.load_addon()

            mock.itemSpells[5512] = "Healthstone"

            assert(KCDM.Item.GetSpell(5512) == "Healthstone")
        end)

        it("wraps C_Item.IsItemUsable", function()
            local KCDM = loader.load_addon()

            rawset(_G.C_Item, "IsUsableItem", function(itemID)
                return itemID == 5512
            end)

            assert(KCDM.Item.IsUsable(5512) == true)
        end)

        it("returns the item count from the mock", function()
            local KCDM = loader.load_addon()

            mock.itemCounts[5512] = { uses = 3 }

            assert(KCDM.Item.GetCount(5512) == 3)
        end)

        it("uses plain item count for non-special items by default", function()
            local KCDM = loader.load_addon()

            mock.itemCounts[19019] = { count = 1, uses = 7 }

            assert(KCDM.Item.GetCount(19019) == 1)
        end)

        it("marks healthstones as use-count items", function()
            local KCDM = loader.load_addon()

            assert.is_true(KCDM.Item.UsesChargesCount(5512))
            assert.is_true(KCDM.Item.UsesChargesCount(224464))
            assert.is_false(KCDM.Item.UsesChargesCount(19019))
        end)

        it("shows display count for special use items at one", function()
            local KCDM = loader.load_addon()

            assert.is_true(KCDM.Item.ShouldShowDisplayCount(5512, 1))
        end)

        it("hides display count for non-stackable normal items", function()
            local KCDM = loader.load_addon()

            mock.itemNames[19019] = "Thunderfury"
            mock.itemCounts[19019] = { count = 1 }
            rawset(_G.C_Item, "GetItemInfo", function(itemID)
                if itemID == 19019 then
                    return "Thunderfury", nil, 5, 80, 60, "Weapon", "One-Handed Swords", 1
                end
                return nil
            end)

            assert.is_false(KCDM.Item.ShouldShowDisplayCount(19019, 1))
        end)
    end)
end)
