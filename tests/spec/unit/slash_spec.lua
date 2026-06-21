describe("Slash module #unit", function()
    local Slash, DB, Debug, mock, loader

    local function setPrintHandler(handler)
        rawset(_G, "print", handler)
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()

        local addon = loader.load_addon()
        DB = addon.DB
        Slash = addon.Slash
        Debug = addon.Debug
        DB.Init()
    end)

    describe("Init", function()
        it("registers slash handlers only once across repeated calls", function()
            Slash.Init()

            local firstHandler = _G.SlashCmdList.ANYCDM
            local firstKcdm = _G.SLASH_ANYCDM1

            Slash.Init()

            assert.are.equal(firstHandler, _G.SlashCmdList.ANYCDM)
            assert.are.equal(firstKcdm, _G.SLASH_ANYCDM1)
            assert.is_nil(_G.SLASH_ANYCDM2)
            assert.is_nil(_G.SLASH_ANYCDM3)
            assert.is_true(Slash._isInitialized)
        end)
    end)

    describe("Handle", function()
        it("adds spell entries", function()
            Slash.Handle("add spell 12345")

            local entries = DB.Groups.GetEntries(1)
            assert.are.equal(1, #entries)
            assert.are.equal("spell", entries[1].type)
            assert.are.equal(12345, entries[1].id)
            assert.are.equal("player", entries[1].unit)
        end)

        it("adds pet spell entries", function()
            Slash.Handle("add spell 12345 unit=pet")

            local entries = DB.Groups.GetEntries(1)
            assert.are.equal(1, #entries)
            assert.are.equal("spell", entries[1].type)
            assert.are.equal(12345, entries[1].id)
            assert.are.equal("pet", entries[1].unit)
        end)

        it("adds item entries", function()
            Slash.Handle("add item 5512")

            local entries = DB.Groups.GetEntries(1)
            assert.are.equal(1, #entries)
            assert.are.equal("item", entries[1].type)
            assert.are.equal(5512, entries[1].id)
            assert.are.equal("player", entries[1].unit)
        end)

        it("removes entries by index", function()
            DB.Groups.AddEntry(1, "spell", 12345, "player")

            Slash.Handle("remove 1")

            assert.are.equal(0, #DB.Groups.GetEntries(1))
        end)

        it("lists entries", function()
            DB.Groups.AddEntry(1, "spell", 12345, "player")
            DB.Groups.AddEntry(1, "item", 5512, "player")

            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("list")

            assert.are.same("KCDM: 1: spell 12345 unit=player", output[1])
            assert.are.same("KCDM: 2: item 5512 unit=player", output[2])
        end)

        it("toggles lock and unlock", function()
            Slash.Handle("lock")
            assert.is_true(DB.Get().locked)

            Slash.Handle("unlock")
            assert.is_false(DB.Get().locked)
        end)

        it("updates config iconSize", function()
            Slash.Handle("config iconSize 48")

            assert.are.equal(48, DB.Get().config.iconSize)
        end)

        it("rejects deprecated showCharges config key", function()
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("config showCharges off")

            assert.is_nil(DB.Get().config.showCharges)
            assert.are.same("KCDM: usage: /kcdm config iconSize|padding <value>", output[1])
        end)

        it("shows usage for invalid commands", function()
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("add spell nope")

            assert.are.same("KCDM: usage: /kcdm add spell <spellID> [unit=player|pet]", output[1])
        end)

        it("prints known cache count with 'known' command", function()
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("known")

            assert.are.equal(1, #output)
            assert.is_truthy(output[1]:find("Known spells cache"))
        end)

        it("clears known cache with 'known refresh'", function()
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("known refresh")

            assert.are.same("KCDM: known cache cleared", output[1])
        end)

        it("reports combat block for 'known refresh'", function()
            _G.InCombatLockdown = function()
                return true
            end

            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("known refresh")

            assert.are.same("KCDM: cannot clear known cache in combat", output[1])
        end)

        it("reports combat block for 'index rescan'", function()
            _G.InCombatLockdown = function()
                return true
            end

            local spellIndex = KCDM.SpellIndex:Instance()
            spellIndex.cacheBuilt = true

            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("index rescan")

            assert.are.same("KCDM: cannot rescan in combat", output[1])
            assert.is_true(spellIndex.cacheBuilt)
        end)

        it("shows spell known status with 'known <spellID>'", function()
            mock.spellNames[12345] = "Test Spell"
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Slash.Handle("known 12345")

            local hasSpellLine = false
            local hasIsKnownLine = false
            for _, line in ipairs(output) do
                if line:find("Test Spell") then
                    hasSpellLine = true
                end
                if line:find("IsKnown") then
                    hasIsKnownLine = true
                end
            end
            assert.is_true(hasSpellLine)
            assert.is_true(hasIsKnownLine)
        end)
    end)

    describe("Debug.Log", function()
        it("outputs nothing when isEnabled is false", function()
            Debug.SetEnabled(false)
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Debug.Log("test message")

            assert.are.equal(0, #output)
        end)

        it("outputs message when isEnabled is true", function()
            Debug.SetEnabled(true)
            local output = {}
            setPrintHandler(function(message)
                output[#output + 1] = message
            end)

            Debug.Log("test message")

            assert.are.equal(1, #output)
            assert.is_truthy(output[1]:find("test message"))
            assert.is_truthy(output[1]:find("%[KCDM%]"))
        end)
    end)
end)
