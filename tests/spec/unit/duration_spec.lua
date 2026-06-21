---@diagnostic disable: unused-local
describe("Duration module #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    it("returns false from IsDurationObject for nil, strings, and numbers", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.IsDurationObject(nil) == false)
        assert(KCDM.Duration.IsDurationObject("duration") == false)
        assert(KCDM.Duration.IsDurationObject(12) == false)
    end)

    it("returns false from IsDurationObject for tables without duration methods", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.IsDurationObject({ value = true }) == false)
    end)

    it("returns true from IsDurationObject for tables with GetTotalDuration", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.IsDurationObject({
            GetTotalDuration = function()
                return 30
            end,
        }) == true)
    end)

    it("returns true from IsDurationObject for tables with SetTimeFromStart", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.IsDurationObject({
            SetTimeFromStart = function()
            end,
        }) == true)
    end)

    it("returns nil from Create when C_DurationUtil is missing", function()
        local KCDM = loader.load_addon()
        rawset(_G, "C_DurationUtil", nil)

        assert(KCDM.Duration.Create() == nil)
    end)

    it("returns nil from Create when CreateDuration returns nil", function()
        local KCDM = loader.load_addon()

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return nil
        end)

        assert(KCDM.Duration.Create() == nil)
    end)

    it("returns nil from CreateFromStart when startTime or duration is nil", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.CreateFromStart(nil, 30, 1) == nil)
        assert(KCDM.Duration.CreateFromStart(100, nil, 1) == nil)
    end)

    it("returns nil from CreateFromStart when C_DurationUtil is missing", function()
        local KCDM = loader.load_addon()
        rawset(_G, "C_DurationUtil", nil)

        assert(KCDM.Duration.CreateFromStart(100, 30, 1) == nil)
    end)

    it("calls SetTimeFromStart with the expected arguments", function()
        local KCDM = loader.load_addon()
        local calledSelf = nil
        local calledStartTime = nil
        local calledDuration = nil
        local calledModRate = nil

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                SetTimeFromStart = function(self, startTime, duration, modRate)
                    calledSelf = self
                    calledStartTime = startTime
                    calledDuration = duration
                    calledModRate = modRate
                end,
            }
        end)

        local durationObject = KCDM.Duration.CreateFromStart(100, 30, 1.5)

        assert(type(durationObject) == "table")
        assert(durationObject == calledSelf)
        assert(calledStartTime == 100)
        assert(calledDuration == 30)
        assert(calledModRate == 1.5)
    end)

    it("calls Reset from CreateZero when Reset is available", function()
        local KCDM = loader.load_addon()
        local resetCalls = 0

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                GetTotalDuration = function()
                    return 10
                end,
                Reset = function()
                    resetCalls = resetCalls + 1
                end,
            }
        end)

        local durationObject = KCDM.Duration.CreateZero()

        assert(type(durationObject) == "table")
        assert(resetCalls == 1)
    end)

    it("forwards secret start and duration values without reading them", function()
        local KCDM = loader.load_addon()

        local secretStart = mock.makeSecretNumber(100)
        local secretDuration = mock.makeSecretNumber(30)
        local durationObject = KCDM.Duration.CreateFromStart(secretStart, secretDuration, 1)

        assert(type(durationObject) == "table")
        assert(_G.issecretvalue(durationObject:GetStartTime()) == true)
        assert(_G.issecretvalue(durationObject:GetTotalDuration()) == true)
        assert(secretStart == durationObject:GetStartTime())
        assert(secretDuration == durationObject:GetTotalDuration())
    end)

    it("returns nil from CreateFromExpiration when expirationTime or duration is nil", function()
        local KCDM = loader.load_addon()

        assert(KCDM.Duration.CreateFromExpiration(nil, 30, 1) == nil)
        assert(KCDM.Duration.CreateFromExpiration(130, nil, 1) == nil)
    end)

    it("returns nil from CreateFromExpiration when C_DurationUtil is missing", function()
        local KCDM = loader.load_addon()
        rawset(_G, "C_DurationUtil", nil)

        assert(KCDM.Duration.CreateFromExpiration(130, 30, 1) == nil)
    end)

    it("prefers SetTimeFromEnd over SetTimeFromStart when available", function()
        local KCDM = loader.load_addon()
        local calledMethod = nil
        local calledEndTime = nil
        local calledDuration = nil
        local calledModRate = nil

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                SetTimeFromEnd = function(self, endTime, duration, modRate)
                    calledMethod = "SetTimeFromEnd"
                    calledEndTime = endTime
                    calledDuration = duration
                    calledModRate = modRate
                end,
                SetTimeFromStart = function(self, startTime, duration, modRate)
                    calledMethod = "SetTimeFromStart"
                end,
            }
        end)

        local expirationTime = 130
        local duration = 30
        local durationObject = KCDM.Duration.CreateFromExpiration(expirationTime, duration, 1.5)

        assert(type(durationObject) == "table")
        assert(calledMethod == "SetTimeFromEnd")
        assert(calledEndTime == 130)
        assert(calledDuration == 30)
        assert(calledModRate == 1.5)
    end)

    it("returns nil when SetTimeFromEnd is not available", function()
        local KCDM = loader.load_addon()
        local calledStartTime = nil
        local calledDuration = nil
        local calledModRate = nil

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                SetTimeFromStart = function(self, startTime, duration, modRate)
                    calledStartTime = startTime
                    calledDuration = duration
                    calledModRate = modRate
                end,
                GetTotalDuration = function()
                    return 30
                end,
            }
        end)

        local expirationTime = 130
        local duration = 30
        local durationObject = KCDM.Duration.CreateFromExpiration(expirationTime, duration, 1.5)

        -- Should return nil since SetTimeFromEnd is not available
        assert(durationObject == nil)
        assert(calledStartTime == nil) -- SetTimeFromStart should not be called
        assert(calledDuration == nil)
        assert(calledModRate == nil)
    end)

    it("handles zero expirationTime correctly", function()
        local KCDM = loader.load_addon()

        local durationObject = KCDM.Duration.CreateFromExpiration(0, 30, 1)

        assert(type(durationObject) == "table")
    end)

    it("creates valid duration object with default modRate", function()
        local KCDM = loader.load_addon()
        local calledModRate = nil

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                SetTimeFromEnd = function(self, endTime, duration, modRate)
                    calledModRate = modRate
                end,
                GetTotalDuration = function()
                    return 30
                end,
            }
        end)

        local durationObject = KCDM.Duration.CreateFromExpiration(130, 30)

        assert(type(durationObject) == "table")
        assert(calledModRate == 1) -- default modRate
    end)

    it("returns nil when SetTimeFromEnd fails in CreateFromExpiration", function()
        local KCDM = loader.load_addon()

        rawset(_G.C_DurationUtil, "CreateDuration", function()
            return {
                SetTimeFromEnd = function()
                    error("test error")
                end,
                GetTotalDuration = function()
                    return 30
                end,
            }
        end)

        local durationObject = KCDM.Duration.CreateFromExpiration(130, 30, 1)

        assert(durationObject == nil)
    end)

    it("forwards secret expiration and duration values without reading them", function()
        local KCDM = loader.load_addon()

        local secretExpiration = mock.makeSecretNumber(130)
        local secretDuration = mock.makeSecretNumber(30)
        local durationObject = KCDM.Duration.CreateFromExpiration(secretExpiration, secretDuration, 1)

        assert(type(durationObject) == "table")
        -- The duration object should be marked as having secret values
        -- Note: GetStartTime may return nil since we can't calculate it from secret expiration time
        assert(durationObject:HasSecretValues() == true)
        assert(_G.issecretvalue(durationObject:GetTotalDuration()) == true)
    end)
end)
