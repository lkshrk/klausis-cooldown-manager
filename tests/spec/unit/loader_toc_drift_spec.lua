---@diagnostic disable: need-check-nil
describe("addon_loader TOC drift protection #unit", function()
    local loader

    setup(function()
        loader = require("tests.support.addon_loader")
    end)

    local EXPECTED_LIBS = {
        "Libs/LibDeflate.lua",
        "Libs/LibSerialize.lua",
    }

    local function parse_toc_first_party_files()
        local toc_path = loader.addon_base_path .. "/KCDM.toc"
        local file = io.open(toc_path, "r")
        assert.is_not_nil(file, "Could not open TOC file: " .. toc_path)

        local first_party_files = {}

        for line in file:lines() do
            if not line:match("^##") and line:match("%S") then
                if not line:match("^[Ll]ibs/") then
                    table.insert(first_party_files, line)
                end
            end
        end

        file:close()
        return first_party_files
    end

    local function get_loader_first_party_files()
        local first_party = {}
        for _, entry in ipairs(loader.TOC_FILES) do
            if not entry:match("^[Ll]ibs/") then
                table.insert(first_party, entry)
            end
        end
        return first_party
    end

    it("loader includes required libs before first-party files", function()
        for i, expected_lib in ipairs(EXPECTED_LIBS) do
            assert.are.equal(
                expected_lib,
                loader.TOC_FILES[i],
                string.format(
                    "Expected lib at position %d to be '%s', got '%s'",
                    i,
                    expected_lib,
                    loader.TOC_FILES[i] or "(nil)"
                )
            )
        end
    end)

    it("loader first-party files match TOC order and entries", function()
        local toc_files = parse_toc_first_party_files()
        local loader_files = get_loader_first_party_files()

        assert.are.equal(
            #toc_files,
            #loader_files,
            string.format(
                "TOC has %d first-party files but loader has %d first-party files",
                #toc_files,
                #loader_files
            )
        )

        for i, toc_entry in ipairs(toc_files) do
            local loader_entry = loader_files[i]
            assert.are.equal(
                toc_entry,
                loader_entry,
                string.format(
                    "TOC/loader mismatch at position %d: TOC has '%s', loader has '%s'",
                    i,
                    toc_entry,
                    loader_entry or "(nil)"
                )
            )
        end
    end)

    it("loader includes StockCDM module before Profile module", function()
        local found_stock_idx = nil
        local found_profile_idx = nil

        for i, file in ipairs(loader.TOC_FILES) do
            if file == "Services/StockCDM.lua" then
                found_stock_idx = i
            elseif file == "Profile.lua" then
                found_profile_idx = i
            end
        end

        assert.is_not_nil(found_stock_idx, "Services/StockCDM.lua missing from loader")
        assert.is_not_nil(found_profile_idx, "Profile.lua missing from loader")
        assert.is_true(
            found_stock_idx < found_profile_idx,
            string.format(
                "StockCDM (idx %d) must load before Profile (idx %d)",
                found_stock_idx,
                found_profile_idx
            )
        )
    end)
end)
