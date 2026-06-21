-- Services/Slash/init.lua — Slash command infrastructure and dispatcher.
-- Command handlers: Services/Slash/Commands.lua (loaded after this file)
-- Search/delete:    Services/Slash/Search.lua   (loaded after this file)

local Slash = KCDM.Module("Slash")
local Utils = KCDM.Utils
local Secret = KCDM.Secret

local LibStub = rawget(_G, "LibStub")
local AceConsole = LibStub and LibStub("AceConsole-3.0", true)
local consoleHost = KCDM._consoleHost or {}
if AceConsole and type(consoleHost.RegisterChatCommand) ~= "function" then
    AceConsole:Embed(consoleHost)
end
KCDM._consoleHost = consoleHost

-- Shared infrastructure exposed for Commands.lua and Search.lua
local function writeLine(message)
    local printFn = rawget(_G, "print")
    if type(printFn) == "function" then
        printFn(Utils.t("SLASH_PREFIX", "KCDM:") .. " " .. tostring(message))
    end
end

local function tokenize(message)
    if type(message) ~= "string" then
        return {}
    end
    local tokens = {}
    for token in message:gmatch("%S+") do
        tokens[#tokens + 1] = token
    end
    return tokens
end

local function requestRefresh()
    KCDM.Events.RequestRefresh()
end

-- Expose for sibling files
Slash._write = writeLine
Slash._tokenize = tokenize
Slash._requestRefresh = requestRefresh
Slash._secret = Secret

-- Dispatch map: populated by Commands.lua and Search.lua
Slash._handlers = Slash._handlers or {}

function Slash.Handle(slashText)
    local tokens = tokenize(slashText)
    local command = (#tokens > 0 and tokens[1] and tokens[1]:lower()) or ""

    if command == "" then
        KCDM.Config.Open()
        return
    end

    local handler = Slash._handlers[command]
    if handler then
        handler(tokens, slashText)
        return
    end

    local errorMsg = Utils.t(
        "SLASH_UNKNOWN_COMMAND",
        "unknown command. Type /kcdm help for a list of commands."
    )
    writeLine(errorMsg)
end

function Slash.Init()
    if Slash._isInitialized then
        return
    end

    if type(consoleHost.RegisterChatCommand) == "function" then
        consoleHost:RegisterChatCommand("kcdm", function(input)
            Slash.Handle(input or "")
        end)
        Slash._isInitialized = true
        return
    end

    _G.SlashCmdList = _G.SlashCmdList or {}
    _G.SlashCmdList.ANYCDM = Slash.Handle
    _G.SLASH_ANYCDM1 = "/kcdm"
    Slash._isInitialized = true
end

KCDM.Slash = Slash
