local M = {}

M.addon_base_path = "addon"

M.TOC_FILES = {
  "Libs/LibDeflate.lua",
  "Libs/LibSerialize.lua",
  "Core/Loader.lua",
  "Core/Secret.lua",
  "Core/Duration.lua",
  "Core/Error.lua",
  "Core/Utils.lua",
  "Core/Data/MagicValues.lua",
  "Services/Visibility.lua",
  "Core/API/Spell.lua",
  "Core/API/Item.lua",
  "Core/API/Aura.lua",
  "Core/API/Spellbook.lua",
  "Core/API/Container.lua",
  "Core/ApiService.lua",
  "Core/Data/DB/init.lua",
  "Core/Data/DB/Config.lua",
  "Core/Data/DB/Groups.lua",
  "Core/Data/Entry.lua",
  "Core/Data/AuraMapping.lua",
  "Core/Data/AuraCache.lua",
  "Core/Data/CDMBridge.lua",
  "Core/Data/DataStore.lua",
  "Core/Query/Cooldown.lua",
  "Services/AuraService.lua",
  "Core/Query/SpellIndex.lua",
  "Core/Query/SpecFilter.lua",
  "Core/Events/init.lua",
  "Core/Events/Registry.lua",
  "Core/Events/Handlers.lua",
  "Core/Events/Handlers/Cooldown.lua",
  "Core/Events/Handlers/AuraEvent.lua",
  "Core/Events/Handlers/Player.lua",
  "Services/StockCDM.lua",
  "Services/Autocomplete.lua",
  "Services/SecretNumberFormatter.lua",

  "Profile/Shared.lua",
  "Profile/Defaults.lua",
  "Profile/Validation.lua",
  "Profile/Store.lua",
  "Profile/Codec.lua",
  "Profile/SpecMapping.lua",
  "Profile.lua",
  "UI/Container.lua",
  "UI/Font.lua",
  "UI/Icons/Glow.lua",
  "UI/Layout.lua",
  "UI/Icons/Pool.lua",
  "UI/Icons/Cooldown.lua",
  "UI/ResourceBar/PowerDetection.lua",
  "UI/ResourceBar/Frame.lua",
  "UI/ResourceBar/Labels.lua",
  "UI/ResourceBar/Config.lua",
  "UI/ResourceBar/Prediction.lua",
  "UI/ResourceBar/Absorb.lua",
  "UI/ResourceBar/init.lua",
  "UI/CastBar/Config.lua",
  "UI/CastBar/Frame.lua",
  "UI/CastBar/init.lua",
  "UI/init.lua",
  "Config/init.lua",
  "Config/Components.lua",
  "Config/Widgets/Row.lua",
  "Config/Panels/Shared.lua",
  "Config/Panels/AnchorUtils.lua",
  "Config/Panels/FontUtils.lua",
  "Config/Panels/Display.lua",
  "Config/Panels/Text.lua",
  "Config/Panels/General.lua",
  "Config/Panels/Group.lua",
  "Config/Panels/Profiles.lua",
  "Config/Panels/Advanced.lua",
  "Config/Panels/ImportExport.lua",
  "Config/Panels/ResourceBar.lua",
  "Config/Panels/CastBar.lua",
  "Config/Widgets/IconButton.lua",
  "Config/Widgets/MultiLineEditBox.lua",

  "Debug/Debug.lua",
  "Services/Slash/init.lua",
  "Services/Slash/Search.lua",
  "Services/Slash/Commands.lua",
  "Localization/enUS.lua",
  "Init.lua",
}

function M.load_addon()
  local mock = require("tests.mocks.init")
  mock.setup()

  for _, file in ipairs(M.TOC_FILES) do
    local full_path = M.addon_base_path .. "/" .. file
    local ok, err = pcall(dofile, full_path)
    if not ok then
      error("Failed to load " .. full_path .. ": " .. tostring(err))
    end
  end
  return rawget(_G, "KCDM")
end

function M.reset_addon()
  for name in pairs(package.loaded) do
    if name:match("^KCDM") then
      package.loaded[name] = nil
    end
  end
  rawset(_G, "KCDM", nil)
  rawset(_G, "KCDMDB", nil)
  rawset(_G, "KCDMErrors", nil)
end

return M
