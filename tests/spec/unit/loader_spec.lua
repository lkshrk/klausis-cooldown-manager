describe("Loader module #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("creates a new table for unknown module names", function()
        local KCDM = loader.load_addon()

        assert(KCDM.FreshModule == nil)

        local moduleTable = KCDM.Module("FreshModule")

        assert(type(moduleTable) == "table")
        assert(moduleTable == KCDM.FreshModule)
        assert(next(moduleTable) == nil)
    end)

    it("returns the same table when called for an existing module", function()
        local KCDM = loader.load_addon()

        local first = KCDM.Module("SingletonModule")
        local second = KCDM.Module("SingletonModule")

        assert(first == second)
    end)

    it("preserves existing data on an existing module table", function()
        local KCDM = loader.load_addon()
        local existing = {
            value = 42,
            nested = { enabled = true },
        }

        KCDM.PreservedModule = existing

        local result = KCDM.Module("PreservedModule")

        assert(existing == result)
        assert(result.value == 42)
        assert(result.nested.enabled == true)
    end)

    it("returns an empty table for an unknown module without crashing", function()
        local KCDM = loader.load_addon()
        local ok, result = pcall(KCDM.Module, "UnknownModule")

        assert(ok == true)
        assert(type(result) == "table")
        assert(next(result) == nil)
    end)

    it("exposes expected top-level keys after the addon loads", function()
        local KCDM = loader.load_addon()

        assert(type(KCDM.Module) == "function")
        assert(type(KCDM.DB) == "table")
        assert(type(KCDM.Events) == "table")
        assert(type(KCDM.Entry) == "table")
        assert(type(KCDM.DataStore) == "table")
        assert(type(KCDM.Duration) == "table")
        assert(type(KCDM.Error) == "table")
        assert(type(KCDM.Utils) == "table")
        assert(type(KCDM.ApiService) == "table")
        assert(type(KCDM.Query) == "table")
        assert(type(KCDM.SpellIndex) == "table")
        assert(type(KCDM.Visibility) == "table")
        assert(type(KCDM.UI) == "table")
        assert(type(KCDM.Config) == "table")
        assert(type(KCDM.Profile) == "table")
        assert(type(KCDM.StockCDM) == "table")
        assert(type(KCDM.Autocomplete) == "table")
        assert(type(KCDM.AuraService) == "table")
        assert(type(KCDM.Slash) == "table")
    end)
end)
