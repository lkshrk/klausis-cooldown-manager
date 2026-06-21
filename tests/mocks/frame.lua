---@diagnostic disable: unused-local
local M = {}
local unpackValues = rawget(table, "unpack") or rawget(_G, "unpack")

local function makeFrame(frameType, frameName, parent)
    local points = {}
    local frame = {
        _frameType = frameType,
        _frameName = frameName,
        _parent = parent,
        events = {},
        hidden = true,
        _startedMoving = false,
        _stoppedMoving = false,
        _frameStrata = "MEDIUM",
    }

    function frame:RegisterEvent(event)
        self.events[#self.events + 1] = event
    end

    function frame:Show()
        self.hidden = false
    end

    function frame:Hide()
        self.hidden = true
    end

    function frame:SetPoint(point, relFrame, relPoint, x, y)
        local entry = { point = point, relFrame = relFrame, relPoint = relPoint, x = x or 0, y = y or 0 }
        points[#points + 1] = entry
    end

    function frame:GetPoint(idx)
        local p = points[idx or 1]
        if not p then return nil end
        return p.point, p.relFrame, p.relPoint, p.x, p.y
    end

    function frame:GetNumPoints()
        return #points
    end

    function frame:StartMoving()
        self._startedMoving = true
    end

    function frame:StopMovingOrSizing()
        self._stoppedMoving = true
    end

    function frame:CreateTexture(_, _)
        local tex = {
            _width = 0, _height = 0,
            _point = nil,
            _points = {},
            _hidden = true,
            _alpha = 1.0,
        }
        function tex:SetSize(w, h) tex._width, tex._height = w, h end
        function tex:SetPoint(p, rf, rp, x, y)
            local entry = { p = p, rf = rf, rp = rp, x = x, y = y,
                            point = p, offsetX = x, offsetY = y }
            tex._point = entry
            tex._points[#tex._points + 1] = entry
        end
        function tex:ClearAllPoints() tex._point = nil; tex._points = {} end
        function tex:SetTexture(path) tex._texture = path end
        function tex:SetColorTexture(r, g, b, a) tex._colorTexture = { r, g, b, a } end
        function tex:SetAllPoints(f) tex._allPoints = f end
        function tex:SetTexCoord(...) tex._texCoords = { ... } end
        function tex:GetTexCoord()
            local coords = tex._texCoords or { 0, 1, 0, 1 }
            return coords[1], coords[2], coords[3], coords[4]
        end
        function tex:SetAlpha(a) tex._alpha = a end
        function tex:GetAlpha() return tex._alpha end
        function tex:Show() tex._hidden = false end
        function tex:Hide() tex._hidden = true end
        function tex:SetBlendMode(mode) tex._blendMode = mode end
        function tex:SetVertexColor(r, g, b, a) tex._vertexColor = { r, g, b, a } end
        function tex:SetWidth(w) tex._width = w end
        function tex:SetHeight(h) tex._height = h end
        return tex
    end

    function frame:CreateFontString(_, _, template)
        local fsPoints = {}
        local fs = {
            _text = "",
            _hidden = true,
            _fontFace = nil,
            _fontSize = nil,
            _fontFlags = nil,
            _textColor = { 1, 1, 1, 1 },
        }

        -- Templates set font implicitly in WoW
        local KNOWN_FONTS = {
            ["NumberFontNormal"] = { "Fonts\\FRIZQT__.TTF", 14, "OUTLINE" },
            ["GameFontNormal"] = { "Fonts\\FRIZQT__.TTF", 12, "" },
            ["GameFontHighlight"] = { "Fonts\\FRIZQT__.TTF", 12, "" },
            ["GameFontNormalSmall"] = { "Fonts\\FRIZQT__.TTF", 10, "" },
            ["GameFontDisable"] = { "Fonts\\FRIZQT__.TTF", 12, "" },
            ["GameFontDisableSmall"] = { "Fonts\\FRIZQT__.TTF", 10, "" },
            ["ChatFontNormal"] = { "Fonts\\FRIZQT__.TTF", 12, "" },
        }
        if template and KNOWN_FONTS[template] then
            local fontInfo = KNOWN_FONTS[template]
            fs._fontFace = fontInfo[1]
            fs._fontSize = fontInfo[2]
            fs._fontFlags = fontInfo[3]
        end

        function fs:SetText(text)
            if not fs._fontFace then
                error("FontString:SetText(): Font not set", 2)
            end
            fs._text = tostring(text)
        end
        function fs:SetFormattedText(fmt, ...)
            if not fs._fontFace then
                error("FontString:SetFormattedText(): Font not set", 2)
            end

            local args = { ... }
            for index, value in ipairs(args) do
                if type(value) == "table" and type(getmetatable(value)) == "table"
                    and getmetatable(value).__index == M._SecretNumberMeta then
                    args[index] = value._value
                end
            end

            fs._text = string.format(fmt, unpackValues(args))
        end
        function fs:GetText() return fs._text end
        function fs:SetPoint(p, rf, rp, x, y)
            local relFrame = rf
            local relPoint = rp
            local offsetX = x
            local offsetY = y

            if type(rf) == "number" then
                relFrame = nil
                relPoint = nil
                offsetX = rf
                offsetY = type(rp) == "number" and rp or 0
            end

            local entry = {
                p = p,
                rf = relFrame,
                rp = relPoint,
                x = offsetX or 0,
                y = offsetY or 0,
            }
            fsPoints[#fsPoints + 1] = entry
            fs._point = entry
        end
        function fs:GetPoint(idx)
            local point = fsPoints[idx or 1]
            if not point then
                return nil
            end
            return point.p, point.rf, point.rp, point.x, point.y
        end
        function fs:ClearAllPoints()
            fsPoints = {}
            fs._point = nil
        end
        function fs:SetFont(face, size, flags)
            fs._fontFace = face
            fs._fontSize = size
            fs._fontFlags = flags
        end
        function fs:GetFont()
            return fs._fontFace, fs._fontSize, fs._fontFlags
        end
        function fs:SetTextColor(r, g, b, a)
            fs._textColor = { r, g, b, a }
        end
        function fs:GetTextColor()
            local color = fs._textColor or { 1, 1, 1, 1 }
            return color[1], color[2], color[3], color[4]
        end
        function fs:Show() fs._hidden = false end
        function fs:Hide() fs._hidden = true end
        function fs:SetDrawLayer(layer, subLevel)
            fs._drawLayer = layer
            fs._drawSubLevel = subLevel
        end
        function fs:SetJustifyH(justify)
            fs._justifyH = justify
        end
        function fs:GetJustifyH()
            return fs._justifyH or "LEFT"
        end
        return fs
    end

    function frame:SetAllPoints(f)
        self._allPoints = f
    end

    function frame:SetHideCountdownNumbers(flag)
        self._hideCountdown = flag
    end

    function frame:GetRegions()
        -- Cooldown frames have a built-in countdown FontString (BCM pattern)
        if frameType == "Cooldown" then
            if not self._countdownText then
                self._countdownText = {
                    _text = "",
                    _hidden = true,
                    _fontFace = "Fonts\\FRIZQT__.TTF",
                    _fontSize = 14,
                    _fontFlags = "OUTLINE",
                    _textColor = { 1, 1, 1, 1 },
                }
                function self._countdownText:GetObjectType() return "FontString" end
                function self._countdownText:SetText(text) self._text = text end
                function self._countdownText:GetText() return self._text end
                function self._countdownText:SetFont(f, s, fl)
                    self._fontFace, self._fontSize, self._fontFlags = f, s, fl
                end
                function self._countdownText:GetFont() return self._fontFace, self._fontSize, self._fontFlags end
                function self._countdownText:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
                function self._countdownText:GetTextColor() local c = self._textColor; return c[1], c[2], c[3], c[4] end
                function self._countdownText:ClearAllPoints() end
                function self._countdownText:SetPoint() end
                function self._countdownText:Show() self._hidden = false end
                function self._countdownText:Hide() self._hidden = true end
                function self._countdownText:IsShown() return not self._hidden end
            end
            return self._countdownText
        end
        return nil
    end

    function frame:SetCooldown(startTime, duration, modRate)
        self._setCooldownArgs = {
            startTime = startTime,
            duration = duration,
            modRate = modRate,
        }
        self._setCooldownCount = (self._setCooldownCount or 0) + 1
        if self._setCooldownShouldError == true then
            error("SetCooldown failed")
        end
    end

    function frame:SetCooldownFromExpirationTime(expirationTime, duration, modRate)
        self._setCooldownFromExpirationTimeArgs = {
            expirationTime = expirationTime,
            duration = duration,
            modRate = modRate,
        }
        self._setCooldownFromExpirationTimeCount = (self._setCooldownFromExpirationTimeCount or 0) + 1
    end

    function frame:SetCooldownFromDurationObject(durationObject, clearIfZero)
        local snapshot = nil
        if type(durationObject) == "table" then
            snapshot = {
                startTime = type(durationObject.GetStartTime) == "function" and durationObject:GetStartTime() or nil,
                endTime = type(durationObject.GetEndTime) == "function" and durationObject:GetEndTime() or nil,
                duration = type(durationObject.GetTotalDuration) == "function"
                    and durationObject:GetTotalDuration() or nil,
                modRate = type(durationObject.GetModRate) == "function" and durationObject:GetModRate() or nil,
                isZero = type(durationObject.IsZero) == "function" and durationObject:IsZero() or nil,
            }
        end

        self._setCooldownFromDurationObjectArgs = {
            durationObject = durationObject,
            clearIfZero = clearIfZero,
            snapshot = snapshot,
        }
        self._setCooldownFromDurationObjectCount = (self._setCooldownFromDurationObjectCount or 0) + 1
        if self._setCooldownFromDurationObjectShouldError == true then
            error("SetCooldownFromDurationObject failed")
        end
    end

    function frame:SetTimerDuration(durationObject, interpolation, direction)
        local snapshot = nil
        if type(durationObject) == "table" then
            snapshot = {
                startTime = type(durationObject.GetStartTime) == "function" and durationObject:GetStartTime() or nil,
                endTime = type(durationObject.GetEndTime) == "function" and durationObject:GetEndTime() or nil,
                duration = type(durationObject.GetTotalDuration) == "function"
                    and durationObject:GetTotalDuration() or nil,
                modRate = type(durationObject.GetModRate) == "function" and durationObject:GetModRate() or nil,
            }
        end

        self._setTimerDurationArgs = {
            durationObject = durationObject,
            interpolation = interpolation,
            direction = direction,
            snapshot = snapshot,
        }
        self._setTimerDurationCount = (self._setTimerDurationCount or 0) + 1
    end

    function frame:SetReverse(reverse)
        self._reverse = reverse == true
    end

    function frame:SetDrawSwipe(drawSwipe)
        self._drawSwipe = drawSwipe == true
    end

    function frame:SetCountdownAbbrevThreshold(threshold)
        self._countdownAbbrevThreshold = threshold
    end

    function frame:SetCountdownFont(fontFace, fontSize, fontFlags)
        self._countdownFontFace = fontFace
        self._countdownFontSize = fontSize
        self._countdownFontFlags = fontFlags
    end

    function frame:SetSwipeColor(r, g, b, a)
        self._swipeColor = { r = r, g = g, b = b, a = a }
    end

    function frame:SetSwipeTexture(texture, r, g, b, a)
        self._swipeTexture = texture
        if r ~= nil or g ~= nil or b ~= nil or a ~= nil then
            self._swipeTextureColor = { r = r, g = g, b = b, a = a }
        else
            self._swipeTextureColor = nil
        end
    end

    function frame:SetOwner(f, anchor)
        self._owner = f
        self._anchor = anchor
    end

    function frame:SetSpellByID(id)
        self._spellID = id
    end

    function frame:SetItemByID(id)
        self._itemID = id
    end

    function frame:SetWidth(w) self._width = w end
    function frame:SetHeight(h) self._height = h end
    function frame:GetWidth() return self._width or 100 end
    function frame:GetHeight() return self._height or 100 end
    function frame:SetSize(w, h) self._width, self._height = w, h end
    function frame:GetSize() return self._width or 100, self._height or 100 end
    function frame:EnableMouse(enabled) self._mouseEnabled = enabled end
    function frame:SetMovable(movable) self._movable = movable end
    function frame:SetClampedToScreen(clamped) self._clamped = clamped end
    function frame:SetClampRectInsets(...) self._clampInsets = { ... } end
    function frame:RegisterForDrag(...) self._dragButtons = { ... } end
    function frame:SetScript(script, fn) self._scripts = self._scripts or {}; self._scripts[script] = fn end
    function frame:GetScript(script) return self._scripts and self._scripts[script] end
    function frame:SetParent(newParent) self._parent = newParent end
    function frame:GetParent() return self._parent end
    function frame:GetChildren() return {} end
    function frame:GetName() return self._frameName end
    function frame:SetID(id) self._id = id end
    function frame:GetID() return self._id end
    function frame:IsShown() return not self.hidden end
    function frame:IsVisible() return not self.hidden end
    function frame:IsProtected() return self._protected == true end
    function frame:ClearAllPoints() self._points = {} end
    function frame:GetFrameLevel() return self._frameLevel or 1 end
    function frame:SetFrameLevel(level) self._frameLevel = level end
    function frame:SetFrameStrata(strata) self._frameStrata = strata end
    function frame:GetFrameStrata() return self._frameStrata end
    function frame:SetAutoFocus(enabled) self._autoFocus = enabled end
    function frame:SetMaxLetters(max) self._maxLetters = max end
    function frame:SetText(text) self._text = text or "" end
    function frame:GetText() return self._text or "" end
    function frame:HighlightText() end
    function frame:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
    function frame:GetTextColor() local c = self._textColor or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
    function frame:SetStatusBarTexture(path)
        self._statusBarTexturePath = path
        self._statusBarTextureObject = self._statusBarTextureObject or self:CreateTexture(nil, "ARTWORK")
        self._statusBarTextureObject:SetTexture(path)
    end
    function frame:GetStatusBarTexture()
        return self._statusBarTextureObject
    end
    function frame:SetMinMaxValues(minValue, maxValue)
        self._minMaxValues = { minValue, maxValue }
    end
    function frame:SetValue(value)
        self._value = value
    end
    function frame:GetValue()
        return self._value
    end
    function frame:SetStatusBarColor(r, g, b, a) self._statusBarColor = { r, g, b, a } end
    function frame:SetReverseFill(reverse) self._reverseFill = reverse == true end
    function frame:GetReverseFill() return self._reverseFill == true end
    function frame:GetStatusBarColor()
        local c = self._statusBarColor or { 1, 1, 1, 1 }
        return c[1], c[2], c[3], c[4]
    end
    function frame:SetFontObject() end
    function frame:SetFocus() end
    function frame:ClearFocus() end

    frame._scriptHandlers = {}
    frame._scripts = {}

    setmetatable(frame, {
        __index = function(_, k)
            local firstChar = k:sub(1, 1)
            if firstChar:match("%u") then
                return function() end
            end
            return nil
        end,
    })

    return frame
end

-- === Secret Value Simulation ===
-- Wraps a number so that comparison/arithmetic errors, simulating WoW 12.0+ secret values.
-- type() returns "number" but arithmetic/comparison operations fail.

local SecretNumber = {}
SecretNumber.__index = SecretNumber

function SecretNumber.__tostring(self)
    return tostring(self._value)
end

-- WoW 12.0 contract: secret values concatenate with strings. Mock returns
-- plain string so SetFormattedText can forward to _text; production path
-- produces a secret string that the widget renders natively.
function SecretNumber.__concat(a, b)
    return tostring(a) .. tostring(b)
end

-- Identity comparison semantics — matches WoW secret behavior:
-- secret == 0 → false, secret ~= 0 → true (never errors)
-- secret == sameSecret → true, secret == differentSecret → false
function SecretNumber.__lt(a, b) error("attempt to compare a secret number value", 2) end
function SecretNumber.__le(a, b) error("attempt to compare a secret number value", 2) end
function SecretNumber.__eq(a, b)
    if rawequal(a, b) then return true end
    return false
end
function SecretNumber.__ne(a, b)
    return not SecretNumber.__eq(a, b)
end

-- All arithmetic metamethods error
function SecretNumber.__add(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__sub(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__mul(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__div(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__mod(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__pow(a, b) error("attempt to perform arithmetic on a secret number value", 2) end
function SecretNumber.__unm(a) error("attempt to perform arithmetic on a secret number value", 2) end

function SecretNumber:type() return "number" end

function M.makeSecretNumber(value)
    return setmetatable({ _value = value }, SecretNumber)
end

-- Check if a value is a secret number (for test assertions)
function M.isSecretNumber(v)
    return type(v) == "table" and getmetatable(v) == SecretNumber
end

M._SecretNumberMeta = SecretNumber

function M.setup(state)
    state.createFrameCount = state.createFrameCount or 0
    state.createdFrames = state.createdFrames or {}

    rawset(_G, "CreateFrame", function(frameType, name, parent, template)
        state.createFrameCount = state.createFrameCount + 1
        local frame = makeFrame(frameType, name, parent)
        frame._template = template
        state.createdFrames[#state.createdFrames + 1] = frame
        return frame
    end)
end

function M.reset(state)
    state.createFrameCount = 0
    state.createdFrames = {}
end

M.makeFrame = makeFrame

return M
