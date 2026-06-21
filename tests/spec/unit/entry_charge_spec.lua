describe("Entry charge mapping #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("resolves tracked buff by 3-part source key", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            ["spell:196277:pet"] = "spell:296553:player",
        }

        local resolved = KCDM.Entry.ResolveChargeTrackingKey("spell:196277:pet")
        assert.are.equal("spell:296553:player", resolved)
    end)

    it("does not resolve numeric legacy mappings", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            [196277] = 296553,
        }

        local resolved = KCDM.Entry.ResolveChargeTrackingKey("spell:196277:player")
        assert.is_nil(resolved)
    end)

    it("does not resolve legacy player source keys", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            ["spell:196277:player"] = "spell:296553:player",
        }

        local resolved = KCDM.Entry.ResolveChargeTrackingKey("player:196277:player")
        assert.is_nil(resolved)
    end)

    it("does not resolve self-mapping to avoid loop", function()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()

        local db = KCDM.DB.Get()
        db.config.chargeTracking = {
            ["spell:100:player"] = "spell:100:player",
        }

        local resolved = KCDM.Entry.ResolveChargeTrackingKey("spell:100:player")
        assert.is_nil(resolved)
    end)

    describe("WouldChargeTrackingCreateCycle", function()
        it("returns true when source equals target", function()
            local KCDM = loader.load_addon()
            local cycle = KCDM.Entry.WouldChargeTrackingCreateCycle({}, "spell:1:player", "spell:1:player")
            assert.is_true(cycle)
        end)

        it("returns false for unrelated source/target", function()
            local KCDM = loader.load_addon()
            local cycle = KCDM.Entry.WouldChargeTrackingCreateCycle(
                { ["spell:10:player"] = "spell:20:player" },
                "spell:1:player",
                "spell:2:player"
            )
            assert.is_false(cycle)
        end)

        it("detects direct A→B then B→A cycle", function()
            local KCDM = loader.load_addon()
            local mappings = { ["spell:1:player"] = "spell:2:player" }
            -- Adding spell:2 → spell:1 would form cycle.
            local cycle = KCDM.Entry.WouldChargeTrackingCreateCycle(mappings, "spell:2:player", "spell:1:player")
            assert.is_true(cycle)
        end)

        it("detects transitive A→B→C→A cycle", function()
            local KCDM = loader.load_addon()
            local mappings = {
                ["spell:1:player"] = "spell:2:player",
                ["spell:2:player"] = "spell:3:player",
            }
            -- Adding spell:3 → spell:1 would form cycle.
            local cycle = KCDM.Entry.WouldChargeTrackingCreateCycle(mappings, "spell:3:player", "spell:1:player")
            assert.is_true(cycle)
        end)

        it("allows chain extension that does not loop", function()
            local KCDM = loader.load_addon()
            local mappings = {
                ["spell:1:player"] = "spell:2:player",
            }
            -- Adding spell:2 → spell:3 is a simple chain, no cycle.
            local cycle = KCDM.Entry.WouldChargeTrackingCreateCycle(mappings, "spell:2:player", "spell:3:player")
            assert.is_false(cycle)
        end)

        it("handles nil/non-string args gracefully", function()
            local KCDM = loader.load_addon()
            assert.is_false(KCDM.Entry.WouldChargeTrackingCreateCycle(nil, "spell:1:player", "spell:2:player"))
            assert.is_false(KCDM.Entry.WouldChargeTrackingCreateCycle({}, nil, "spell:2:player"))
            assert.is_false(KCDM.Entry.WouldChargeTrackingCreateCycle({}, "spell:1:player", nil))
        end)
    end)
end)
