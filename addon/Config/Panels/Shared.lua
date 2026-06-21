-- Config/Panels/Shared.lua — Generic panel section builder used by all config panel files.
-- Anchor utilities: Config/Panels/AnchorUtils.lua
-- Font utilities:   Config/Panels/FontUtils.lua

local Config = KCDM.Module("Config")
local internal = Config._internal or {}

function internal.BuildSection(key, order, title, optionDefs, addSpacer)
    local result = {}

    if addSpacer then
        result[key .. "Spacer"] = {
            type = "description",
            name = "\n",
            order = order,
            fontSize = "small",
        }
        order = order + 1
    end

    local groupArgs = {}
    for i, opt in ipairs(optionDefs) do
        groupArgs[opt.key] = {
            name = opt.name or "",
            desc = opt.desc,
            type = opt.type,
            order = i,
            width = opt.width,
            relWidth = opt.relWidth,
            min = opt.min,
            max = opt.max,
            step = opt.step,
            multiline = opt.multiline,
            values = opt.values,
            sorting = opt.sorting,
            hidden = opt.hidden,
            disabled = opt.disabled,
            hasAlpha = opt.hasAlpha,
            dialogControl = opt.dialogControl,
            arg = opt.arg,
            get = opt.get,
            set = opt.set,
            func = opt.func,
            confirm = opt.confirm,
            confirmText = opt.confirmText,
            fontSize = opt.fontSize,
        }
    end

    result[key .. "Group"] = {
        type = "group",
        name = title,
        order = order,
        inline = true,
        args = groupArgs,
    }

    return result
end

Config._internal = internal
KCDM.Config = Config
