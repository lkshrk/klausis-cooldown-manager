---@diagnostic disable: undefined-global, undefined-field
describe("Profile module policy #unit #profile", function()
    local mock, loader, Profile, KCDM
    local addonPath = "addon"

    local function bootstrapProfileFacade()
        loader.reset_addon()
        mock.reset()

        _G.KCDM = _G.KCDM or {}
        _G.KCDM.ProfileInternal = {
            Validation = { Bind = function() end },
            ProfileStore = { Bind = function() end },
            Codec = { Bind = function() end },
            SpecMapping = { Bind = function() end },
        }

        dofile(addonPath .. "/Libs/LibDeflate.lua")
        dofile(addonPath .. "/Libs/LibSerialize.lua")
        dofile(addonPath .. "/Core/Loader.lua")
        dofile(addonPath .. "/Core/Data/Entry.lua")
        dofile(addonPath .. "/Profile/Shared.lua")
        dofile(addonPath .. "/Profile/Defaults.lua")
        dofile(addonPath .. "/Profile/Validation.lua")
        dofile(addonPath .. "/Profile.lua")

        KCDM = _G.KCDM
        Profile = KCDM.Profile
        KCDM.db = {
            keys = {},
            sv = {},
            defaults = {},
            parent = {},
            profiles = {
                Default = {
                    version = 5,
                    locked = false,
                    config = { iconSize = 36 },
                    groups = { { name = "Main", classEntries = { ["WARRIOR"] = {} } } },
                    activeGroupIndex = 1,
                },
                TestProfile = {
                    version = 5,
                    locked = true,
                    config = { iconSize = 42 },
                    groups = { { name = "Other", classEntries = { ["WARRIOR"] = {} } } },
                    activeGroupIndex = 1,
                },
            },
            profile = {
                version = 10,
                locked = true,
                config = Profile.GetDefaultProfile().config,
                groups = { { name = "Main", classEntries = { ["WARRIOR"] = {} } } },
                activeGroupIndex = 1,
            },
        }
    end

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        bootstrapProfileFacade()
    end)

    describe("public facade contract", function()
        it("exposes validation API methods", function()
            assert.is_table(Profile)
            assert.is_function(Profile.GetDefaultProfile)
            assert.is_function(Profile.ValidateProfile)
            assert.is_function(Profile.OnProfileDeleted)
        end)

        it("returns split resource bar defaults", function()
            local defaultProfile = Profile.GetDefaultProfile()

            assert.are.equal(23, defaultProfile.version)
            assert.is_table(defaultProfile.primaryResourceBar)
            assert.is_table(defaultProfile.secondaryResourceBar)
            assert.is_table(defaultProfile.healthBar)
            assert.is_table(defaultProfile.castBar)
            assert.is_false(defaultProfile.primaryResourceBar.enabled)
            assert.is_false(defaultProfile.secondaryResourceBar.enabled)
            assert.is_false(defaultProfile.healthBar.enabled)
            assert.is_false(defaultProfile.primaryResourceBar.useClassColor)
            assert.is_true(defaultProfile.secondaryResourceBar.useClassColor)
            assert.is_false(defaultProfile.healthBar.useClassColor)
            assert.are.equal("currentMax", defaultProfile.primaryResourceBar.text.main.labelFormat)
            assert.is_nil(defaultProfile.secondaryResourceBar.text.main.labelFormat)
            assert.are.equal("currentMax", defaultProfile.healthBar.text.main.labelFormat)
            assert.are.equal("CENTER", defaultProfile.primaryResourceBar.text.main.point)
            assert.are.equal("RIGHT", defaultProfile.secondaryResourceBar.text.additional.point)
            assert.are.equal("CENTER", defaultProfile.healthBar.text.main.point)
            assert.are.equal("disabled", defaultProfile.healthBar.absorb.mode)
            assert.are.equal("Solid", defaultProfile.healthBar.absorb.texture)
            assert.are.equal("none", defaultProfile.primaryResourceBar.text.additional.labelFormat)
            assert.are.equal("none", defaultProfile.secondaryResourceBar.text.additional.labelFormat)
            assert.are.equal("none", defaultProfile.healthBar.text.additional.labelFormat)
            assert.are.equal(30, defaultProfile.castBar.height)
            assert.are.equal("LEFT", defaultProfile.castBar.text.spellName.point)
            assert.are.equal("RIGHT", defaultProfile.castBar.text.castTime.point)
        end)

        it("treats import/export APIs as unsupported until codec boundary binds them", function()
            assert.is_nil(Profile.ImportProfile)
            assert.is_nil(Profile.ExportProfile)
            assert.is_nil(Profile.GetImportedProfileName)
        end)
    end)

    describe("migration policy", function()
        it("migrates saved legacy profile one time and is idempotent on second pass", function()
            local legacyProfile = {
                version = 5,
                locked = false,
                activeGroupIndex = 1,
                config = {
                    iconSize = 44,
                    procEffect = "legacy_proc",
                    autocastEffect = "legacy_auto",
                    periodicTracking = {
                        { type = "spell", id = 123 },
                    },
                },
                resourceBar = {
                    enabled = true,
                    width = 245,
                    labelFormat = "percentage",
                },
                groups = {
                    {
                        name = "Migrated",
                        entryKeys = { "spell:111:player", "pet:222" },
                    },
                },
                sources = { petSpellbook = true },
            }

            local firstPass, firstFixes = Profile.ValidateProfile(legacyProfile)
            assert.is_table(firstFixes)
            assert.are.equal(23, firstPass.version)
            assert.is_nil(firstPass.sources)
            assert.is_nil(firstPass.resourceBar)
            assert.are.same({ "spell:111:player", "spell:222:pet" }, firstPass.groups[1].classEntries.WARRIOR)
            assert.are.equal("legacy_proc", firstPass.config.misc.procEffect)
            assert.are.equal("legacy_auto", firstPass.config.misc.autocastEffect)
            assert.are.equal("player", firstPass.config.periodicTracking[1].unit)
            assert.is_false(firstPass.primaryResourceBar.enabled)
            assert.is_false(firstPass.primaryResourceBar.useClassColor)
            assert.is_true(firstPass.secondaryResourceBar.enabled)
            assert.is_true(firstPass.secondaryResourceBar.useClassColor)
            assert.is_false(firstPass.healthBar.enabled)
            assert.is_false(firstPass.healthBar.useClassColor)
            assert.are.equal(245, firstPass.secondaryResourceBar.width)
            assert.are.equal("percentage", firstPass.secondaryResourceBar.text.main.labelFormat)
            assert.are.equal("none", firstPass.secondaryResourceBar.text.additional.labelFormat)

            local libSerialize = _G.LibStub("LibSerialize")
            if type(libSerialize) ~= "table" then
                error("LibSerialize unavailable in test harness")
            end
            local beforeSecond = libSerialize:Serialize(firstPass)

            local secondPass, secondFixes = Profile.ValidateProfile(firstPass)
            assert.are.equal(firstPass, secondPass)
            assert.is_nil(secondFixes)

            local afterSecond = libSerialize:Serialize(secondPass)
            assert.are.equal(beforeSecond, afterSecond)
        end)

        it("migrates old primary bar color defaults to power-color mode", function()
            local profile = Profile.GetDefaultProfile()
            profile.version = 12
            profile.primaryResourceBar.useClassColor = true
            profile.primaryResourceBar.foregroundColor = { 0.6, 0.2, 0.9, 1.0 }

            local migrated, fixes = Profile.ValidateProfile(profile)

            assert.are.equal(23, migrated.version)
            assert.is_false(migrated.primaryResourceBar.useClassColor)
            assert.is_nil(migrated.primaryResourceBar.foregroundColor)
            assert.is_truthy(fixes)
        end)

        it("canonicalizes castBar text sub-config and removes obsolete shared text position fields", function()
            local profile = Profile.GetDefaultProfile()
            profile.castBar = {
                text = {
                    point = "CENTER",
                    relativePoint = "CENTER",
                    offsetX = 99,
                    offsetY = 88,
                },
            }

            local migrated, fixes = Profile.ValidateProfile(profile)

            assert.is_truthy(fixes)
            assert.is_nil(migrated.castBar.text.point)
            assert.is_nil(migrated.castBar.text.relativePoint)
            assert.is_nil(migrated.castBar.text.offsetX)
            assert.is_nil(migrated.castBar.text.offsetY)
            assert.are.equal("LEFT", migrated.castBar.text.spellName.point)
            assert.are.equal("RIGHT", migrated.castBar.text.castTime.point)
        end)

        it("rewrites aura entries to spell entries in groups during v21 migration", function()
            local profileWithAuras = {
                version = 9,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    periodicTracking = {},
                    chargeTracking = {},
                },
                groups = {
                    {
                        name = "Test",
                        classEntries = {
                            ["WARRIOR"] = {
                                "spell:123:player",
                                "aura:456:player",
                                "item:789:player",
                                "aura:999:pet",
                            },
                        },
                    },
                },
            }

            local migrated, fixes = Profile.ValidateProfile(profileWithAuras)
            assert.is_table(fixes)
            assert.are.equal(23, migrated.version)
            assert.are.same({
                "spell:123:player",
                "spell:456:player",
                "item:789:player",
                "spell:999:pet",
            }, migrated.groups[1].classEntries.WARRIOR)
        end)

        it("dedups aura-to-spell collision during v21 migration", function()
            local profileWithCollision = {
                version = 9,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    periodicTracking = {},
                    chargeTracking = {},
                },
                groups = {
                    {
                        name = "Test",
                        classEntries = {
                            ["WARRIOR"] = {
                                "spell:456:player",
                                "aura:456:player",
                            },
                        },
                    },
                },
            }

            local migrated = Profile.ValidateProfile(profileWithCollision)
            assert.are.same({ "spell:456:player" }, migrated.groups[1].classEntries.WARRIOR)
        end)

        it("removes auraMappings and seenAuras during v10 migration", function()
            local profileWithAuraData = {
                version = 9,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    auraMappings = { [123] = 456 },
                    periodicTracking = {},
                    chargeTracking = {},
                },
                seenAuras = { [123] = { name = "Test Aura" } },
                groups = {},
            }

            local migrated, fixes = Profile.ValidateProfile(profileWithAuraData)
            assert.is_table(fixes)
            assert.is_nil(migrated.config.auraMappings)
            assert.is_nil(migrated.seenAuras)
        end)

        it("rewrites aura-prefixed charge tracking targets to spell during v21 migration", function()
            local profileWithAuraChargeTracking = {
                version = 9,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    periodicTracking = {},
                    chargeTracking = {
                        ["spell:123:player"] = "spell:456:player",
                        ["spell:789:player"] = "aura:999:player",
                    },
                },
                groups = {},
            }

            local migrated, fixes = Profile.ValidateProfile(profileWithAuraChargeTracking)
            assert.is_table(fixes)
            assert.are.same({
                ["spell:123:player"] = "spell:456:player",
                ["spell:789:player"] = "spell:999:player",
            }, migrated.config.chargeTracking)
        end)

        it("rewrites aura-typed periodicTracking entries to spell during v21 migration", function()
            local profileWithAuraPeriodic = {
                version = 9,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    periodicTracking = {
                        { type = "spell", id = 123, unit = "player" },
                        { type = "aura", id = 456, unit = "player" },
                        { type = "item", id = 789, unit = "player" },
                    },
                    chargeTracking = {},
                },
                groups = {},
            }

            local migrated, fixes = Profile.ValidateProfile(profileWithAuraPeriodic)
            assert.is_table(fixes)
            assert.are.equal(3, #migrated.config.periodicTracking)
            assert.are.same({ type = "spell", id = 123, unit = "player" }, migrated.config.periodicTracking[1])
            assert.are.same({ type = "spell", id = 456, unit = "player" }, migrated.config.periodicTracking[2])
            assert.are.same({ type = "item", id = 789, unit = "player" }, migrated.config.periodicTracking[3])
        end)

        it("migrates to v11 with buff text configuration", function()
            local profileWithoutBuffText = {
                version = 10,
                locked = true,
                activeGroupIndex = 1,
                config = {
                    iconSize = 35,
                    text = {
                        cooldown = {},
                        charges = {},
                    },
                },
                groups = {},
            }

            local migrated, fixes = Profile.ValidateProfile(profileWithoutBuffText)
            assert.is_table(fixes)
            assert.are.equal(23, migrated.version)
            assert.is_table(migrated.config.text.buff)
            assert.are.equal(1.0, migrated.config.text.buff.color.r)
            assert.are.equal(0.72, migrated.config.text.buff.color.g)
            assert.are.equal(0.22, migrated.config.text.buff.color.b)
            assert.are.equal(1.0, migrated.config.text.buff.color.a)
            assert.are.equal(14, migrated.config.text.buff.fontSize)
            assert.are.equal("OUTLINE", migrated.config.text.buff.fontFlags)
        end)

        it("returns default profile for malformed legacy roots", function()
            local malformedRoots = {
                "legacy",
                42,
                true,
                function() end,
            }

            for _, malformed in ipairs(malformedRoots) do
                local result, fixes = Profile.ValidateProfile(malformed)
                assert.is_table(result)
            assert.are.equal(23, result.version)
                assert.are.same({ "root" }, fixes)
            end
        end)
    end)

    describe("unsupported legacy payload behavior", function()
        it("does not auto-normalize duplicate import naming without codec/profile-store boundaries", function()
            assert.is_nil(Profile.ImportProfile)
            assert.is_nil(Profile.ExportProfile)
        end)

        it("rejects unsupported legacy payload flows by exposing no import entrypoint", function()
            assert.is_nil(Profile.ImportProfile)
            assert.is_nil(Profile.GetImportedProfileName)
        end)
    end)

    describe("import validation boundary", function()
        local function bootstrapWithCodec()
            loader.reset_addon()
            mock.reset()

            _G.KCDM = _G.KCDM or {}
            _G.KCDM.ProfileInternal = {
                Validation = { Bind = function() end },
                ProfileStore = { Bind = function() end },
                Codec = { Bind = function() end },
                SpecMapping = { Bind = function() end },
            }

            dofile(addonPath .. "/Libs/LibDeflate.lua")
            dofile(addonPath .. "/Libs/LibSerialize.lua")
            dofile(addonPath .. "/Core/Loader.lua")
            dofile(addonPath .. "/Core/Data/Entry.lua")
            dofile(addonPath .. "/Profile/Shared.lua")
            dofile(addonPath .. "/Profile/Defaults.lua")
            dofile(addonPath .. "/Profile/Validation.lua")
            dofile(addonPath .. "/Profile/Codec.lua")
            dofile(addonPath .. "/Profile.lua")

            KCDM = _G.KCDM
            Profile = KCDM.Profile

            local Codec = KCDM.ProfileInternal and KCDM.ProfileInternal.Codec
            if type(Codec) == "table" and type(Codec.Bind) == "function" then
                Codec.Bind()
            end

            KCDM.db = {
                keys = {},
                sv = {},
                defaults = {},
                parent = {},
                profiles = {
                    Default = Profile.GetDefaultProfile(),
                },
                profile = Profile.GetDefaultProfile(),
            }
        end

        before_each(function()
            bootstrapWithCodec()
        end)

        it("validates and migrates legacy payload on import", function()
            local legacyProfile = {
                version = 5,
                locked = false,
                activeGroupIndex = 1,
                config = {
                    iconSize = 44,
                    procEffect = "legacy_proc",
                },
                groups = {
                    {
                        name = "Migrated",
                        entryKeys = { "spell:111:player" },
                    },
                },
            }

            local exported, exportErr = Profile.ExportProfile("Default")
            assert.is_nil(exportErr)
            assert.is_string(exported)

            local LibSerialize = _G.LibStub("LibSerialize")
            local LibDeflate = _G.LibStub("LibDeflate")
            local serialized = LibSerialize:Serialize({ n = "LegacyImport", d = legacyProfile })
            local compressed = LibDeflate:CompressDeflate(serialized)
            local encoded = LibDeflate:EncodeForPrint(compressed)
            local legacyExportStr = "!KCDM1!" .. encoded

            local imported, importErr = Profile.ImportProfile(legacyExportStr, "LegacyImport")
            assert.is_nil(importErr)
            assert.is_table(imported)
            assert.are.equal(23, imported.version)
            assert.are.equal("legacy_proc", imported.config.misc.procEffect)
            assert.is_table(imported.groups[1].classEntries)
        end)

        it("rejects malformed profile with explicit error", function()
            local malformedPayloads = { "not a table", 42, true }

            local LibSerialize = _G.LibStub("LibSerialize")
            local LibDeflate = _G.LibStub("LibDeflate")

            for _, malformed in ipairs(malformedPayloads) do
                local serialized = LibSerialize:Serialize({ n = "BadProfile", d = malformed })
                local compressed = LibDeflate:CompressDeflate(serialized)
                local encoded = LibDeflate:EncodeForPrint(compressed)
                local badExportStr = "!KCDM1!" .. encoded

                local imported, importErr = Profile.ImportProfile(badExportStr, "BadProfile")
                assert.is_nil(imported)
                assert.is_string(importErr)
                assert.are.equal("Malformed profile: unsupported structure", importErr)
            end
        end)

        it("remains idempotent when re-importing already migrated profile", function()
            local modernProfile = Profile.GetDefaultProfile()

            local LibSerialize = _G.LibStub("LibSerialize")
            local LibDeflate = _G.LibStub("LibDeflate")
            local serialized = LibSerialize:Serialize({ n = "ModernImport", d = modernProfile })
            local compressed = LibDeflate:CompressDeflate(serialized)
            local encoded = LibDeflate:EncodeForPrint(compressed)
            local exportStr = "!KCDM1!" .. encoded

            local firstImport, firstErr = Profile.ImportProfile(exportStr, "ModernImport")
            assert.is_nil(firstErr)
            assert.is_table(firstImport)

            local firstSerialized = LibSerialize:Serialize(firstImport)

            local secondImport, secondErr = Profile.ImportProfile(exportStr, "ModernImport2")
            assert.is_nil(secondErr)
            assert.is_table(secondImport)

            local secondSerialized = LibSerialize:Serialize(secondImport)
            assert.are.equal(firstSerialized, secondSerialized)
        end)
    end)
end)
