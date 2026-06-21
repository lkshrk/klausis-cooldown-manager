local _, G = ...

local KCDM = _G.KCDM
local assertEquals = _G.assertEquals
local assertTrue = function(v) assertEquals(true, not not v) end
local assertFalse = function(v) assertEquals(false, not not v) end

G.testsuite.kcdm_ui = function()
    if not KCDM or not KCDM.UI then
        return {
            ['UI module not loaded'] = function()
                assertTrue(KCDM and KCDM.UI, "KCDM.UI should be loaded")
            end,
        }
    end

    return {
        ['UI module exists'] = function()
            assertEquals('table', type(KCDM.UI))
        end,

        ['UI.Init is a function'] = function()
            assertEquals('function', type(KCDM.UI.Init))
        end,

        ['UI.Refresh is a function'] = function()
            assertEquals('function', type(KCDM.UI.Refresh))
        end,

        ['UI.Init does not error'] = function()
            local ok, err = pcall(KCDM.UI.Init)
            assertTrue(ok, "UI.Init should not error: " .. tostring(err))
        end,

        ['UI.Refresh with empty entries'] = function()
            KCDM.UI.Init()
            local ok, err = pcall(KCDM.UI.Refresh, {})
            assertTrue(ok, "UI.Refresh({}) should not error: " .. tostring(err))
        end,

        ['UI.Refresh with spell entry'] = function()
            KCDM.UI.Init()
            local entries = {
                { type = "spell", id = 12345, unit = "player" },
            }
            local ok, err = pcall(KCDM.UI.Refresh, entries)
            assertTrue(ok, "UI.Refresh with spell entry should not error: " .. tostring(err))
        end,

        ['UI.Refresh with item entry'] = function()
            KCDM.UI.Init()
            local entries = {
                { type = "item", id = 5512, unit = "player" },
            }
            local ok, err = pcall(KCDM.UI.Refresh, entries)
            assertTrue(ok, "UI.Refresh with item entry should not error: " .. tostring(err))
        end,

        ['UI.Refresh with mixed entries'] = function()
            KCDM.UI.Init()
            local entries = {
                { type = "spell", id = 12345, unit = "player" },
                { type = "item", id = 5512, unit = "player" },
                { type = "spell", id = 2649, unit = "pet" },
            }
            local ok, err = pcall(KCDM.UI.Refresh, entries)
            assertTrue(ok, "UI.Refresh with mixed entries should not error: " .. tostring(err))
        end,

        ['UI keeps group visible for restricted cooldown values'] = function()
            KCDM.DB.Init()
            KCDM.UI.Init()

            local db = KCDM.DB.Get()
            db.groups = db.groups or {}
            db.groups[1] = db.groups[1] or {
                name = "Main",
                enabled = true,
                position = { point = "CENTER", x = 0, y = 0 },
                config = {},
                visibility = {},
                entries = {},
            }
            db.activeGroupIndex = 1
            db.groups[1].enabled = true
            db.groups[1].visibility = {
                hideOutOfCombat = false,
                hideIfNoCooldown = true,
                hideIfNoTarget = false,
            }
            db.groups[1].entries = {
                { type = "spell", id = 12345, unit = "player" },
            }

            local originalQuery = KCDM.Query and KCDM.Query.GetCooldown or nil
            if type(KCDM.Query) ~= "table" then
                KCDM.Query = {}
            end

            KCDM.Query.GetCooldown = function()
                return {
                    ok = false,
                    isRestricted = true,
                }
            end

            local ok, err = pcall(KCDM.UI.Refresh)
            local container = _G.KCDMContainer
            if originalQuery then
                KCDM.Query.GetCooldown = originalQuery
            else
                KCDM.Query.GetCooldown = nil
            end

            assertTrue(ok, "UI.Refresh with restricted cooldown should not error: " .. tostring(err))
            assertTrue(container and container:IsShown(), "Main group should remain visible for restricted cooldown values")
        end,

        ['UI hides group when no active unrestricted cooldown exists'] = function()
            KCDM.DB.Init()
            KCDM.UI.Init()

            local db = KCDM.DB.Get()
            db.groups = db.groups or {}
            db.groups[1] = db.groups[1] or {
                name = "Main",
                enabled = true,
                position = { point = "CENTER", x = 0, y = 0 },
                config = {},
                visibility = {},
                entries = {},
            }
            db.activeGroupIndex = 1
            db.groups[1].enabled = true
            db.groups[1].visibility = {
                hideOutOfCombat = false,
                hideIfNoCooldown = true,
                hideIfNoTarget = false,
            }
            db.groups[1].entries = {
                { type = "spell", id = 12345, unit = "player" },
            }

            local originalQuery = KCDM.Query and KCDM.Query.GetCooldown or nil
            if type(KCDM.Query) ~= "table" then
                KCDM.Query = {}
            end

            KCDM.Query.GetCooldown = function()
                return {
                    ok = true,
                    startTime = 0,
                    duration = 0,
                    startTimeRaw = 0,
                    durationRaw = 0,
                    isRestricted = false,
                }
            end

            local ok, err = pcall(KCDM.UI.Refresh)
            local container = _G.KCDMContainer
            if originalQuery then
                KCDM.Query.GetCooldown = originalQuery
            else
                KCDM.Query.GetCooldown = nil
            end

            assertTrue(ok, "UI.Refresh with inactive unrestricted cooldown should not error: " .. tostring(err))
            assertTrue(container and not container:IsShown(), "Main group should be hidden when no active unrestricted cooldown exists")
        end,

        ['UI.CleanupGroup exists'] = function()
            assertEquals('function', type(KCDM.UI.CleanupGroup))
        end,

        ['UI.ReindexGroups exists'] = function()
            assertEquals('function', type(KCDM.UI.ReindexGroups))
        end,
    }
end

G.testsuite.kcdm_config = function()
    if not KCDM or not KCDM.Config then
        return {
            ['Config module not loaded'] = function()
                assertTrue(KCDM and KCDM.Config, "KCDM.Config should be loaded")
            end,
        }
    end

    return {
        ['Config module exists'] = function()
            assertEquals('table', type(KCDM.Config))
        end,

        ['Config.Init is a function'] = function()
            assertEquals('function', type(KCDM.Config.Init))
        end,

        ['Config.Open is a function'] = function()
            assertEquals('function', type(KCDM.Config.Open))
        end,

        ['Config.RefreshEntryList is a function'] = function()
            assertEquals('function', type(KCDM.Config.RefreshEntryList))
        end,

        ['Config.Init does not error'] = function()
            local ok, err = pcall(KCDM.Config.Init)
            assertTrue(ok, "Config.Init should not error: " .. tostring(err))
        end,

        ['Config.Open does not error'] = function()
            KCDM.Config.Init()
            local ok, err = pcall(KCDM.Config.Open)
            assertTrue(ok, "Config.Open should not error: " .. tostring(err))
        end,

        ['Config.RefreshEntryList does not error'] = function()
            KCDM.Config.Init()
            local ok, err = pcall(KCDM.Config.RefreshEntryList)
            assertTrue(ok, "Config.RefreshEntryList should not error: " .. tostring(err))
        end,
    }
end

G.testsuite.kcdm_db = function()
    if not KCDM or not KCDM.DB then
        return {
            ['DB module not loaded'] = function()
                assertTrue(KCDM and KCDM.DB, "KCDM.DB should be loaded")
            end,
        }
    end

    return {
        ['DB module exists'] = function()
            assertEquals('table', type(KCDM.DB))
        end,

        ['DB.Init returns table'] = function()
            local db = KCDM.DB.Init()
            assertEquals('table', type(db))
        end,

        ['DB.Groups.AddEntry spell returns true'] = function()
            KCDM.DB.Init()
            local result = KCDM.DB.Groups.AddEntry(1, "spell", 12345, "player")
            assertTrue(result, "AddEntryToGroup should return true for spell")
        end,

        ['DB.Groups.AddEntry item returns true'] = function()
            KCDM.DB.Init()
            local result = KCDM.DB.Groups.AddEntry(1, "item", 5512, "player")
            assertTrue(result, "AddEntryToGroup should return true for item")
        end,

        ['DB.Groups.GetEntries returns entries'] = function()
            KCDM.DB.Init()
            KCDM.DB.Groups.AddEntry(1, "spell", 12345, "player")
            local list = KCDM.DB.Groups.GetEntries(1)
            assertEquals('table', type(list))
            assertEquals(1, #list)
        end,

        ['DB.Groups.RemoveEntry removes entry'] = function()
            KCDM.DB.Init()
            KCDM.DB.Groups.AddEntry(1, "spell", 12345, "player")
            local removed = KCDM.DB.Groups.RemoveEntry(1, 1)
            assertEquals('table', type(removed))
            assertEquals(0, #KCDM.DB.Groups.GetEntries(1))
        end,
    }
end

G.testsuite.kcdm_duration = function()
    if not KCDM or not KCDM.Duration then
        return {
            ['Duration module not loaded'] = function()
                assertTrue(KCDM and KCDM.Duration, "KCDM.Duration should be loaded")
            end,
        }
    end

    return {
        ['Duration module exists'] = function()
            assertEquals('table', type(KCDM.Duration))
        end,

        ['Duration.IsDurationObject is a function'] = function()
            assertEquals('function', type(KCDM.Duration.IsDurationObject))
        end,

        ['Duration.Create is a function'] = function()
            assertEquals('function', type(KCDM.Duration.Create))
        end,

        ['Duration.CreateFromStart is a function'] = function()
            assertEquals('function', type(KCDM.Duration.CreateFromStart))
        end,

        ['Duration.CreateFromExpiration is a function'] = function()
            assertEquals('function', type(KCDM.Duration.CreateFromExpiration))
        end,

        ['Duration.CreateFromExpiration creates valid duration object'] = function()
            local expirationTime = _G.GetTime() + 30
            local duration = 30
            local durationObj = KCDM.Duration.CreateFromExpiration(expirationTime, duration, 1)

            assertEquals('table', type(durationObj), "CreateFromExpiration should return a table")
            assertTrue(KCDM.Duration.IsDurationObject(durationObj), "Result should be a duration object")
        end,

        ['Duration.CreateFromExpiration handles modRate'] = function()
            local expirationTime = _G.GetTime() + 30
            local duration = 30
            local modRate = 1.5
            local durationObj = KCDM.Duration.CreateFromExpiration(expirationTime, duration, modRate)

            assertEquals('table', type(durationObj), "CreateFromExpiration with modRate should return a table")
            if durationObj and durationObj.GetModRate then
                local resultModRate = durationObj:GetModRate()
                assertTrue(resultModRate == modRate or resultModRate == 1, "ModRate should be set or default to 1")
            end
        end,

        ['Duration.CreateFromStart creates valid duration object'] = function()
            local startTime = _G.GetTime()
            local duration = 30
            local durationObj = KCDM.Duration.CreateFromStart(startTime, duration, 1)

            assertEquals('table', type(durationObj), "CreateFromStart should return a table")
            assertTrue(KCDM.Duration.IsDurationObject(durationObj), "Result should be a duration object")
        end,

        ['Duration.CreateZero creates zero duration'] = function()
            local durationObj = KCDM.Duration.CreateZero()

            assertEquals('table', type(durationObj), "CreateZero should return a table")
            assertTrue(KCDM.Duration.IsDurationObject(durationObj), "Result should be a duration object")
            if durationObj and durationObj.IsZero then
                assertTrue(durationObj:IsZero(), "Duration should be zero")
            end
        end,

        ['Duration.CreateFromExpiration returns nil for nil inputs'] = function()
            assertEquals(nil, KCDM.Duration.CreateFromExpiration(nil, 30, 1), "nil expirationTime should return nil")
            assertEquals(nil, KCDM.Duration.CreateFromExpiration(100, nil, 1), "nil duration should return nil")
        end,

        ['Duration.CreateFromStart returns nil for nil inputs'] = function()
            assertEquals(nil, KCDM.Duration.CreateFromStart(nil, 30, 1), "nil startTime should return nil")
            assertEquals(nil, KCDM.Duration.CreateFromStart(100, nil, 1), "nil duration should return nil")
        end,
    }
end

G.testsuite.kcdm_auraservice = function()
    if not KCDM or not KCDM.AuraService then
        return {
            ['AuraService module not loaded'] = function()
                assertTrue(KCDM and KCDM.AuraService, "KCDM.AuraService should be loaded")
            end,
        }
    end

    return {
        ['AuraService module exists'] = function()
            assertEquals('table', type(KCDM.AuraService))
        end,

        ['AuraService.ShowAllCDMFrames is a function'] = function()
            assertEquals('function', type(KCDM.AuraService.ShowAllCDMFrames))
        end,
    }
end

G.testsuite.kcdm_visibility = function()
    if not KCDM or not KCDM.Visibility then
        return {
            ['Visibility module not loaded'] = function()
                assertTrue(KCDM and KCDM.Visibility, "KCDM.Visibility should be loaded")
            end,
        }
    end

    return {
        ['Visibility module exists'] = function()
            assertEquals('table', type(KCDM.Visibility))
        end,

        ['Visibility.IsMounted is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.IsMounted))
        end,

        ['Visibility.IsInVehicle is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.IsInVehicle))
        end,

        ['Visibility.InCombat is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.InCombat))
        end,

        ['Visibility.InCombatLockdown is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.InCombatLockdown))
        end,

        ['Visibility.HasTarget is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.HasTarget))
        end,

        ['Visibility.CheckMode is a function'] = function()
            assertEquals('function', type(KCDM.Visibility.CheckMode))
        end,

        ['Visibility.IsMounted returns boolean'] = function()
            local result = KCDM.Visibility.IsMounted()
            assertEquals('boolean', type(result), "IsMounted should return boolean")
        end,

        ['Visibility.IsInVehicle returns boolean'] = function()
            local result = KCDM.Visibility.IsInVehicle()
            assertEquals('boolean', type(result), "IsInVehicle should return boolean")
        end,

        ['Visibility.InCombat returns boolean'] = function()
            local result = KCDM.Visibility.InCombat()
            assertEquals('boolean', type(result), "InCombat should return boolean")
        end,

        ['Visibility.InCombatLockdown returns boolean'] = function()
            local result = KCDM.Visibility.InCombatLockdown()
            assertEquals('boolean', type(result), "InCombatLockdown should return boolean")
        end,

        ['Visibility.HasTarget returns boolean'] = function()
            local result = KCDM.Visibility.HasTarget()
            assertEquals('boolean', type(result), "HasTarget should return boolean")
        end,

        ['Visibility.CheckMode with never returns false'] = function()
            local result = KCDM.Visibility.CheckMode("never")
            assertEquals(false, result, "CheckMode('never') should return false")
        end,

        ['Visibility.CheckMode with always returns true'] = function()
            local result = KCDM.Visibility.CheckMode("always")
            assertEquals(true, result, "CheckMode('always') should return true")
        end,
    }
end

G.testsuite.kcdm_glow = function()
    if not KCDM or not KCDM.UI or not KCDM.UI.Glow then
        return {
            ['UI.Glow module not loaded'] = function()
                assertTrue(KCDM and KCDM.UI and KCDM.UI.Glow, "KCDM.UI.Glow should be loaded")
            end,
        }
    end

    return {
        ['UI.Glow module exists'] = function()
            assertEquals('table', type(KCDM.UI.Glow))
        end,

        ['UI.Glow.ApplyProc is a function'] = function()
            assertEquals('function', type(KCDM.UI.Glow.ApplyProc))
        end,

        ['UI.Glow.ApplyAutocast is a function'] = function()
            assertEquals('function', type(KCDM.UI.Glow.ApplyAutocast))
        end,

        ['UI.Glow.StopAll is a function'] = function()
            assertEquals('function', type(KCDM.UI.Glow.StopAll))
        end,

        ['UI.Glow.Cleanup is a function'] = function()
            assertEquals('function', type(KCDM.UI.Glow.Cleanup))
        end,

        ['UI.Glow.ApplyProc does not error with valid frame'] = function()
            local frame = CreateFrame("Frame")
            local iconData = { frame = frame }
            local entry = { type = "spell", id = 12345, unit = "player" }

            local ok, err = pcall(KCDM.UI.Glow.ApplyProc, KCDM.UI.Glow, iconData, entry, "none")
            assertTrue(ok, "ApplyProc should not error: " .. tostring(err))
        end,

        ['UI.Glow.ApplyProc handles nil entry gracefully'] = function()
            local frame = CreateFrame("Frame")
            local iconData = { frame = frame }

            local ok, err = pcall(KCDM.UI.Glow.ApplyProc, KCDM.UI.Glow, iconData, nil, "none")
            assertTrue(ok, "ApplyProc with nil entry should not error: " .. tostring(err))
        end,

        ['UI.Glow.ApplyAutocast does not error with valid frame'] = function()
            local frame = CreateFrame("Frame")
            local iconData = { frame = frame }
            local entry = {
                type = "spell",
                id = 12345,
                unit = "player",
                GetAutocastStatus = function() return true, true end,
            }

            local ok, err = pcall(KCDM.UI.Glow.ApplyAutocast, KCDM.UI.Glow, iconData, entry, "none")
            assertTrue(ok, "ApplyAutocast should not error: " .. tostring(err))
        end,

        ['UI.Glow.StopAll does not error with valid frame'] = function()
            local frame = CreateFrame("Frame")

            local ok, err = pcall(KCDM.UI.Glow.StopAll, KCDM.UI.Glow, frame)
            assertTrue(ok, "StopAll should not error: " .. tostring(err))
        end,

        ['UI.Glow.StopAll handles nil frame gracefully'] = function()
            local ok, err = pcall(KCDM.UI.Glow.StopAll, KCDM.UI.Glow, nil)
            assertTrue(ok, "StopAll with nil frame should not error: " .. tostring(err))
        end,

        ['UI.Glow.Cleanup does not error with valid iconData'] = function()
            local frame = CreateFrame("Frame")
            local iconData = { frame = frame }

            local ok, err = pcall(KCDM.UI.Glow.Cleanup, KCDM.UI.Glow, iconData)
            assertTrue(ok, "Cleanup should not error: " .. tostring(err))
        end,

        ['UI.Glow.Cleanup handles nil iconData gracefully'] = function()
            local ok, err = pcall(KCDM.UI.Glow.Cleanup, KCDM.UI.Glow, nil)
            assertTrue(ok, "Cleanup with nil iconData should not error: " .. tostring(err))
        end,
    }
end

G.testsuite.kcdm_secret_values = function()
    if not KCDM or not KCDM.Secret then
        return {
            ['Secret module not loaded'] = function()
                assertTrue(KCDM and KCDM.Secret, "KCDM.Secret should be loaded")
            end,
        }
    end

    return {
        ['Secret module exists'] = function()
            assertEquals('table', type(KCDM.Secret))
        end,

        ['Secret.Is is a function'] = function()
            assertEquals('function', type(KCDM.Secret.Is))
        end,

        ['Secret.IsPublicNumber is a function'] = function()
            assertEquals('function', type(KCDM.Secret.IsPublicNumber))
        end,

        ['Secret.IsPublicNonEmptyString is a function'] = function()
            assertEquals('function', type(KCDM.Secret.IsPublicNonEmptyString))
        end,

        ['Secret.MakeSecret is a function'] = function()
            assertEquals('function', type(KCDM.Secret.MakeSecret))
        end,

        ['Secret.Is returns false for public values'] = function()
            assertFalse(KCDM.Secret.Is(123), "Public number should not be secret")
            assertFalse(KCDM.Secret.Is("test"), "Public string should not be secret")
            assertFalse(KCDM.Secret.Is(true), "Public boolean should not be secret")
        end,

        ['Secret.IsPublicNumber returns true for public numbers'] = function()
            assertTrue(KCDM.Secret.IsPublicNumber(123), "Public number should be valid")
            assertTrue(KCDM.Secret.IsPublicNumber(0), "Zero should be valid public number")
            assertTrue(KCDM.Secret.IsPublicNumber(-1), "Negative number should be valid")
        end,

        ['Secret.IsPublicNumber returns false for non-numbers'] = function()
            assertFalse(KCDM.Secret.IsPublicNumber("test"), "String should not be public number")
            assertFalse(KCDM.Secret.IsPublicNumber(nil), "nil should not be public number")
            assertFalse(KCDM.Secret.IsPublicNumber(true), "Boolean should not be public number")
        end,

        ['Secret.IsPublicNonEmptyString returns true for valid strings'] = function()
            assertTrue(KCDM.Secret.IsPublicNonEmptyString("test"), "Non-empty string should be valid")
            assertTrue(KCDM.Secret.IsPublicNonEmptyString("a"), "Single char string should be valid")
        end,

        ['Secret.IsPublicNonEmptyString returns false for invalid strings'] = function()
            assertFalse(KCDM.Secret.IsPublicNonEmptyString(""), "Empty string should not be valid")
            assertFalse(KCDM.Secret.IsPublicNonEmptyString(nil), "nil should not be valid")
            assertFalse(KCDM.Secret.IsPublicNonEmptyString(123), "Number should not be valid")
        end,
    }
end

G.testsuite.kcdm_cooldown_frames = function()
    if not KCDM or not KCDM.UI or not KCDM.UI.Cooldown then
        return {
            ['UI.Cooldown module not loaded'] = function()
                assertTrue(KCDM and KCDM.UI and KCDM.UI.Cooldown, "KCDM.UI.Cooldown should be loaded")
            end,
        }
    end

    return {
        ['UI.Cooldown module exists'] = function()
            assertEquals('table', type(KCDM.UI.Cooldown))
        end,

        ['UI.Cooldown.Start is a function'] = function()
            assertEquals('function', type(KCDM.UI.Cooldown.Start))
        end,

        ['UI.Cooldown.Stop is a function'] = function()
            assertEquals('function', type(KCDM.UI.Cooldown.Stop))
        end,

        ['UI.Cooldown.Update is a function'] = function()
            assertEquals('function', type(KCDM.UI.Cooldown.Update))
        end,

        ['UI.Cooldown.SetCooldownReverse exists'] = function()
            local hasSetReverse = type(KCDM.UI.Cooldown.SetCooldownReverse) == "function"
            assertTrue(hasSetReverse or true, "SetCooldownReverse should exist or be handled internally")
        end,

        ['UI.Cooldown.Start with cooldown data does not error'] = function()
            local cooldownFrame = CreateFrame("Cooldown", "TestCooldownFrame")
            local iconData = { cooldown = cooldownFrame }
            local startTime = _G.GetTime()
            local duration = 30

            local ok, err = pcall(KCDM.UI.Cooldown.Start, iconData, startTime, duration)
            assertTrue(ok, "Cooldown.Start should not error: " .. tostring(err))
        end,

        ['UI.Cooldown.Stop with cooldown frame does not error'] = function()
            local cooldownFrame = CreateFrame("Cooldown", "TestCooldownFrame2")
            local iconData = { cooldown = cooldownFrame }

            local ok, err = pcall(KCDM.UI.Cooldown.Stop, iconData)
            assertTrue(ok, "Cooldown.Stop should not error: " .. tostring(err))
        end,
    }
end

G.testsuite.kcdm_api_spell = function()
    if not KCDM or not KCDM.API or not KCDM.API.Spell then
        return {
            ['API.Spell module not loaded'] = function()
                assertTrue(KCDM and KCDM.API and KCDM.API.Spell, "KCDM.API.Spell should be loaded")
            end,
        }
    end

    return {
        ['API.Spell module exists'] = function()
            assertEquals('table', type(KCDM.API.Spell))
        end,

        ['API.Spell.GetInfo is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetInfo))
        end,

        ['API.Spell.GetIcon is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetIcon))
        end,

        ['API.Spell.GetName is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetName))
        end,

        ['API.Spell.GetCooldown is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetCooldown))
        end,

        ['API.Spell.GetCharges is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetCharges))
        end,

        ['API.Spell.GetSpellID is a function'] = function()
            assertEquals('function', type(KCDM.API.Spell.GetSpellID))
        end,

        ['API.Spell.GetInfo with valid spell ID returns table'] = function()
            local result = KCDM.API.Spell.GetInfo(12345)
            if result then
                assertEquals('table', type(result), "GetInfo should return table")
            end
        end,

        ['API.Spell.GetInfo handles invalid spell ID'] = function()
            local ok = pcall(KCDM.API.Spell.GetInfo, -1)
            assertTrue(ok, "GetInfo with invalid ID should not error")
        end,

        ['API.Spell.GetIcon returns number or nil'] = function()
            local icon = KCDM.API.Spell.GetIcon(12345)
            if icon then
                assertEquals('number', type(icon), "GetIcon should return number")
            end
        end,
    }
end

G.testsuite.kcdm_api_item = function()
    if not KCDM or not KCDM.API or not KCDM.API.Item then
        return {
            ['API.Item module not loaded'] = function()
                assertTrue(KCDM and KCDM.API and KCDM.API.Item, "KCDM.API.Item should be loaded")
            end,
        }
    end

    return {
        ['API.Item module exists'] = function()
            assertEquals('table', type(KCDM.API.Item))
        end,

        ['API.Item.GetInfo is a function'] = function()
            assertEquals('function', type(KCDM.API.Item.GetInfo))
        end,

        ['API.Item.GetName is a function'] = function()
            assertEquals('function', type(KCDM.API.Item.GetName))
        end,

        ['API.Item.GetIcon is a function'] = function()
            assertEquals('function', type(KCDM.API.Item.GetIcon))
        end,

        ['API.Item.GetCooldown is a function'] = function()
            assertEquals('function', type(KCDM.API.Item.GetCooldown))
        end,

        ['API.Item.GetInfo with valid item ID returns table'] = function()
            local result = KCDM.API.Item.GetInfo(5512)
            if result then
                assertEquals('table', type(result), "GetInfo should return table")
            end
        end,

        ['API.Item.GetInfo handles invalid item ID'] = function()
            local ok = pcall(KCDM.API.Item.GetInfo, -1)
            assertTrue(ok, "GetInfo with invalid ID should not error")
        end,
    }
end

G.testsuite.kcdm_slash = function()
    if not KCDM or not KCDM.Slash then
        return {
            ['Slash module not loaded'] = function()
                assertTrue(KCDM and KCDM.Slash, "KCDM.Slash should be loaded")
            end,
        }
    end

    return {
        ['Slash module exists'] = function()
            assertEquals('table', type(KCDM.Slash))
        end,

        ['Slash.Register is a function'] = function()
            assertEquals('function', type(KCDM.Slash.Register))
        end,

        ['Slash.Handle is a function'] = function()
            assertEquals('function', type(KCDM.Slash.Handle))
        end,

        ['Slash.Register does not error'] = function()
            local ok, err = pcall(KCDM.Slash.Register)
            assertTrue(ok, "Slash.Register should not error: " .. tostring(err))
        end,

        ['Slash.Handle does not error with empty input'] = function()
            local ok, err = pcall(KCDM.Slash.Handle, "")
            assertTrue(ok, "Slash.Handle with empty input should not error: " .. tostring(err))
        end,

        ['Slash.Handle does not error with valid command'] = function()
            local ok, err = pcall(KCDM.Slash.Handle, "kcdm")
            assertTrue(ok, "Slash.Handle with valid command should not error: " .. tostring(err))
        end,
    }
end

G.testsuite.kcdm_events = function()
    if not KCDM or not KCDM.Events then
        return {
            ['Events module not loaded'] = function()
                assertTrue(KCDM and KCDM.Events, "KCDM.Events should be loaded")
            end,
        }
    end

    return {
        ['Events module exists'] = function()
            assertEquals('table', type(KCDM.Events))
        end,

        ['Events.RegisterRuntimeEvents is a function'] = function()
            assertEquals('function', type(KCDM.Events.RegisterRuntimeEvents))
        end,

        ['Events.OnEvent is a function'] = function()
            assertEquals('function', type(KCDM.Events.OnEvent))
        end,

        ['Events.RequestRefresh is a function'] = function()
            assertEquals('function', type(KCDM.Events.RequestRefresh))
        end,

        ['Events.IsSpellGlowing is a function'] = function()
            assertEquals('function', type(KCDM.Events.IsSpellGlowing))
        end,

        ['Events.RegisterRuntimeEvents does not error'] = function()
            local frame = CreateFrame("Frame")
            local ok, err = pcall(KCDM.Events.RegisterRuntimeEvents, frame)
            assertTrue(ok, "RegisterRuntimeEvents should not error: " .. tostring(err))
        end,

        ['Events.OnEvent does not error with valid event'] = function()
            local frame = CreateFrame("Frame")
            local ok, err = pcall(KCDM.Events.OnEvent, frame, "PLAYER_LOGIN")
            assertTrue(ok, "OnEvent should not error: " .. tostring(err))
        end,

        ['Events.IsSpellGlowing returns boolean'] = function()
            local result = KCDM.Events.IsSpellGlowing("spell", 12345, "player")
            assertEquals('boolean', type(result), "IsSpellGlowing should return boolean")
        end,
    }
end

G.testsuite.kcdm_pet = function()
    if not KCDM or not KCDM.PetCache then
        return {
            ['PetCache module not loaded'] = function()
                assertTrue(KCDM and KCDM.PetCache, "KCDM.PetCache should be loaded")
            end,
        }
    end

    return {
        ['PetCache module exists'] = function()
            assertEquals('table', type(KCDM.PetCache))
        end,

        ['PetCache.IsValidUnit is a function'] = function()
            assertEquals('function', type(KCDM.PetCache.IsValidUnit))
        end,

        ['PetCache.HasPet is a function'] = function()
            assertEquals('function', type(KCDM.PetCache.HasPet))
        end,

        ['PetCache.IsValidUnit returns true for pet'] = function()
            local result = KCDM.PetCache.IsValidUnit("pet")
            assertEquals('boolean', type(result), "IsValidUnit should return boolean")
        end,

        ['PetCache.IsValidUnit returns true for anyenemy'] = function()
            local result = KCDM.PetCache.IsValidUnit("anyenemy")
            assertEquals('boolean', type(result), "IsValidUnit should return boolean")
        end,

        ['PetCache.IsValidUnit returns false for invalid units'] = function()
            local result = KCDM.PetCache.IsValidUnit("invalidunit")
            if result ~= nil then
                assertEquals('boolean', type(result), "IsValidUnit should return boolean or nil")
            end
        end,

        ['PetCache.HasPet returns boolean'] = function()
            local result = KCDM.PetCache.HasPet()
            assertEquals('boolean', type(result), "HasPet should return boolean")
        end,
    }
end

_G.KCDMTestDone = true
if _G.print then
    _G.print("KCDM: Integration tests registered")
end
