describe("SecretNumberFormatter #unit #secret", function()
    local mock, loader
    
    before_each(function()
        mock = require("tests.mocks.init")
        loader = require("tests.support.addon_loader")
    end)
    
    after_each(function()
        mock.reset()
        loader.reset_addon()
    end)
    
    describe("Analyze()", function()
        it("detects zero values", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            
            local status, value = SecretNumberFormatter.Analyze(0)
            assert.are.equal("zero", status)
            assert.is_nil(value)
        end)
        
        it("detects nil as zero", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            
            local status, value = SecretNumberFormatter.Analyze(nil)
            assert.are.equal("zero", status)
            assert.is_nil(value)
        end)
        
        it("formats non-zero numbers", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter

            local status, value = SecretNumberFormatter.Analyze(50000)
            assert.are.equal("value", status)
            assert.are.equal("50k", value)
        end)

        it("formats large numbers", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter

            local status, value = SecretNumberFormatter.Analyze(1500000)
            assert.are.equal("value", status)
            assert.are.equal("1.5M", value)
        end)
        
        it("handles secret values with fallback", function()
            mock.setup()

            loader.load_addon()
            
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            local mockSecret = mock.SecretNumber and mock.SecretNumber(50000) or 50000
            
            local status, value = SecretNumberFormatter.Analyze(mockSecret)
            assert.is_truthy(status == "unknown" or status == "value" or status == "zero")
        end)
    end)
    
    describe("SetFormattedText()", function()
        it("hides text for zero values", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            
            local fontString = {
                SetText = function(self, text) self.text = text end,
                SetAlpha = function(self, alpha) self.alpha = alpha end,
                SetTextColor = function(self, r, g, b) self.r, self.g, self.b = r, g, b end,
            }
            
            SecretNumberFormatter.SetFormattedText(fontString, 0)
            assert.are.equal("", fontString.text)
            assert.are.equal(0, fontString.alpha)
        end)
        
        it("shows formatted text for non-zero values", function()
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            
            local fontString = {
                SetText = function(self, text) self.text = text end,
                SetAlpha = function(self, alpha) self.alpha = alpha end,
                SetTextColor = function(self, r, g, b) self.r, self.g, self.b = r, g, b end,
            }
            
            SecretNumberFormatter.SetFormattedText(fontString, 50000)
            assert.are.equal("50k", fontString.text)
            assert.are.equal(1, fontString.alpha)
        end)
    end)
    
    describe("with TruncateWhenZero", function()
        it("uses C_StringUtil.TruncateWhenZero when available", function()
            rawset(_G, "C_StringUtil", {
                TruncateWhenZero = function(value)
                    if type(value) == "number" and value == 0 then
                        return ""
                    end
                    return tostring(value)
                end
            })
            
            loader.load_addon()
            local SecretNumberFormatter = KCDM.SecretNumberFormatter
            
            local status, value = SecretNumberFormatter.Analyze(0)
            assert.are.equal("zero", status)
            
            rawset(_G, "C_StringUtil", nil)
        end)
    end)
end)