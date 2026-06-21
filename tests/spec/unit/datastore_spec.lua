---@diagnostic disable: undefined-field
describe("DataStore runtime operations #unit", function()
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

    local function countEntries(entries)
        local count = 0
        for _ in pairs(entries) do
            count = count + 1
        end
        return count
    end

    it("returns nil for an unknown key", function()
        local KCDM = loadAddon()

        assert.is_nil(KCDM.DataStore.Get("spell:12345:player"))
    end)

    it("stores an entry with Set and retrieves it with Get", function()
        local KCDM = loadAddon()
        local key = KCDM.DataStore.CreateKey("spell", 12345, "player")
        local entry = KCDM.Entry.New("spell", 12345)
        entry.name = "Shield Slam"

        KCDM.DataStore.Set(key, entry)

        local stored = KCDM.DataStore.Get(key)
        assert.is_table(stored)
        assert.are.equal("spell", stored.type)
        assert.are.equal(12345, stored.id)
        assert.are.equal("player", stored.unit)
        assert.are.equal("Shield Slam", stored.name)
    end)

    it("overwrites an existing entry with Set", function()
        local KCDM = loadAddon()
        local key = KCDM.DataStore.CreateKey("spell", 12345, "player")

        KCDM.DataStore.Set(key, { type = "spell", id = 12345, name = "First" })
        KCDM.DataStore.Set(key, { type = "spell", id = 12345, name = "Second", charges = 2 })

        local stored = KCDM.DataStore.Get(key)
        assert.are.equal("Second", stored.name)
        assert.are.equal(2, stored.charges)
    end)

    it("removes an existing entry", function()
        local KCDM = loadAddon()
        local key = KCDM.DataStore.CreateKey("spell", 12345, "player")

        KCDM.DataStore.Set(key, { type = "spell", id = 12345, name = "Shield Slam" })
        KCDM.DataStore.Remove(key)

        assert.is_nil(KCDM.DataStore.Get(key))
    end)

    it("treats removing an unknown key as a no-op", function()
        local KCDM = loadAddon()

        KCDM.DataStore.Remove("spell:99999:player")

        assert.are.same({}, KCDM.DataStore.GetAll())
    end)

    it("returns an existing entry from GetOrCreate when the key already exists", function()
        local KCDM = loadAddon()
        local first = KCDM.DataStore.GetOrCreate("spell", 12345, "player")
        local second = KCDM.DataStore.GetOrCreate("spell", 12345, "player")

        assert.are.equal(first, second)
    end)

    it("creates a new entry from GetOrCreate for unknown keys", function()
        local KCDM = loadAddon()
        local entry = KCDM.DataStore.GetOrCreate("item", 5512, "player")

        assert.is_table(entry)
        assert.are.equal("item", entry.type)
        assert.are.equal(5512, entry.id)
        assert.are.equal("player", entry.unit)
        assert.are.equal("item:5512:player", entry.key)
    end)

    it("returns an empty table from GetAll initially", function()
        local KCDM = loadAddon()

        assert.are.same({}, KCDM.DataStore.GetAll())
    end)

    it("returns stored entries from GetAll", function()
        local KCDM = loadAddon()

        KCDM.DataStore.Set("spell:12345:player", { type = "spell", id = 12345, name = "One" })
        KCDM.DataStore.Set("item:5512:player", { type = "item", id = 5512, name = "Two" })

        local allEntries = KCDM.DataStore.GetAll()
        assert.are.equal(2, countEntries(allEntries))
        assert.are.equal("One", allEntries["spell:12345:player"].name)
        assert.are.equal("Two", allEntries["item:5512:player"].name)
    end)

    it("returns entries matching a spell id", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 12345, "player")
        KCDM.DataStore.GetOrCreate("spell", 12345, "pet")
        KCDM.DataStore.GetOrCreate("spell", 67890, "player")

        local matches = KCDM.DataStore.GetEntriesBySpellID(12345)
        assert.are.equal(2, countEntries(matches))
        assert.is_table(matches["spell:12345:player"])
        assert.is_table(matches["spell:12345:pet"])
        assert.is_nil(matches["spell:67890:player"])
    end)

    it("returns entries matching a type", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 12345, "player")
        KCDM.DataStore.GetOrCreate("item", 5512, "player")
        KCDM.DataStore.GetOrCreate("spell", 67890, "pet")

        local matches = KCDM.DataStore.GetEntriesByType("spell")
        assert.are.equal(2, countEntries(matches))
        assert.is_table(matches["spell:12345:player"])
        assert.is_table(matches["spell:67890:pet"])
        assert.is_nil(matches["item:5512:player"])
    end)

    it("clears all runtime entries", function()
        local KCDM = loadAddon()

        KCDM.DataStore.GetOrCreate("spell", 12345, "player")
        KCDM.DataStore.GetOrCreate("item", 5512, "player")
        KCDM.DataStore.Clear()

        assert.are.same({}, KCDM.DataStore.GetAll())
        assert.are.same({}, KCDM.DataStore.GetEntriesBySpellID(12345))
        assert.are.same({}, KCDM.DataStore.GetEntriesByType("spell"))
    end)

    it("creates keys with the same format as Entry.ComposeKey", function()
        local KCDM = loadAddon()
        local key = KCDM.DataStore.CreateKey("spell", 12345, "target")

        assert.are.equal(KCDM.Entry.ComposeKey("spell", 12345, "target"), key)
    end)

    it("adds a new group", function()
        local KCDM = loadAddon()
        local group = KCDM.DataStore.AddGroup("Utility")

        assert.is_table(group)
        assert.are.equal("Utility", group.name)
        assert.are.equal(2, #KCDM.DataStore.GetGroups())
    end)

    it("returns all groups", function()
        local KCDM = loadAddon()

        KCDM.DataStore.AddGroup("Utility")

        local groups = KCDM.DataStore.GetGroups()
        assert.are.equal(2, #groups)
        assert.are.equal("Main", groups[1].name)
        assert.are.equal("Utility", groups[2].name)
    end)

    it("returns a group by name", function()
        local KCDM = loadAddon()

        KCDM.DataStore.AddGroup("Utility")

        local group = KCDM.DataStore.GetGroup("Utility")
        assert.is_table(group)
        assert.are.equal("Utility", group.name)
    end)

    it("returns the new group index from CreateGroup", function()
        local KCDM = loadAddon()
        local index = KCDM.DataStore.CreateGroup("Secondary")

        assert.are.equal(2, index)
        assert.are.equal("Secondary", KCDM.DataStore.GetGroup(index).name)
    end)

    it("renames an existing group", function()
        local KCDM = loadAddon()

        KCDM.DataStore.AddGroup("Utility")
        assert.is_true(KCDM.DataStore.RenameGroup("Utility", "Renamed Utility"))

        assert.is_nil(KCDM.DataStore.GetGroup("Utility"))
        assert.are.equal("Renamed Utility", KCDM.DataStore.GetGroup("Renamed Utility").name)
    end)

    it("removes an existing group", function()
        local KCDM = loadAddon()

        KCDM.DataStore.AddGroup("Utility")
        assert.is_true(KCDM.DataStore.RemoveGroup("Utility"))

        assert.is_nil(KCDM.DataStore.GetGroup("Utility"))
        assert.are.equal(1, #KCDM.DataStore.GetGroups())
    end)

    it("adds an entry key to a group", function()
        local KCDM = loadAddon()
        local groupName = KCDM.DataStore.GetGroup(1).name

        assert.is_true(KCDM.DataStore.AddEntryToGroup("spell:12345:player", groupName))

        local group = KCDM.DataStore.GetGroup(groupName)
        assert.are.same({ "spell:12345:player" }, group.entryKeys)
        assert.is_table(KCDM.DataStore.Get("spell:12345:player"))
    end)

    it("removes an entry key from a group", function()
        local KCDM = loadAddon()
        local groupName = KCDM.DataStore.GetGroup(1).name

        KCDM.DataStore.AddEntryToGroup("spell:12345:player", groupName)
        assert.is_true(KCDM.DataStore.RemoveEntryFromGroup("spell:12345:player", groupName))

        local group = KCDM.DataStore.GetGroup(groupName)
        assert.are.same({}, KCDM.DB.Groups.GetEntryKeys(group))
        assert.is_nil(KCDM.DataStore.Get("spell:12345:player"))
    end)
end)
