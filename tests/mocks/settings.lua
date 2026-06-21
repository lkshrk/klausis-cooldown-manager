local M = {}

function M.setup(_)
    _G.Settings = {}
    _G.Settings.VarType = {
        Boolean = "boolean",
        Number = "number",
        String = "string",
    }
    _G.Settings.CommitFlag = {}
    _G.Settings.Default = {}

    _G.Settings.CreateControlTextContainer = function()
        local container = { data = {} }
        function container:Add(value, label, tooltip)
            table.insert(self.data, { value = value, label = label, tooltip = tooltip })
        end
        function container:AddCheckbox(value, label, tooltip)
            self:Add(value, label, tooltip)
        end
        function container:GetData()
            return self.data
        end
        return container
    end

    _G.Settings.RegisterAddOnSetting = function(_, variable, variableKey, db, varType, name, defaultValue)
        local setting = {
            variable = variable,
            variableKey = variableKey,
            variableType = varType,
            name = name,
            defaultValue = defaultValue,
            _db = db,
        }
        function setting:SetValueChangedCallback(cb)
            self._callback = cb
        end
        function setting:SetValue(value)
            if self._db then
                self._db[variableKey] = value
            end
            if self._callback then
                self._callback(nil, value)
            end
        end
        function setting:GetValue()
            if self._db then
                return self._db[variableKey]
            end
            return self.defaultValue
        end
        return setting
    end

    _G.Settings.CreateCheckbox = function(_, _, _) end
    _G.Settings.CreateSlider = function(_, _, _, _) end
    _G.Settings.CreateSliderOptions = function(min, max, step)
        return { minValue = min, maxValue = max, step = step }
    end
    _G.Settings.CreateDropdown = function(_, _, optionsFn, _)
        if type(optionsFn) == "function" then
            local ok, data = pcall(optionsFn)
            if not ok then
                error("Settings.CreateDropdown options function failed: " .. tostring(data))
            end
            if type(data) ~= "table" then
                error("Settings.CreateDropdown options function must return table from CreateControlTextContainer")
            end
        end
    end

    _G.Settings.RegisterVerticalLayoutCategory = function(name)
        return { name = name, ID = math.random(1, 1000), subcategories = {} }
    end
    _G.Settings.RegisterCanvasLayoutSubcategory = function(parent, _, name)
        return { name = name, ID = math.random(1001, 2000), parent = parent }
    end
    _G.Settings.RegisterAddOnCategory = function(_) end
    _G.Settings.CreateVerticalLayout = function()
        local layout = {}
        function layout:AddInitializer(_) end
        return layout
    end
    _G.Settings.AssignLayoutToCategory = function(_, _) end
    _G.Settings.OpenToCategory = function(_) end
end

function M.reset(_)
    M.setup()
end

return M
