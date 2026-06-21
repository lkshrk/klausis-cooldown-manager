local internal = KCDM.Module("ProfileInternal")

local Shared = internal.Shared or {}
local ProfileStore = internal.ProfileStore or {}

local function getAceDB()
    return KCDM and KCDM.db
end

function ProfileStore.Bind()
    local Profile = internal.Facade
    if type(Profile) ~= "table" then return end
    function Profile.DeleteProfile(name)
        if type(name) ~= "string" or name == "" then return false end
        if name == "Default" then return false end

        local aceDB = getAceDB()
        if aceDB and type(aceDB.DeleteProfile) == "function" then
            local ok = pcall(function() aceDB:DeleteProfile(name) end)
            return ok
        end

        return false
    end

    function Profile.CopyProfile(src, dest)
        if type(src) ~= "string" or src == "" then return false end
        if type(dest) ~= "string" or dest == "" then return false end

        local aceDB = getAceDB()
        if not aceDB then return false end

        local profiles = aceDB.profiles
        if type(profiles) ~= "table" then return false end
        if type(profiles[src]) ~= "table" then return false end

        profiles[dest] = Shared.DeepCopy(profiles[src])
        return true
    end

    function Profile.GetProfileNames()
        local aceDB = getAceDB()
        if not aceDB then return {} end

        local profiles = aceDB.profiles
        if type(profiles) ~= "table" then return {} end

        local names = {}
        for n in pairs(profiles) do
            table.insert(names, n)
        end
        table.sort(names)
        return names
    end

    function Profile.SaveToProfile(profileName)
        if type(profileName) ~= "string" or profileName == "" then
            return false, "Invalid profile name"
        end

        local aceDB = getAceDB()
        if not aceDB then
            return false, "No database"
        end

        local currentProfile = aceDB.profile
        if type(currentProfile) ~= "table" then
            return false, "No current profile"
        end

        local defaultProfile = Profile.GetDefaultProfile()
        local savedProfile = Shared.DeepCopy(defaultProfile)

        for key, value in pairs(currentProfile) do
            if key ~= "groups" then
                savedProfile[key] = Shared.DeepCopy(value)
            end
        end

        if type(currentProfile.groups) == "table" then
            savedProfile.groups = {}
            for _, group in ipairs(currentProfile.groups) do
                local savedGroup = Shared.DeepCopy(defaultProfile.groups[1] or {})

                for gkey, gvalue in pairs(group) do
                    if gkey ~= "entries" and gkey ~= "entryKeys" and gkey ~= "classEntries" then
                        savedGroup[gkey] = Shared.DeepCopy(gvalue)
                    end
                end

                if type(group.classEntries) == "table" then
                    savedGroup.classEntries = Shared.DeepCopy(group.classEntries)
                end

                table.insert(savedProfile.groups, savedGroup)
            end
        end

        savedProfile.version = defaultProfile.version
        aceDB.profiles[profileName] = savedProfile
        return true, nil
    end

    function Profile.GetGlobal()
        local aceDB = getAceDB()
        if not aceDB then return {} end
        if not aceDB.global then
            aceDB.global = {}
        end
        return aceDB.global
    end

    function Profile.ApplyProfile(name)
        local aceDB = getAceDB()
        if not aceDB or type(aceDB.SetProfile) ~= "function" then return false end
        if type(name) ~= "string" or name == "" then return false end

        local current = aceDB:GetCurrentProfile()
        if name == current then return true end

        local ok, err = pcall(function() aceDB:SetProfile(name) end)
        if not ok then
            print("|cFFFF0000KCDM:|r Failed to switch profile: " .. tostring(err))
            return false
        end
        return true
    end
end

internal.ProfileStore = ProfileStore
