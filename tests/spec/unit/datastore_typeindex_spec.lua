describe("DataStore typeIndex #unit #datastore", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    local function loadAddon()
        local KCDM = loader.load_addon()
        KCDM.DB.Init()
        return KCDM
    end

    it("returns empty table for unknown entry type", function()
        loadAddon()
        local result = KCDM.DataStore.GetEntriesByType("nonexistent")
        assert.are.same({}, result)
    end)

    it("returns empty table for nil type", function()
        loadAddon()
        local result = KCDM.DataStore.GetEntriesByType(nil)
        assert.are.same({}, result)
    end)

    it("returns empty table for numeric type", function()
        loadAddon()
        local result = KCDM.DataStore.GetEntriesByType(123)
        assert.are.same({}, result)
    end)

    it("indexes entries created via GetOrCreate", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.GetOrCreate("item", 22222, "player")
        KCDM.DataStore.GetOrCreate("spell", 33333, "pet")

        local spells = KCDM.DataStore.GetEntriesByType("spell")
        local count = 0
        for _ in pairs(spells) do count = count + 1 end
        assert.are.equal(2, count)

        local items = KCDM.DataStore.GetEntriesByType("item")
        local itemCount = 0
        for _ in pairs(items) do itemCount = itemCount + 1 end
        assert.are.equal(1, itemCount)
    end)

    it("does not include entries of other types", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.GetOrCreate("item", 22222, "player")

        local spells = KCDM.DataStore.GetEntriesByType("spell")
        for _, entry in pairs(spells) do
            assert.are.equal("spell", entry.type)
        end

        local items = KCDM.DataStore.GetEntriesByType("item")
        for _, entry in pairs(items) do
            assert.are.equal("item", entry.type)
        end
    end)

    it("stays in sync after Remove", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.GetOrCreate("spell", 22222, "player")

        local before = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do before = before + 1 end
        assert.are.equal(2, before)

        KCDM.DataStore.Remove("spell:22222:player")

        local after = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do after = after + 1 end
        assert.are.equal(1, after)
    end)

    it("stays in sync after Clear", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.GetOrCreate("item", 22222, "player")

        KCDM.DataStore.Clear()

        local spellCount = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do spellCount = spellCount + 1 end
        assert.are.equal(0, spellCount)

        local itemCount = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("item")) do itemCount = itemCount + 1 end
        assert.are.equal(0, itemCount)
    end)

    it("rebuilds typeIndex after LoadFromDB", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.AddEntryToGroup("spell:11111:player", db.groups[1].name)

        KCDM.DataStore.Clear()

        local spellCount = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do spellCount = spellCount + 1 end
        assert.are.equal(0, spellCount)

        KCDM.DataStore.LoadFromDB()

        spellCount = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do spellCount = spellCount + 1 end
        assert.are.equal(1, spellCount)
    end)

    it("indexes entries added via AddEntryToGroup", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()

        KCDM.DataStore.AddEntryToGroup("spell:44444:player", db.groups[1].name)

        local count = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do count = count + 1 end
        assert.are.equal(1, count)
    end)

    it("removes entries from typeIndex via RemoveEntryFromGroup", function()
        local KCDM = loadAddon()
        local db = KCDM.DB.Get()

        KCDM.DataStore.AddEntryToGroup("spell:44444:player", db.groups[1].name)

        local before = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do before = before + 1 end
        assert.are.equal(1, before)

        KCDM.DataStore.RemoveEntryFromGroup("spell:44444:player", db.groups[1].name)

        local after = 0
        for _ in pairs(KCDM.DataStore.GetEntriesByType("spell")) do after = after + 1 end
        assert.are.equal(0, after)
    end)

    it("separates entries by unit for same spell ID", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 11111, "player")
        KCDM.DataStore.GetOrCreate("spell", 11111, "pet")

        local count = 0
        for _, entry in pairs(KCDM.DataStore.GetEntriesByType("spell")) do
            count = count + 1
            assert.are.equal(11111, entry.id)
        end
        assert.are.equal(2, count)
    end)
end)
