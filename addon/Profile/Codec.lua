local internal = KCDM.Module("ProfileInternal")

local Codec = internal.Codec or {}
local Shared = internal.Shared or {}
local LibSerialize = _G.LibStub and _G.LibStub("LibSerialize")
local LibDeflate = _G.LibStub and _G.LibStub("LibDeflate")

local function encodeExportPayload(serialized)
    if type(LibDeflate) ~= "table" then
        return
    end

    if type(LibDeflate.EncodeForPrint) == "function" then
        return LibDeflate:EncodeForPrint(serialized)
    end

    if type(LibDeflate.EncodeForWoWAddonChannel) == "function" then
        return LibDeflate:EncodeForWoWAddonChannel(serialized)
    end

    return
end

local function decodeExportPayload(encoded)
    if type(LibDeflate) ~= "table" then
        return
    end

    if type(LibDeflate.DecodeForPrint) == "function" then
        local decoded = LibDeflate:DecodeForPrint(encoded)
        if decoded then
            return decoded
        end
    end

    if type(LibDeflate.DecodeForWoWAddonChannel) == "function" then
        return LibDeflate:DecodeForWoWAddonChannel(encoded)
    end

    return
end

local function getAceDB()
    return KCDM and KCDM.db
end

function Codec.Bind()
    local Profile = internal.Facade
    if type(Profile) ~= "table" then return end
    function Profile.ExportProfile(name)
        if type(name) ~= "string" or name == "" then return nil, "Invalid name" end

        local aceDB = getAceDB()
        if not aceDB then return nil, "No DB" end

        local profiles = aceDB.profiles
        if type(profiles) ~= "table" then return nil, "No profiles" end

        local profileData = profiles[name]
        if not profileData then return nil, "Not found" end
        if not LibSerialize or not LibDeflate then return nil, "No libs" end

        local ok, serialized = pcall(function()
            return LibSerialize:Serialize({ n = name, d = profileData })
        end)
        if not ok then return nil, "Serialize failed" end

        local compressed = LibDeflate:CompressDeflate(serialized)
        if not compressed then return nil, "Compress failed" end

        local encoded = encodeExportPayload(compressed)
        if not encoded then return nil, "Encode failed" end

        return "!KCDM1!" .. encoded, nil
    end

    function Profile.GetImportedProfileName(str)
        if type(str) ~= "string" or str:sub(1, 7) ~= "!KCDM1!" then return nil end
        if not LibSerialize or not LibDeflate then return nil end

        local decoded = decodeExportPayload(str:sub(8))
        if not decoded then return nil end

        local decompressed = LibDeflate:DecompressDeflate(decoded)
        if not decompressed then return nil end

        local ok, wrapper = pcall(function()
            local success, data = LibSerialize:Deserialize(decompressed)
            return success and data
        end)
        if not ok or type(wrapper) ~= "table" then return nil end

        return type(wrapper.n) == "string" and wrapper.n or nil
    end

    function Profile.ImportProfile(str, name)
        if type(name) ~= "string" or name == "" then return nil, "Invalid name" end
        if type(str) ~= "string" or str:sub(1, 7) ~= "!KCDM1!" then return nil, "Invalid format" end
        if not LibSerialize or not LibDeflate then return nil, "No libs" end

        local decoded = decodeExportPayload(str:sub(8))
        if not decoded then return nil, "Decode failed" end

        local decompressed = LibDeflate:DecompressDeflate(decoded)
        if not decompressed then return nil, "Decompress failed" end

        local ok, wrapper = pcall(function()
            local success, data = LibSerialize:Deserialize(decompressed)
            return success and data
        end)
        if not ok or type(wrapper) ~= "table" then return nil, "Deserialize failed" end

        if type(Profile) ~= "table" or type(Profile.ValidateProfile) ~= "function" then
            return nil, "No validator"
        end

        local validated, fixes = Profile.ValidateProfile(wrapper.d)

        local isRootMalformed = type(fixes) == "table" and fixes[1] == "root"
        if isRootMalformed then
            return nil, "Malformed profile: unsupported structure"
        end

        local aceDB = getAceDB()
        if not aceDB then return nil, "No DB" end

        aceDB.profiles[name] = Shared.DeepCopy(validated)
        return aceDB.profiles[name], nil
    end
end

internal.Codec = Codec
