describe("Init module stock CDM integration #unit", function()
    local mock, loader

    setup(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)

    local function loadAddon()
        loader.reset_addon()
        mock.reset()
        return loader.load_addon()
    end

    local function findLoginFrame()
        for _, frame in ipairs(mock.createdFrames) do
            if type(frame) == "table" and type(frame.events) == "table" then
                for _, eventName in ipairs(frame.events) do
                    if eventName == "PLAYER_LOGIN" then
                        return frame
                    end
                end
            end
        end
        return nil
    end

    it("syncs cooldownViewerEnabled CVar and C_CooldownViewer enabled state", function()
        loadAddon()
        local cvarKey, cvarValue = nil, nil
        local viewerEnabled = nil

        _G.C_CooldownViewer = {
            SetEnabled = function(enabled)
                viewerEnabled = enabled
            end,
        }

        _G.C_CVar = {
            SetCVar = function(key, value)
                cvarKey = key
                cvarValue = value
            end,
        }

        KCDM.SetStockCooldownViewerEnabled(false)

        assert.are.equal("cooldownViewerEnabled", cvarKey)
        assert.are.equal("0", cvarValue)
        assert.is_false(viewerEnabled)
    end)

    it("enables stock cooldown viewer during PLAYER_LOGIN", function()
        loadAddon()

        local cvarValue = nil
        _G.C_CVar = {
            SetCVar = function(_, value)
                cvarValue = value
            end,
        }

        local loginFrame = findLoginFrame()
        assert.is_not_nil(loginFrame)

        local onEvent = loginFrame:GetScript("OnEvent")
        assert.is_function(onEvent)
        onEvent(loginFrame, "PLAYER_LOGIN")

        assert.are.equal("1", cvarValue)
    end)
end)
