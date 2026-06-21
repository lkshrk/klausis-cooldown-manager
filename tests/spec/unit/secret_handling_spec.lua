describe("Secret value handling #unit #secret", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    before_each(function()
        loader.reset_addon()
        mock.reset()
    end)

    local function assertSecretsWork()
        local secret = mock.makeSecretNumber(42)
        assert.is_truthy(_G.issecretvalue(secret),
            "ISECRETVALUE BUG: mock.makeSecretNumber() is not returning a secret — check mock.setup() flow")
    end

    describe("Entry.IsOnCooldown with secret values", function()
        it("returns true when startTime/duration are secret (assumes active during combat)", function()
            local KCDM = loader.load_addon()
            assertSecretsWork()

            local secretStart = mock.makeSecretNumber(100)
            local secretDur = mock.makeSecretNumber(30)
            local entry = KCDM.Entry.New("spell", 12345)
            mock.spellCooldowns[12345] = {
                startTime = secretStart,
                duration = secretDur,
                isEnabled = true,
                modRate = 1,
                isActive = true,
            }

            assert.is_true(entry:IsOnCooldown())
        end)

        it("returns false when startTime/duration are nil", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)

            assert.is_false(entry:IsOnCooldown())
        end)

        it("returns false when startTime is 0", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)
            mock.spellCooldowns[12345] = {
                startTime = 0,
                duration = 10,
                isEnabled = true,
                modRate = 1,
            }

            assert.is_false(entry:IsOnCooldown())
        end)

        it("returns true when both values are positive", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)
            mock.spellCooldowns[12345] = {
                startTime = 100,
                duration = 30,
                isEnabled = true,
                modRate = 1,
            }

            assert.is_true(entry:IsOnCooldown())
        end)
    end)

    describe("Entry.GetAltValue with secret values", function()
        it("forwards secret charges opaquely for widget display", function()
            local KCDM = loader.load_addon()
            assertSecretsWork()

            local entry = KCDM.Entry.New("spell", 12345)
            entry.hasChargeSystem = true
            local secretCharges = mock.makeSecretNumber(3)
            entry:UpdateCharges(secretCharges)

            local val = entry:GetAltValue()
            assert.is_not_nil(val)
            assert.is_true(issecretvalue(val))
        end)

        it("returns nil when charges are 0", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)
            entry:UpdateCharges(0)

            assert.is_nil(entry:GetAltValue())
        end)

        it("returns numeric value for normal charges", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)
            entry.hasChargeSystem = true
            entry:UpdateCharges(5)

            assert.equals(5, entry:GetAltValue())
        end)
    end)

    describe("Entry.HasCharges with secret values", function()
        it("returns true when charges are secret (assumes has charges)", function()
            local KCDM = loader.load_addon()
            assertSecretsWork()

            local entry = KCDM.Entry.New("spell", 12345)
            entry:UpdateCharges(mock.makeSecretNumber(3))

            assert.is_true(entry:HasCharges())
        end)

        it("returns false when charges are 0", function()
            local KCDM = loader.load_addon()

            local entry = KCDM.Entry.New("spell", 12345)
            entry:UpdateCharges(0)

            assert.is_false(entry:HasCharges())
        end)
    end)

    describe("Utils.IsPositiveInteger with secret values", function()
        it("returns false for secret values", function()
            local KCDM = loader.load_addon()

            assert.is_false(KCDM.Utils.IsPositiveInteger(mock.makeSecretNumber(42)))
        end)
    end)
end)
