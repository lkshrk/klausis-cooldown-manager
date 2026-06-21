local Config = KCDM.Module("Config")
local internal = Config._internal or {}

internal._profileString = nil

function internal.BuildImportExportArgs()
    local args = {}

    args.desc = {
        type = "description",
        name = internal.t("CONFIG_IMPORT_EXPORT_DESC"),
        order = 0,
        fontSize = "medium",
    }

    args.exportProfileSelect = {
        type = "select",
        name = internal.t("CONFIG_EXPORT_SELECT"),
        order = 10,
        width = "full",
        values = function()
            local names = KCDM.Profile.GetProfileNames()
            local values = {}
            for _, name in ipairs(names) do
                values[name] = name
            end
            return values
        end,
        get = function()
            local selected = internal._selectedExportProfile
            if type(selected) ~= "string" or selected == "" then
                local aceDB = KCDM and KCDM.db
                if aceDB and type(aceDB.GetCurrentProfile) == "function" then
                    local current = aceDB:GetCurrentProfile()
                    if type(current) == "string" and current ~= "" then
                        selected = current
                    end
                end

                if type(selected) ~= "string" or selected == "" then
                    local names = KCDM.Profile.GetProfileNames()
                    selected = names[1]
                end

                internal._selectedExportProfile = selected
                return selected
            end

            local values = KCDM.Profile.GetProfileNames()
            local exists = false
            for _, name in ipairs(values) do
                if name == selected then
                    exists = true
                    break
                end
            end

            if not exists then
                selected = values[1]
                internal._selectedExportProfile = selected
            end

            return internal._selectedExportProfile
        end,
        set = function(_, value)
            internal._selectedExportProfile = value
        end,
    }

    args.profileString = {
        type = "input",
        name = "",
        order = 20,
        width = "full",
        multiline = 6,
        dialogControl = "KCDMMultiLineEditBox",
        get = function()
            return internal._profileString or ""
        end,
        set = function(_, value)
            internal._profileString = value
        end,
    }

    args.buttonRow = {
        type = "description",
        name = "",
        order = 30,
        width = "full",
        dialogControl = "KCDMRow",
        arg = {
            {
                type = "Button",
                width = 0.25,
                text = internal.t("CONFIG_EXPORT_BTN"),
                onClick = function()
                    local name = internal._selectedExportProfile
                    if not name then
                        internal.ShowFeedback(
                            internal.t("CONFIG_EXPORT_NO_PROFILE"),
                            true
                        )
                        return
                    end

                    local str, err = KCDM.Profile.ExportProfile(name)
                    if not str then
                        internal.ShowFeedback(
                            internal.t("CONFIG_EXPORT_FAILED") .. ": " .. tostring(err),
                            true
                        )
                        return
                    end

                    internal._profileString = str
                    internal.RefreshConfigUI()
                end,
            },
            {
                type = "Label",
                width = 0.50,
                text = "",
            },
            {
                type = "Button",
                width = 0.25,
                text = internal.t("CONFIG_IMPORT_BTN"),
                onClick = function()
                    local str = internal._profileString
                    if not str or str == "" then
                        internal.ShowFeedback(
                            internal.t("CONFIG_IMPORT_NO_STRING"),
                            true
                        )
                        return
                    end

                    local name = KCDM.Profile.GetImportedProfileName(str)
                    if not name or name == "" then
                        internal.ShowFeedback(internal.t("CONFIG_IMPORT_INVALID"), true)
                        return
                    end

                    local existing = KCDM.Profile.GetProfileNames()
                    local exists = false
                    for _, n in ipairs(existing) do
                        if n == name then
                            exists = true
                            break
                        end
                    end

                    if exists then
                        name = name .. " (2)"
                    end

                    local _, err = KCDM.Profile.ImportProfile(str, name)
                    if err then
                        internal.ShowFeedback(
                            internal.t("CONFIG_IMPORT_FAILED") .. ": " .. tostring(err),
                            true
                        )
                        return
                    end

                    -- Switch to imported profile
                    local aceDB = KCDM.DB and KCDM.DB.GetAceDB and KCDM.DB.GetAceDB()
                    if aceDB and type(aceDB.SetProfile) == "function" then
                        aceDB:SetProfile(name)
                    end

                    internal._profileString = nil
                    internal.ShowFeedback(internal.t("CONFIG_IMPORT_SUCCESS") .. ": " .. name)
                end,
            },
        },
    }

    return args
end

Config._internal = internal
KCDM.Config = Config
