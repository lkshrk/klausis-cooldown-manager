local Config = KCDM.Module("Config")
local internal = Config._internal or {}

local function buildSpecProfileArgs()
    local args = {}

    args.specProfilesEnabled = {
        type = "toggle",
        name = internal.t("CONFIG_SPEC_PROFILES_ENABLE"),
        desc = internal.t("CONFIG_SPEC_PROFILES_ENABLE_DESC"),
        get = function()
            return KCDM.Profile.GetSpecProfilesEnabled()
        end,
        set = function(_, val)
            KCDM.Profile.SetSpecProfilesEnabled(val)
            internal.RefreshConfigUI()
        end,
        order = 1,
        width = "full",
    }

    local specs = KCDM.Profile.GetAllSpecs()
    local numSpecs = #specs
    local dropdownWidth = "full"
    local relWidth = nil
    if numSpecs == 2 or numSpecs == 4 then
        dropdownWidth = "half"
    elseif numSpecs == 3 then
        dropdownWidth = "relative"
        relWidth = 0.33
    end

    for i, spec in ipairs(specs) do
        args["specProfile" .. spec.id] = {
            type = "select",
            name = spec.name,
            get = function()
                return KCDM.Profile.GetSpecProfileMapping(spec.id) or ""
            end,
            set = function(_, val)
                KCDM.Profile.SetSpecProfileMapping(spec.id, val)
                if KCDM.Profile.GetSpecProfilesEnabled() and KCDM.Profile.GetCurrentSpecID() == spec.id then
                    KCDM.Profile.ApplyProfile(val)
                end
            end,
            values = function()
                local names = KCDM.Profile.GetProfileNames()
                local values = {}
                for _, name in ipairs(names) do
                    values[name] = name
                end
                return values
            end,
            disabled = function()
                return not KCDM.Profile.GetSpecProfilesEnabled()
            end,
            order = 10 + i,
            width = dropdownWidth,
            relWidth = relWidth,
        }
    end

    return args
end

function internal.BuildProfilesTab()
    if not (KCDM.DB and KCDM.DB.GetAceDB and internal.AceDBOptions) then
        return
    end

    local aceDB = KCDM.DB.GetAceDB()
    if not aceDB then
        return
    end

    local aceDBOpts = internal.AceDBOptions:GetOptionsTable(aceDB)
    aceDBOpts.name = ""
    aceDBOpts.order = 10
    aceDBOpts.inline = true

    return {
        type = "group",
        name = internal.t("CONFIG_TAB_PROFILES"),
        desc = internal.t("CONFIG_TAB_PROFILES_DESC"),
        order = 6,
        args = {
            aceDBOpts = aceDBOpts,
            specProfilesSpacer = {
                type = "description",
                name = "\n",
                order = 90,
                fontSize = "medium",
            },
            specProfileGroup = {
                type = "group",
                name = internal.t("CONFIG_SPEC_PROFILES_GROUP"),
                order = 100,
                inline = true,
                args = buildSpecProfileArgs(),
            },
        },
    }
end

Config._internal = internal
KCDM.Config = Config
