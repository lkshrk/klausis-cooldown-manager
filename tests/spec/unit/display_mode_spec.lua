-- displayMode refactor: Entry + DataStore classification + slash override.
---@diagnostic disable: undefined-field
describe("displayMode refactor #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    -- Group A: Entry.displayMode field + IsMaintenance() helper ---------------
    describe("Entry defaults and IsMaintenance()", function()
        it("initializes displayMode to 'cooldown'", function()
            local KCDM = loader.load_addon()
            local entry = KCDM.Entry.New("spell", 12345)
            assert.are.equal("cooldown", entry.displayMode)
        end)

        it("IsMaintenance() returns false for default entry", function()
            local KCDM = loader.load_addon()
            local entry = KCDM.Entry.New("spell", 12345)
            assert.is_false(entry:IsMaintenance())
        end)

        it("IsMaintenance() returns true when displayMode='maintenance'", function()
            local KCDM = loader.load_addon()
            local entry = KCDM.Entry.New("spell", 12345)
            entry.displayMode = "maintenance"
            assert.is_true(entry:IsMaintenance())
        end)

        it("IsMaintenance() returns false for any non-'maintenance' string", function()
            local KCDM = loader.load_addon()
            local entry = KCDM.Entry.New("spell", 12345)
            entry.displayMode = "cooldown"
            assert.is_false(entry:IsMaintenance())
            entry.displayMode = "auto"
            assert.is_false(entry:IsMaintenance())
            entry.displayMode = nil
            assert.is_false(entry:IsMaintenance())
        end)
    end)

    -- Group B: DataStore.ClassifyDisplayMode ---------------------------------
    describe("DataStore.ClassifyDisplayMode", function()
        it("returns 'cooldown' for item type", function()
            local KCDM = loader.load_addon()
            assert.are.equal("cooldown", KCDM.DataStore.ClassifyDisplayMode("item", 5512))
        end)

        it("returns 'cooldown' when CDMBridge has no data", function()
            local KCDM = loader.load_addon()
            assert.are.equal("cooldown", KCDM.DataStore.ClassifyDisplayMode("spell", 12345))
        end)

        it("returns 'maintenance' when hasAura=true and selfAura=false", function()
            local KCDM = loader.load_addon()
            KCDM.CDMBridge.SetSpellAuraInfo(980, true, false)
            assert.are.equal("maintenance", KCDM.DataStore.ClassifyDisplayMode("spell", 980))
        end)

        it("returns 'cooldown' when hasAura=false", function()
            local KCDM = loader.load_addon()
            KCDM.CDMBridge.SetSpellAuraInfo(100, false, false)
            assert.are.equal("cooldown", KCDM.DataStore.ClassifyDisplayMode("spell", 100))
        end)

        it("returns 'cooldown' when selfAura=true (offensive/defensive CD)", function()
            local KCDM = loader.load_addon()
            KCDM.CDMBridge.SetSpellAuraInfo(200, true, true)
            assert.are.equal("cooldown", KCDM.DataStore.ClassifyDisplayMode("spell", 200))
        end)

        it("returns 'cooldown' for crowd-control spells", function()
            local KCDM = loader.load_addon()
            KCDM.CDMBridge.SetSpellAuraInfo(300, true, false)
            _G.C_Spell.IsSpellCrowdControl = function(id) return id == 300 end
            assert.are.equal("cooldown", KCDM.DataStore.ClassifyDisplayMode("spell", 300))
            _G.C_Spell.IsSpellCrowdControl = nil
        end)
    end)

    -- Group C: Auto-classify on entry creation --------------------------------
    describe("AddEntryToGroup auto-classification", function()
        local function addEntry(KCDM, entryType, id, unit)
            KCDM.DB.Groups.AddEntry(1, entryType, id, unit)
            return (select(2, next(KCDM.DataStore.GetEntriesBySpellID(id))))
        end

        it("sets displayMode='maintenance' for DoT-style spell at creation", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()
            KCDM.CDMBridge.SetSpellAuraInfo(980, true, false)

            local entry = addEntry(KCDM, "spell", 980, "player")
            assert.is_table(entry)
            assert.are.equal("maintenance", entry.displayMode)
        end)

        it("sets displayMode='cooldown' for offensive CD at creation", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()
            KCDM.CDMBridge.SetSpellAuraInfo(200, true, true)

            local entry = addEntry(KCDM, "spell", 200, "player")
            assert.are.equal("cooldown", entry.displayMode)
        end)

        it("sets displayMode='cooldown' for item regardless of CDM state", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()

            local entry = addEntry(KCDM, "item", 5512, "player")
            assert.are.equal("cooldown", entry.displayMode)
        end)
    end)

    -- Group D: ClassifyAllEntries (spec swap / post-PopulateAuraInfo) ---------
    describe("DataStore.ClassifyAllEntries", function()
        local function loadEntry(KCDM, entryType, id, unit)
            KCDM.DB.Groups.AddEntry(1, entryType, id, unit)
            return (select(2, next(KCDM.DataStore.GetEntriesBySpellID(id))))
        end

        it("reclassifies all runtime entries using current CDM data", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()
            -- Add entry when CDM has no data → classified as "cooldown"
            local entry = loadEntry(KCDM, "spell", 980, "player")
            assert.are.equal("cooldown", entry.displayMode)

            -- CDM data now available (simulates PopulateAuraInfo post-login)
            KCDM.CDMBridge.SetSpellAuraInfo(980, true, false)
            KCDM.DataStore.ClassifyAllEntries()

            assert.are.equal("maintenance", entry.displayMode)
        end)

        it("flips 'maintenance' → 'cooldown' when CDM data changes", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()
            KCDM.CDMBridge.SetSpellAuraInfo(980, true, false)
            local entry = loadEntry(KCDM, "spell", 980, "player")
            assert.are.equal("maintenance", entry.displayMode)

            -- Spec swap: spell no longer has aura in new spec
            KCDM.CDMBridge.SetSpellAuraInfo(980, false, false)
            KCDM.DataStore.ClassifyAllEntries()

            assert.are.equal("cooldown", entry.displayMode)
        end)

        it("overwrites slash-command override on reclassify", function()
            local KCDM = loader.load_addon()
            KCDM.DB.Init()
            KCDM.CDMBridge.SetSpellAuraInfo(980, true, false)
            local entry = loadEntry(KCDM, "spell", 980, "player")

            entry.displayMode = "cooldown"  -- simulate user override
            KCDM.DataStore.ClassifyAllEntries()

            assert.are.equal("maintenance", entry.displayMode)
        end)
    end)

    -- Group E: Slash command /kcdm displaymode --------------------------------
    describe("/kcdm displaymode", function()
        local function setEntry(KCDM, spellID, hasAura, selfAura)
            KCDM.DB.Init()
            KCDM.CDMBridge.SetSpellAuraInfo(spellID, hasAura, selfAura)
            KCDM.DB.Groups.AddEntry(1, "spell", spellID, "player")
            local entries = KCDM.DataStore.GetEntriesBySpellID(spellID)
            return (select(2, next(entries)))
        end

        it("forces displayMode='maintenance' with 'maintenance' arg", function()
            local KCDM = loader.load_addon()
            local entry = setEntry(KCDM, 100, false, false)
            assert.are.equal("cooldown", entry.displayMode)

            KCDM.Slash.Handle("displaymode 100 maintenance")
            assert.are.equal("maintenance", entry.displayMode)
        end)

        it("forces displayMode='cooldown' with 'cooldown' arg", function()
            local KCDM = loader.load_addon()
            local entry = setEntry(KCDM, 200, true, false)
            assert.are.equal("maintenance", entry.displayMode)

            KCDM.Slash.Handle("displaymode 200 cooldown")
            assert.are.equal("cooldown", entry.displayMode)
        end)

        it("reclassifies entry with 'auto' arg", function()
            local KCDM = loader.load_addon()
            local entry = setEntry(KCDM, 300, true, false)
            entry.displayMode = "cooldown"  -- simulate prior override

            KCDM.Slash.Handle("displaymode 300 auto")
            assert.are.equal("maintenance", entry.displayMode)
        end)

        it("rejects invalid mode argument", function()
            local KCDM = loader.load_addon()
            local entry = setEntry(KCDM, 400, true, false)
            local before = entry.displayMode

            KCDM.Slash.Handle("displaymode 400 banana")
            assert.are.equal(before, entry.displayMode)
        end)

        it("does not persist override to SavedVariables", function()
            local KCDM = loader.load_addon()
            local entry = setEntry(KCDM, 500, true, false)

            KCDM.Slash.Handle("displaymode 500 cooldown")
            assert.are.equal("cooldown", entry.displayMode)

            local db = KCDM.DB.Get()
            local opts = db.entryOptions and db.entryOptions["spell:500:player"]
            if opts then
                assert.is_nil(opts.displayMode)
                assert.is_nil(opts.isMaintenance)
            end
        end)
    end)

    -- Group F: Validation v21 migration --------------------------------------
    describe("v21 migration", function()
        it("strips persisted isMaintenance from entryOptions", function()
            local KCDM = loader.load_addon()
            local Profile = KCDM.Profile

            local legacy = {
                version = 20,
                locked = true,
                activeGroupIndex = 1,
                config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
                groups = { { name = "Main", classEntries = {} } },
                entryOptions = {
                    ["spell:100:player"] = { isMaintenance = true },
                    ["spell:200:player"] = { isMaintenance = false, somethingElse = "keep" },
                },
            }

            local migrated = Profile.ValidateProfile(legacy)
            assert.are.equal(23, migrated.version)
            -- Entry with only isMaintenance → table dropped entirely
            assert.is_nil(migrated.entryOptions["spell:100:player"])
            -- Entry with other fields → isMaintenance stripped, table kept
            assert.is_table(migrated.entryOptions["spell:200:player"])
            assert.is_nil(migrated.entryOptions["spell:200:player"].isMaintenance)
            assert.are.equal("keep", migrated.entryOptions["spell:200:player"].somethingElse)
        end)

        it("strips persisted displayMode from entryOptions", function()
            local KCDM = loader.load_addon()
            local Profile = KCDM.Profile

            local legacy = {
                version = 20,
                locked = true,
                activeGroupIndex = 1,
                config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
                groups = { { name = "Main", classEntries = {} } },
                entryOptions = {
                    ["spell:300:player"] = { displayMode = "maintenance" },
                },
            }

            local migrated = Profile.ValidateProfile(legacy)
            assert.are.equal(23, migrated.version)
            assert.is_nil(migrated.entryOptions["spell:300:player"])
        end)

        it("clears _needsMaintenanceMigration flag", function()
            local KCDM = loader.load_addon()
            local Profile = KCDM.Profile

            local legacy = {
                version = 20,
                locked = true,
                activeGroupIndex = 1,
                config = { iconSize = 35, periodicTracking = {}, chargeTracking = {} },
                groups = { { name = "Main", classEntries = {} } },
                _needsMaintenanceMigration = true,
            }

            local migrated = Profile.ValidateProfile(legacy)
            assert.is_nil(migrated._needsMaintenanceMigration)
        end)
    end)
end)
