---@diagnostic disable
describe("Error module #unit", function()
    local Error, mock, loader, KCDM

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()

        local addon = loader.load_addon()
        KCDM = addon
        Error = addon.Error
        Error.ClearErrors()
        mock.setTime(0)
    end)

    describe("LogError", function()
        it("returns false for invalid title or message types", function()
            assert.is_false(Error.LogError(nil, "message"))
            assert.is_false(Error.LogError("title", nil))
            assert.is_false(Error.LogError(123, "message"))
            assert.is_false(Error.LogError("title", {}))
            assert.are.equal(0, Error.GetErrorCount())
        end)

        it("creates a new error entry", function()
            mock.setTime(42)
            local context = { where = "unit" }

            assert.is_true(Error.LogError("TestError", "Something failed", context))

            local entry = Error.GetErrors().TestError
            assert.is_table(entry)
            assert.are.equal("TestError", entry.title)
            assert.are.equal("Something failed", entry.message)
            assert.are.same(context, entry.context)
            assert.are.equal(1, entry.count)
            assert.are.equal(42, entry.firstSeen)
            assert.are.equal(42, entry.lastSeen)
        end)

        it("deduplicates errors by truncated title key", function()
            local key = string.rep("A", 220)

            mock.setTime(10)
            assert.is_true(Error.LogError(key, "first"))
            mock.setTime(25)
            assert.is_true(Error.LogError(key, "second"))

            local truncatedKey = string.rep("A", 200)
            local entry = Error.GetErrors()[truncatedKey]
            assert.is_table(entry)
            assert.are.equal(2, entry.count)
            assert.are.equal(10, entry.firstSeen)
            assert.are.equal(25, entry.lastSeen)
            assert.are.equal("first", entry.message)
            assert.are.equal(1, Error.GetErrorCount())
        end)

        it("increments dedupe count from zero when existing entry is malformed", function()
            local errors = Error.GetErrors()
            errors.Malformed = {
                title = "Malformed",
                message = "first",
                count = nil,
                firstSeen = 1,
                lastSeen = 1,
            }

            mock.setTime(55)
            assert.is_true(Error.LogError("Malformed", "ignored"))
            assert.are.equal(1, errors.Malformed.count)
            assert.are.equal(55, errors.Malformed.lastSeen)
            assert.are.equal("first", errors.Malformed.message)
        end)

        it("truncates long messages to module max length", function()
            local message = string.rep("x", 8100)
            assert.is_true(Error.LogError("LongMessage", message))

            local stored = Error.GetErrors().LongMessage.message
            assert.are.equal(8000, #stored)
        end)

        it("enforces max unique error cap by removing oldest", function()
            for i = 1, 1000 do
                mock.setTime(i)
                assert.is_true(Error.LogError("Err" .. tostring(i), "m"))
            end

            mock.setTime(2000)
            assert.is_true(Error.LogError("Err1001", "m"))

            local errors = Error.GetErrors()
            assert.are.equal(1000, Error.GetErrorCount())
            assert.is_nil(errors.Err1)
            assert.is_table(errors.Err1001)
        end)

        it("prints to chat when logging enabled and print exists", function()
            KCDM.DB.Get = function()
                return { config = { errorLoggingEnabled = true } }
            end

            local called = 0
            local last = nil
            local savedPrint = _G.print
            _G.print = function(msg)
                called = called + 1
                last = msg
            end

            assert.is_true(Error.LogError("PrintMe", "msg"))

            _G.print = savedPrint

            assert.are.equal(1, called)
            assert.is_truthy(string.find(last, "KCDM Error:", 1, true))
            assert.is_truthy(string.find(last, "PrintMe", 1, true))
        end)

        it("does not print to chat when print is unavailable", function()
            _G.KCDMDB = { errorLoggingEnabled = true }
            local savedPrint = _G.print
            _G.print = nil

            assert.is_true(Error.LogError("NoPrint", "msg"))

            _G.print = savedPrint
            assert.is_table(Error.GetErrors().NoPrint)
        end)
    end)

    describe("SafeCall", function()
        it("returns false, nil for non-function input", function()
            local ok, result = Error.SafeCall("not-a-function")
            assert.is_false(ok)
            assert.is_nil(result)
        end)

        it("returns function result on success", function()
            local ok, result = Error.SafeCall(function(a, b)
                return a + b
            end, 2, 3)

            assert.is_true(ok)
            assert.are.equal(5, result)
        end)

        it("logs errors on failure", function()
            local logCalls = 0
            local loggedTitle = nil
            local loggedMessage = nil
            local originalLogError = Error.LogError
            Error.LogError = function(title, message)
                logCalls = logCalls + 1
                loggedTitle = title
                loggedMessage = message
                return true
            end

            local ok, result = Error.SafeCall(function()
                error("boom")
            end)

            Error.LogError = originalLogError

            assert.is_false(ok)
            assert.is_string(result)
            assert.are.equal(1, logCalls)
            assert.are.equal("SafeCall failed", loggedTitle)
            assert.is_truthy(string.find(loggedMessage, "boom", 1, true))
        end)
    end)

    describe("GetErrors and GetErrorCount", function()
        it("returns table and accurate unique count", function()
            Error.LogError("A", "message-a")
            Error.LogError("A", "message-b")
            Error.LogError("B", "message-b")

            local errors = Error.GetErrors()
            assert.is_table(errors)
            assert.is_table(errors.A)
            assert.is_table(errors.B)
            assert.are.equal(2, Error.GetErrorCount())
        end)
    end)

    describe("ClearErrors", function()
        it("clears storage and updates SavedVariables reference", function()
            Error.LogError("A", "message-a")
            assert.are.equal(1, Error.GetErrorCount())

            Error.ClearErrors()

            assert.are.equal(0, Error.GetErrorCount())
            assert.are.same(_G.KCDMErrors, Error.GetErrors())
        end)
    end)

    describe("DeleteOldErrors", function()
        it("returns 0 for invalid maxAge", function()
            assert.are.equal(0, Error.DeleteOldErrors(nil))
            assert.are.equal(0, Error.DeleteOldErrors(-1))
            assert.are.equal(0, Error.DeleteOldErrors("10"))
        end)

        it("deletes only entries older than maxAge", function()
            mock.setTime(10)
            Error.LogError("OldError", "old")
            mock.setTime(100)
            Error.LogError("NewError", "new")

            local deleted = Error.DeleteOldErrors(50)

            local errors = Error.GetErrors()
            assert.are.equal(1, deleted)
            assert.is_nil(errors.OldError)
            assert.is_table(errors.NewError)
        end)

        it("ignores entries without numeric lastSeen", function()
            local errors = Error.GetErrors()
            errors.Bad = { title = "Bad", lastSeen = "yesterday" }
            errors.Bad2 = true

            local deleted = Error.DeleteOldErrors(0)

            assert.are.equal(0, deleted)
            assert.is_not_nil(errors.Bad)
            assert.is_true(errors.Bad2)
        end)
    end)

    describe("ExportErrors", function()
        it("exports timestamp and all stored fields", function()
            mock.setTime(123)
            Error.LogError("One", "Message one", { source = "spec" })
            Error.LogError("Two", "Message two")

            local output = Error.ExportErrors()
            assert.is_truthy(string.find(output, "Exported at GetTime: 123", 1, true))
            assert.is_truthy(string.find(output, "Title: One", 1, true))
            assert.is_truthy(string.find(output, "Count: 1", 1, true))
            assert.is_truthy(string.find(output, "Message: Message one", 1, true))
            assert.is_truthy(string.find(output, "Context: table:", 1, true))
            assert.is_truthy(string.find(output, "Title: Two", 1, true))
        end)
    end)

    describe("IsChatLoggingEnabled and SetChatLoggingEnabled", function()
        it("reports enabled only for strict true flag", function()
            local dbData = {}
            KCDM.DB.Get = function() return dbData end

            assert.falsy(Error.IsChatLoggingEnabled())

            dbData.config = {}
            assert.falsy(Error.IsChatLoggingEnabled())

            dbData.config.errorLoggingEnabled = "yes"
            assert.falsy(Error.IsChatLoggingEnabled())

            dbData.config.errorLoggingEnabled = true
            assert.is_true(Error.IsChatLoggingEnabled())
        end)

        it("updates logging flag only when db table exists", function()
            KCDM.DB.Get = function() return nil end
            Error.SetChatLoggingEnabled(true)

            local dbData = { config = {} }
            KCDM.DB.Get = function() return dbData end
            Error.SetChatLoggingEnabled(true)
            assert.is_true(dbData.config.errorLoggingEnabled)

            Error.SetChatLoggingEnabled(false)
            assert.is_false(dbData.config.errorLoggingEnabled)

            Error.SetChatLoggingEnabled("truthy")
            assert.is_false(dbData.config.errorLoggingEnabled)
        end)
    end)

    describe("Init", function()
        it("creates SavedVariables table when missing", function()
            _G.KCDMErrors = nil
            Error.Init()
            assert.is_table(_G.KCDMErrors)
            assert.are.same(_G.KCDMErrors, Error.GetErrors())
        end)

        it("binds to existing SavedVariables table", function()
            local existing = { Existing = { title = "Existing", message = "ok" } }
            _G.KCDMErrors = existing

            Error.Init()

            assert.are.same(existing, Error.GetErrors())
            assert.is_table(Error.GetErrors().Existing)
        end)
    end)
end)
