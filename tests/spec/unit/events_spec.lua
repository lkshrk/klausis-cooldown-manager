---@diagnostic disable: duplicate-set-field
describe("Events module #unit", function()
    local Events, KCDM, mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        mock.setup()

        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()

        local addon = loader.load_addon()
        KCDM = addon
        Events = addon.Events
        if type(KCDM.DataStore) == "table" and type(KCDM.DataStore.Clear) == "function" then
            KCDM.DataStore.Clear()
        end
    end)

    describe("RequestRefresh", function()
        it("coalesces multiple calls", function()
            local timerCalls = 0
            local queuedCallback = nil
            _G.C_Timer.After = function(_, fn)
                timerCalls = timerCalls + 1
                queuedCallback = fn
            end

            local refreshCalls = 0
            local gotEntries = "unset"
            KCDM.UI = {
                Refresh = function(entries)
                    refreshCalls = refreshCalls + 1
                    gotEntries = entries
                end,
            }

            Events.RequestRefresh()
            Events.RequestRefresh()

            assert.are.equal(1, timerCalls)
            assert.is_function(queuedCallback)

            queuedCallback()

            assert.are.equal(1, refreshCalls)
            assert.is_nil(gotEntries)
        end)
    end)

    describe("RegisterRuntimeEvents", function()
        it("registers the expected runtime events", function()
            local seen = {}
            local frame = {
                RegisterEvent = function(_, event)
                    seen[#seen + 1] = event
                end,
            }

            Events.RegisterRuntimeEvents(frame)

            -- In tests, no AceBucket available, so BUCKET_EVENTS also register
            -- on the frame via the fallback path (after DIRECT_EVENTS).
            assert.are.same({
                -- DIRECT_EVENTS (registered first via registerFrameRuntimeEvents)
                "PLAYER_ENTERING_WORLD",
                "PLAYER_REGEN_ENABLED",
                "ACTIVE_TALENT_GROUP_CHANGED",
                "PLAYER_TALENT_UPDATE",
                "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
                "PLAYER_SPECIALIZATION_CHANGED",
                "PLAYER_PVP_TALENT_UPDATE",
                "TRAIT_CONFIG_UPDATED",
                "TRAIT_CONFIG_CREATED",
                "PLAYER_REGEN_DISABLED",
                "PLAYER_TARGET_CHANGED",
                "PLAYER_FOCUS_CHANGED",
                "NAME_PLATE_UNIT_ADDED",
                "NAME_PLATE_UNIT_REMOVED",
                "PLAYER_MOUNT_DISPLAY_CHANGED",
                "UNIT_ENTERED_VEHICLE",
                "UNIT_EXITED_VEHICLE",
                "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",
                "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
                "UNIT_AURA",
                "UNIT_POWER_UPDATE",
                "UNIT_MAXPOWER",
                "UNIT_HEALTH",
                "UNIT_MAXHEALTH",
                "UNIT_HEAL_PREDICTION",
                "UNIT_ABSORB_AMOUNT_CHANGED",
                "RUNE_POWER_UPDATE",
                "UNIT_SPELLCAST_START",
                "UNIT_SPELLCAST_SENT",
                "UNIT_SPELLCAST_SUCCEEDED",
                "UNIT_SPELLCAST_STOP",
                "UNIT_SPELLCAST_INTERRUPTED",
                "UNIT_SPELLCAST_FAILED",
                "UNIT_SPELLCAST_CHANNEL_START",
                "UNIT_SPELLCAST_CHANNEL_STOP",
                "UNIT_SPELLCAST_CHANNEL_UPDATE",
                "LEARNED_SPELL_IN_SKILL_LINE",
                -- BUCKET_EVENTS (fallback path, no AceBucket in tests)
                "SPELL_UPDATE_COOLDOWN",
                "SPELL_UPDATE_CHARGES",
                "ACTIONBAR_UPDATE_COOLDOWN",
                "BAG_UPDATE_COOLDOWN",
                "PLAYER_EQUIPMENT_CHANGED",
                "UNIT_PET",
                "PET_BAR_UPDATE",
                "SPELLS_CHANGED",
                "ITEM_DATA_LOAD_RESULT",
                "SPELL_DATA_LOAD_RESULT",
                "BAG_UPDATE",
            }, seen)
        end)

        it("does not register fallback frame events twice", function()
            local seen = {}
            local frame = {
                RegisterEvent = function(_, event)
                    seen[#seen + 1] = event
                end,
            }

            Events.RegisterRuntimeEvents(frame)
            local firstCount = #seen

            Events.RegisterRuntimeEvents(frame)

            assert.are.equal(firstCount, #seen)
        end)
    end)

    describe("OnEvent", function()
        it("clears harmful target aura timing on PLAYER_REGEN_ENABLED", function()
            local mockDuration = require("tests.mocks.init").makeDurationObject(99)
            local entry = KCDM.DataStore.GetOrCreate("spell", 12345, "player")

            KCDM.CDMBridge.SetSpellAuraInfo(12345, true, false)
            KCDM.CDMBridge.SetSpellToAura(12345, "nameplate4", 99)
            KCDM.CDMBridge.SetSpellActive(12345, true)
            mock.override_aura_duration({
                nameplate4 = {
                    [99] = mockDuration,
                },
            })

            _G.C_Spell.IsSpellHelpful = function()
                return false
            end

            local before = entry:GetCooldown()
            assert.is_true(before.isAuraTiming)

            Events.OnEvent({}, "PLAYER_REGEN_ENABLED")

            local after = entry:GetCooldown()
            assert.is_false(after.isAuraTiming == true)
        end)

        it("clears harmful anchor aura state on PLAYER_REGEN_ENABLED", function()
            local entry = KCDM.DataStore.GetOrCreate("spell", 980, "player")
            entry._anchorUnit = "mouseover"

            _G.C_Spell.IsSpellHelpful = function()
                return false
            end

            KCDM.AuraCache.OnUnitAura("mouseover", {
                addedAuras = {
                    {
                        spellId = 980,
                        auraInstanceID = 7,
                        isFromPlayerOrPlayerPet = true,
                        applications = 1,
                    },
                },
            })

            local beforeRecord, beforeKind = entry:GetActiveAura()
            assert.is_not_nil(beforeRecord)
            assert.are.equal("anchor", beforeKind)

            Events.OnEvent({}, "PLAYER_REGEN_ENABLED")

            assert.is_nil(entry:GetActiveAura())
        end)

        it("preserves helpful self buffs on PLAYER_REGEN_ENABLED", function()
            local entry = KCDM.DataStore.GetOrCreate("spell", 777, "player")

            _G.C_Spell.IsSpellHelpful = function()
                return true
            end

            KCDM.AuraCache.OnUnitAura("player", {
                addedAuras = {
                    {
                        spellId = 777,
                        auraInstanceID = 3,
                        isFromPlayerOrPlayerPet = true,
                        applications = 1,
                    },
                },
            })

            local beforeRecord, beforeKind = entry:GetActiveAura()
            assert.is_not_nil(beforeRecord)
            assert.are.equal("self", beforeKind)

            Events.OnEvent({}, "PLAYER_REGEN_ENABLED")

            local afterRecord, afterKind = entry:GetActiveAura()
            assert.is_not_nil(afterRecord)
            assert.are.equal("self", afterKind)
        end)

        it("stores spell cooldown and charges in DataStore on update events", function()
            KCDM.SpellIndex = {
                GetInstance = function() return {
                    HasCharges = function(_, spellID) return spellID == 12345 end
                } end
            }

            KCDM.DB = {
                Get = function() return nil end,
                Groups = {
                    GetAll = function()
                        return {
                            {
                                classEntries = {
                                    ["WARRIOR"] = {
                                        "spell:12345:player",
                                    },
                                },
                            },
                        }
                    end,
                    GetEntryKeys = function(group)
                        return (group.classEntries and group.classEntries["WARRIOR"]) or {}
                    end,
                },
                GetSourcePetSpellbook = function()
                    return false
                end,
            }

            KCDM.DataStore.PopulateFromDB()

            _G.C_Spell.GetSpellCooldown = function()
                return {
                    startTime = 25,
                    duration = 6,
                    modRate = 1.25,
                }
            end

            _G.C_Spell.GetSpellCharges = function()
                return {
                    currentCharges = 2,
                    maxCharges = 3,
                    cooldownStartTime = 25,
                    cooldownDuration = 6,
                    chargeModRate = 1.25,
                }
            end

            Events.OnEvent({}, "SPELL_UPDATE_COOLDOWN")
            Events.OnEvent({}, "SPELL_UPDATE_CHARGES")

            local entry = KCDM.DataStore.Get("spell:12345:player")
            assert.is_table(entry)
            assert.are.equal(25, entry.startTime)
            assert.are.equal(6, entry.duration)
            assert.are.equal(1.25, entry.modRate)
            assert.are.equal("2", entry.charges)
            assert.is_false(entry.isGlowing)
        end)

        it("tracks glow state in DataStore and preserves IsSpellGlowing", function()
            Events.OnEvent({}, "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 67890)

            local entry = KCDM.DataStore.Get("spell:67890:player")
            assert.is_table(entry)
            assert.is_true(entry.isGlowing)
            assert.is_true(Events.IsSpellGlowing(67890))

            Events.OnEvent({}, "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 67890)
            assert.is_false(entry.isGlowing)
            assert.is_false(Events.IsSpellGlowing(67890))
        end)

        it("updates tracked item entries in DataStore on bag cooldown events", function()
            KCDM.DB = {
                Get = function() return nil end,
                Groups = {
                    GetAll = function()
                        return {
                            {
                                classEntries = {
                                    ["WARRIOR"] = {
                                        "item:5512:player",
                                    },
                                },
                            },
                        }
                    end,
                    GetEntryKeys = function(group)
                        return (group.classEntries and group.classEntries["WARRIOR"]) or {}
                    end,
                },
                GetSourcePetSpellbook = function()
                    return false
                end,
            }

            KCDM.DataStore.PopulateFromDB()

            _G.C_Item.GetItemCooldown = function()
                return 10, 30, true
            end
            _G.C_Item.GetItemCount = function()
                return 5
            end

            Events.OnEvent({}, "BAG_UPDATE_COOLDOWN")

            local entry = KCDM.DataStore.Get("item:5512:player")
            assert.is_table(entry)
            assert.are.equal(10, entry.startTime)
            assert.are.equal(30, entry.duration)
            assert.are.equal(1, entry.modRate)
            assert.are.equal(5, entry.charges)
        end)

        it("updates tracked item entries to zero stacks on bag cooldown events", function()
            KCDM.DB = {
                Get = function() return nil end,
                Groups = {
                    GetAll = function()
                        return {
                            {
                                classEntries = {
                                    ["WARRIOR"] = {
                                        "item:5512:player",
                                    },
                                },
                            },
                        }
                    end,
                    GetEntryKeys = function(group)
                        return (group.classEntries and group.classEntries["WARRIOR"]) or {}
                    end,
                },
                GetSourcePetSpellbook = function()
                    return false
                end,
            }

            KCDM.DataStore.PopulateFromDB()
            local entry = KCDM.DataStore.Get("item:5512:player")
            entry:UpdateCharges(5)

            _G.C_Item.GetItemCooldown = function()
                return 0, 0, false
            end
            _G.C_Item.GetItemCount = function()
                return 0
            end

            Events.OnEvent({}, "BAG_UPDATE_COOLDOWN")

            assert.is_table(entry)
            assert.are.equal(0, entry.charges)
        end)

        it("handles PLAYER_SPECIALIZATION_CHANGED only for player unit", function()
            local applyCalls = 0
            KCDM.Profile = {
                ApplyProfile = function()
                    applyCalls = applyCalls + 1
                end,
                GetCurrentSpecID = function()
                    return 2
                end,
                GetCurrentSpecName = function()
                    return "Fury"
                end,
            }

            KCDM.db = {
                GetCurrentProfile = function()
                    return "Default"
                end,
                profiles = {
                    Default = {},
                    Spec2Profile = {},
                },
                global = {
                    specProfilesEnabled = true,
                    specProfileMap = {
                        ["2"] = "Spec2Profile",
                    },
                },
            }

            Events.OnEvent({}, "PLAYER_SPECIALIZATION_CHANGED", "target")
            Events.OnEvent({}, "PLAYER_SPECIALIZATION_CHANGED", "player")

            assert.are.equal(1, applyCalls)
        end)

        describe("UNIT_AURA dispatch", function()
            it("dispatches addedAuras to AuraEventHandler and populates AuraCache", function()
                local entry = KCDM.DataStore.GetOrCreate("spell", 123, "player")

                local updateInfo = {
                    addedAuras = {
                        {
                            spellId = 123,
                            auraInstanceID = 1,
                            isFromPlayerOrPlayerPet = true,
                            applications = 1,
                            expirationTime = 100.5,
                            duration = 50.0,
                        }
                    },
                    updatedAuraInstanceIDs = {},
                    removedAuraInstanceIDs = {},
                }

                Events.OnEvent({}, "UNIT_AURA", "target", updateInfo)

                -- AuraCache should now have the aura for "target" unit
                local AuraCache = KCDM.AuraCache
                assert.is_not_nil(AuraCache)
                local record = AuraCache.FindPlayerAuraOnTarget(123)
                assert.is_not_nil(record)
                assert.are.equal(1, record.auraInstanceID)
                -- Entry queries CDMBridge for target debuffs
                KCDM.CDMBridge.SetSpellActive(123, true)
                assert.is_true(entry:HasActiveAura())
            end)

            it("does not crash when updateInfo is nil", function()
                -- Should dispatch safely without error
                assert.has_no_error(function()
                    Events.OnEvent({}, "UNIT_AURA", "target", nil)
                end)
            end)

            it("does not error when spell is not tracked", function()
                -- updateInfo references a spell (999) that has no entry in DataStore
                local updateInfo = {
                    addedAuras = {
                        {
                            spellId = 999,
                            auraInstanceID = 5,
                            isFromPlayerOrPlayerPet = true,
                            applications = 1,
                            expirationTime = 200.0,
                            duration = 30.0,
                        }
                    },
                    updatedAuraInstanceIDs = {},
                    removedAuraInstanceIDs = {},
                }

                assert.has_no_error(function()
                    Events.OnEvent({}, "UNIT_AURA", "target", updateInfo)
                end)
            end)
        end)
    end)

    describe("table pooling", function()
        it("does not leak entries between consecutive updateSpellEntries calls", function()
            KCDM.DB = {
                Get = function() return nil end,
                Groups = {
                    GetAll = function()
                        return {
                            { classEntries = { ["WARRIOR"] = {} } },
                        }
                    end,
                    GetEntryKeys = function(group)
                        return (group.classEntries and group.classEntries["WARRIOR"]) or {}
                    end,
                },
                GetSourcePetSpellbook = function() return false end,
            }
            KCDM.DataStore.PopulateFromDB()
            KCDM.DataStore.GetOrCreate("spell", 11111, "player")

            KCDM.SpellIndex = {
                GetInstance = function() return { HasCharges = function() return false end } end
            }

            _G.C_Spell.GetSpellCooldown = function(id)
                if id == 11111 then
                    return { startTime = 10, duration = 5, modRate = 1 }
                end
                return nil
            end
            _G.C_Spell.GetSpellCharges = function() return nil end

            Events.OnEvent({}, "SPELL_UPDATE_COOLDOWN")

            local entry = KCDM.DataStore.Get("spell:11111:player")
            assert.is_table(entry)
            assert.are.equal(10, entry.startTime)

            KCDM.DataStore.Clear()
            KCDM.DataStore.GetOrCreate("item", 22222, "player")

            Events.OnEvent({}, "BAG_UPDATE_COOLDOWN")

            local leakedSpell = KCDM.DataStore.Get("spell:11111:player")
            assert.is_nil(leakedSpell,
                "pooled table must not leak spell entry into item update path")
        end)
    end)

    describe("spec change handlers", function()
        it("OnSpecializationChanged rebuilds SpecFilter cache and refreshes config list", function()
            local rebuildCalls = 0
            local refreshCalls = 0

            local realSpecFilter = KCDM.SpecFilter
            KCDM.SpecFilter = {
                RebuildCache = function() rebuildCalls = rebuildCalls + 1 end,
                IsVisibleForCurrentSpec = function() return true end,
            }

            KCDM.Config = KCDM.Config or {}
            KCDM.Config._internal = KCDM.Config._internal or {}
            local realRefresh = KCDM.Config._internal.RefreshConfigUI
            KCDM.Config._internal.RefreshConfigUI = function()
                refreshCalls = refreshCalls + 1
            end

            Events.OnEvent({}, "PLAYER_SPECIALIZATION_CHANGED", "player")

            assert.are.equal(1, rebuildCalls,
                "PLAYER_SPECIALIZATION_CHANGED must rebuild the SpecFilter cache")
            assert.are.equal(1, refreshCalls,
                "PLAYER_SPECIALIZATION_CHANGED must refresh config UI")

            -- non-player unit is ignored
            Events.OnEvent({}, "PLAYER_SPECIALIZATION_CHANGED", "party1")
            assert.are.equal(1, rebuildCalls)
            assert.are.equal(1, refreshCalls)

            KCDM.SpecFilter = realSpecFilter
            KCDM.Config._internal.RefreshConfigUI = realRefresh
        end)

        it("talent-change events rebuild SpecFilter cache (out of combat)", function()
            local rebuildCalls = 0
            local refreshCalls = 0

            local realSpecFilter = KCDM.SpecFilter
            KCDM.SpecFilter = {
                RebuildCache = function() rebuildCalls = rebuildCalls + 1 end,
                IsVisibleForCurrentSpec = function() return true end,
            }

            KCDM.Config = KCDM.Config or {}
            KCDM.Config._internal = KCDM.Config._internal or {}
            local realRefresh = KCDM.Config._internal.RefreshConfigUI
            KCDM.Config._internal.RefreshConfigUI = function()
                refreshCalls = refreshCalls + 1
            end

            local realInCombatLockdown = _G.InCombatLockdown
            _G.InCombatLockdown = function() return false end

            Events.OnEvent({}, "TRAIT_CONFIG_UPDATED")
            assert.are.equal(1, rebuildCalls)
            assert.are.equal(1, refreshCalls)

            Events.OnEvent({}, "ACTIVE_TALENT_GROUP_CHANGED")
            assert.are.equal(2, rebuildCalls)
            assert.are.equal(2, refreshCalls)

            -- In combat: talent handler bails early, no rebuild
            _G.InCombatLockdown = function() return true end
            Events.OnEvent({}, "TRAIT_CONFIG_UPDATED")
            assert.are.equal(2, rebuildCalls)
            assert.are.equal(2, refreshCalls)

            _G.InCombatLockdown = realInCombatLockdown
            KCDM.SpecFilter = realSpecFilter
            KCDM.Config._internal.RefreshConfigUI = realRefresh
        end)
    end)
end)
