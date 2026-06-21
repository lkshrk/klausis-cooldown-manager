---@diagnostic disable: unused-local, redefined-local
local M = {}

local defaultFont = "Friz Quadrata TT"
local fonts = {
    [defaultFont] = "Fonts\\FRIZQT__.TTF",
    ["Arial Narrow"] = "Fonts\\ARIALN.TTF",
    ["Skurri"] = "Fonts\\SKURRI.TTF",
    ["Morpheus"] = "Fonts\\MORPHEUS.TTF",
}

local libraries = {}
local optionsTables = {}

local function createLibSharedMedia()
    local lib = {
        VERSION = 3.0,
    }

    function lib:Register(mediatype, key, data)
        if mediatype == "font" then
            fonts[key] = data
            return true
        end
        return false
    end

    function lib:Fetch(mediatype, name)
        if mediatype == "font" and fonts[name] then
            return fonts[name]
        end
        return nil
    end

    function lib:IsValid(mediatype, name)
        return mediatype == "font" and fonts[name] ~= nil
    end

    function lib:HashTable(mediatype)
        if mediatype == "font" then
            return fonts
        end
        return {}
    end

    function lib:List(mediatype)
        if mediatype == "font" then
            local list = {}
            for name in pairs(fonts) do
                table.insert(list, name)
            end
            table.sort(list)
            return list
        end
        return {}
    end

    function lib:GetDefault(mediatype)
        if mediatype == "font" then
            return defaultFont
        end
        return nil
    end

    return lib
end

local function createLibDeflate()
    local lib = {}

    function lib:CompressDeflate(str)
        return str
    end

    function lib:DecompressDeflate(str)
        return str
    end

    function lib:EncodeForPrint(str)
        return str
    end

    function lib:DecodeForPrint(str)
        return str
    end

    function lib:EncodeForWoWAddonChannel(str)
        return str
    end

    function lib:DecodeForWoWAddonChannel(str)
        return str
    end

    return lib
end

local function createAceConfig()
    local lib = {}

    function lib:RegisterOptionsTable(name, options)
        optionsTables[name] = options
        return true
    end

    return lib
end

local function createAceConfigDialog()
    local lib = {}

    function lib:AddToBlizOptions(name)
        return true
    end

    function lib:Open(name)
        return true
    end

    function lib:Close(name)
        return true
    end

    return lib
end

local function createAceConfigRegistry()
    local lib = {}

    function lib:NotifyChange(name)
        return true
    end

    function lib:GetOptionsTable(name, appName, ...)
        local options = optionsTables[name]
        if type(options) == "function" then
            return options(appName, ...)
        end
        return options
    end

    return lib
end

local function createAceDBOptions()
    local lib = {}

    function lib:GetOptionsTable(db)
        return {
            name = "Profiles",
            type = "group",
            args = {}
        }
    end

    return lib
end

local function createAceDB()
    local lib = {}

    function lib:New(dbName, defaults, defaultProfile)
        -- Deep-copy a table (one level) to avoid shared mutable defaults.
        local function shallowCopy(t)
            if type(t) ~= "table" then return t end
            local copy = {}
            for k, v in pairs(t) do
                copy[k] = type(v) == "table" and shallowCopy(v) or v
            end
            return copy
        end

        local db = {
            profile = shallowCopy(defaults and defaults.profile or {}),
            global  = shallowCopy(defaults and defaults.global  or {}),
            defaults = defaults,
            defaultProfile = defaultProfile or "Default",
            callbacks = {},
        }

        function db.RegisterCallback(self, addon, event, callback)
            db.callbacks[event] = db.callbacks[event] or {}
            table.insert(db.callbacks[event], callback or addon)
        end

        return db
    end

    return lib
end

local function createAceGUI()
    local lib = {}
    local widgetTypes = {}

    function lib:Create(type)
        return {}
    end

    function lib:RegisterAsWidget(widget)
        return widget
    end

    function lib:RegisterWidgetType(type, constructor, version)
        widgetTypes[type] = {
            constructor = constructor,
            version = version,
        }
    end

    function lib:GetWidgetVersion(type)
        local widget = widgetTypes[type]
        return widget and widget.version or nil
    end

    return lib
end

local LibStub = {}

function LibStub:NewLibrary(major, minor)
    if libraries[major] then
        return libraries[major], false
    end

    local lib
    if major == "LibSharedMedia-3.0" then
        lib = createLibSharedMedia()
    elseif major == "LibDeflate" then
        lib = createLibDeflate()
    elseif major == "AceConfig-3.0" then
        lib = createAceConfig()
    elseif major == "AceConfigDialog-3.0" then
        lib = createAceConfigDialog()
    elseif major == "AceConfigRegistry-3.0" then
        lib = createAceConfigRegistry()
    elseif major == "AceDBOptions-3.0" then
        lib = createAceDBOptions()
    elseif major == "AceDB-3.0" then
        lib = createAceDB()
    elseif major == "AceGUI-3.0" then
        lib = createAceGUI()
    else
        lib = {}
    end

    libraries[major] = lib
    return lib, true
end

function LibStub:New(major, minor)
    return self:NewLibrary(major, minor)
end

function LibStub:GetLibrary(major, silent)
    local lib = libraries[major]
    if not lib and not silent then
        error("Library not found: " .. major, 2)
    end
    return lib
end

local libstub_mt = {
    __call = function(t, major, silent)
        local lib = libraries[major]
        if not lib then
            if major == "LibSharedMedia-3.0" then
                lib = createLibSharedMedia()
            elseif major == "LibDeflate" then
                lib = createLibDeflate()
            elseif major == "AceConfig-3.0" then
                lib = createAceConfig()
            elseif major == "AceConfigDialog-3.0" then
                lib = createAceConfigDialog()
            elseif major == "AceConfigRegistry-3.0" then
                lib = createAceConfigRegistry()
            elseif major == "AceDBOptions-3.0" then
                lib = createAceDBOptions()
            elseif major == "AceDB-3.0" then
                lib = createAceDB()
            elseif major == "AceGUI-3.0" then
                lib = createAceGUI()
            elseif not silent then
                error("Library not found: " .. major, 2)
            end
            libraries[major] = lib
        end
        return lib
    end
}

setmetatable(LibStub, libstub_mt)

function M.setup()
    libraries = {}
    optionsTables = {}

    libraries["LibSharedMedia-3.0"] = createLibSharedMedia()
    libraries["LibDeflate"] = createLibDeflate()
    libraries["AceConfig-3.0"] = createAceConfig()
    libraries["AceConfigDialog-3.0"] = createAceConfigDialog()
    libraries["AceConfigRegistry-3.0"] = createAceConfigRegistry()
    libraries["AceDB-3.0"] = createAceDB()
    libraries["AceDBOptions-3.0"] = createAceDBOptions()
    libraries["AceGUI-3.0"] = createAceGUI()

    _G.LibStub = LibStub
    _G.LibSharedMedia_3 = libraries["LibSharedMedia-3.0"]
end

function M.reset()
    M.setup()
end

return M
