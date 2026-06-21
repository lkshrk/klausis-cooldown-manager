local internal = KCDM.Module("ProfileInternal")

local SpecMapping = internal.SpecMapping or {}

local function getSpecAPI()
    return _G.C_SpecializationInfo
end

function SpecMapping.Bind()
    local Profile = internal.Facade
    if type(Profile) ~= "table" then return end
    function Profile.GetCurrentSpecID()
        local api = getSpecAPI()
        if type(api) ~= "table" then return nil end

        if type(api.GetCurrentSpecInfo) == "function" then
            local ok, info = pcall(api.GetCurrentSpecInfo)
            if ok and type(info) == "table" and type(info.specID) == "number" then
                return info.specID
            end
        end

        local getNumSpecs = _G.GetNumSpecializationsForClassID
        local getSpecInfo = _G.GetSpecializationInfoForClassID
        if type(getNumSpecs) == "function" and type(getSpecInfo) == "function" then
            local _, _, classID = UnitClass("player")
            if type(classID) == "number" then
                local ok, idx = pcall(api.GetSpecialization)
                if ok and type(idx) == "number" and idx > 0 then
                    local ok2, specID = pcall(getSpecInfo, classID, idx)
                    if ok2 and type(specID) == "number" then
                        return specID
                    end
                end
            end
        end

        return
    end

    function Profile.GetCurrentSpecName()
        local api = getSpecAPI()
        if type(api) ~= "table" then return nil end

        if type(api.GetCurrentSpecInfo) == "function" then
            local ok, info = pcall(api.GetCurrentSpecInfo)
            if ok and type(info) == "table" and type(info.name) == "string" then
                return info.name
            end
        end

        if type(api.GetSpecialization) == "function" then
            local ok, idx = pcall(api.GetSpecialization)
            if ok and type(idx) == "number" and idx > 0 then
                local ok2, _, name = pcall(api.GetSpecializationInfo, idx)
                if ok2 and type(name) == "string" and name ~= "" then
                    return name
                end
            end
        end

        return
    end

    function Profile.GetAllSpecs()
        local _, _, classID = UnitClass("player")
        if type(classID) ~= "number" then return {} end

        local getNumSpecs = _G.GetNumSpecializationsForClassID
        local getSpecInfo = _G.GetSpecializationInfoForClassID
        if type(getNumSpecs) ~= "function" or type(getSpecInfo) ~= "function" then
            return {}
        end

        local specs = {}
        local okNum, numSpecs = pcall(getNumSpecs, classID)
        if not okNum or type(numSpecs) ~= "number" then return {} end

        for i = 1, numSpecs do
            local ok, specID, name = pcall(getSpecInfo, classID, i)
            if ok and type(specID) == "number" and specID > 0 and type(name) == "string" and name ~= "" then
                specs[#specs + 1] = { id = specID, name = name }
            end
        end

        return specs
    end

    function Profile.GetSpecProfilesEnabled()
        return Profile.GetGlobal().specProfilesEnabled == true
    end

    function Profile.SetSpecProfilesEnabled(val)
        local global = Profile.GetGlobal()
        global.specProfilesEnabled = val == true

        if val then
            local map = global.specProfileMap or {}
            local currentProfile = "Default"
            local aceDB = KCDM and KCDM.db
            if aceDB and type(aceDB.GetCurrentProfile) == "function" then
                currentProfile = aceDB:GetCurrentProfile()
            end

            local specs = Profile.GetAllSpecs()
            for _, spec in ipairs(specs) do
                local key = tostring(spec.id)
                if not map[key] then
                    map[key] = currentProfile
                end
            end
            global.specProfileMap = map
        end
    end

    function Profile.GetSpecProfileMapping(specID)
        local map = Profile.GetGlobal().specProfileMap or {}
        return map[tostring(specID)]
    end

    function Profile.SetSpecProfileMapping(specID, profileName)
        local global = Profile.GetGlobal()
        global.specProfileMap = global.specProfileMap or {}
        global.specProfileMap[tostring(specID)] = profileName
    end
end

internal.SpecMapping = SpecMapping
