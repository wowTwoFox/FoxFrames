local addonName, addon = ...

assert(addon and addon.Constants, "FoxFrames: addon table or Constants missing (load order issue)")

local Constants = addon.Constants
local anchorPoints = Constants.ANCHOR_POINTS
local flipVerticalAnchorPoints = Constants.FLIP_VERTICAL_ANCHOR_POINTS
local flipHorizontalAnchorPoints = Constants.FLIP_HORIZONTAL_ANCHOR_POINTS

local Object = {}
Object.__index = Object -- When a key is missing, look in BlizzardSettings

function Object:New()
    local instance = setmetatable({}, Object)
    return instance
end

function Object:IsGroupUnit(unit)
    if type(unit) ~= "string" then
        return false
    end

    return unit == "player" or unit:find("^party%d+$") ~= nil or unit:find("^raid%d+$") ~= nil
end

function Object:IsDebugEnabled()
    local globals = addon.GlobalsDB
    local profile = globals and globals.GetDBProfile and globals:GetDBProfile()
    return profile ~= nil and profile.debug == true
end

function Object:SetDebugEnabled(enabled)
    local globals = addon.GlobalsDB
    local profile = globals and globals.GetDBProfile and globals:GetDBProfile()
    if profile then
        profile.debug = enabled and true or nil
    end
end

local LOG_MAX_DEPTH = 2
local LOG_MAX_ENTRIES = 12
local LOG_MAX_LENGTH = 400

local function FormatLogValue(value, depth)
    if issecretvalue and issecretvalue(value) then
        return "<secret>"
    end

    local valueType = type(value)
    if valueType == "string" then
        return depth == 0 and value or string.format("%q", value)
    elseif valueType == "number" or valueType == "boolean" or valueType == "nil" then
        return tostring(value)
    elseif valueType == "function" then
        return "<function>"
    elseif valueType ~= "table" then
        return "<" .. valueType .. ">"
    end

    -- WoW frames are tables with an object type; show their name instead of walking them.
    if type(value.GetObjectType) == "function" then
        local okType, objectType = pcall(value.GetObjectType, value)
        local okName, name = false, nil
        if type(value.GetName) == "function" then
            okName, name = pcall(value.GetName, value)
        end
        if not okType and not okName then
            return "<forbidden frame>"
        end
        return string.format("<%s %s>", okType and tostring(objectType) or "Frame", okName and tostring(name or "unnamed") or "forbidden")
    end

    if depth >= LOG_MAX_DEPTH then
        return "{...}"
    end

    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(x, y)
        return tostring(x) < tostring(y)
    end)

    local parts = {}
    for index, key in ipairs(keys) do
        if index > LOG_MAX_ENTRIES then
            parts[#parts + 1] = string.format("... +%d more", #keys - LOG_MAX_ENTRIES)
            break
        end
        parts[#parts + 1] = tostring(key) .. "=" .. FormatLogValue(value[key], depth + 1)
    end

    return "{" .. table.concat(parts, ", ") .. "}"
end

function Object:FormatLogValue(value)
    local ok, text = pcall(FormatLogValue, value, 0)
    if not ok then
        return "<unprintable>"
    end

    if #text > LOG_MAX_LENGTH then
        text = text:sub(1, LOG_MAX_LENGTH) .. "..."
    end
    return text
end

function Object:Log(title, ...)
    local DevTool = rawget(_G, "DevTool")
    local titleText = tostring(title or "")
    local titleWithDate = date("%H:%M:%S") .. " " .. titleText

    local argc = select("#", ...)
    local logObject
    if argc <= 0 then
        logObject = title
    elseif argc == 1 then
        logObject = select(1, ...)
        if logObject == nil then
            logObject = title
        end
    else
        logObject = { n = argc, ... }
    end

    if self:IsDebugEnabled() then
        local detail = ""
        if argc > 0 then
            detail = ": " .. self:FormatLogValue(argc == 1 and logObject or { ... })
        end
        print("|cffff9900[FF " .. date("%H:%M:%S") .. "]|r " .. titleText .. detail)
    end

    if DevTool and DevTool.AddData then
        pcall(DevTool.AddData, DevTool, logObject, titleWithDate)
    end
end

function Object:ShallowCopy(source, options)
    if source == nil then
        return source, nil
    end

    options = type(options) == "table" and options or nil
    local skipPrefixes = options and options.skipPrefixes
    local skipTypes = options and options.skipTypes

    local skipPrefixesTable = type(skipPrefixes) == "table" and skipPrefixes or nil
    local skipTypesTable = type(skipTypes) == "table" and skipTypes or nil

    local hasSkipPrefixes = skipPrefixesTable ~= nil and (#skipPrefixesTable > 0 or next(skipPrefixesTable) ~= nil)
    local hasSkipTypes = skipTypesTable ~= nil and (#skipTypesTable > 0 or next(skipTypesTable) ~= nil)

    if not hasSkipPrefixes and not hasSkipTypes then
        return source, nil
    end

    local skipTypeSet
    if hasSkipTypes and skipTypesTable ~= nil then
        skipTypeSet = {}
        if #skipTypesTable > 0 then
            for _, t in ipairs(skipTypesTable) do
                if type(t) == "string" and t ~= "" then
                    skipTypeSet[t] = true
                end
            end
        else
            for t, enabled in pairs(skipTypesTable) do
                if enabled and type(t) == "string" and t ~= "" then
                    skipTypeSet[t] = true
                end
            end
        end
        if next(skipTypeSet) == nil then
            skipTypeSet = nil
        end
    end

    local copied = {}
    local skippedKeys = {}
    for k, v in pairs(source) do
        local keyString = type(k) == "string" and k or nil

        local shouldSkip = false

        if hasSkipPrefixes and skipPrefixesTable ~= nil and keyString then
            local lowerKey = keyString:lower()
            for _, prefix in ipairs(skipPrefixesTable) do
                if type(prefix) == "string" and prefix ~= "" and lowerKey:sub(1, #prefix) == prefix:lower() then
                    shouldSkip = true
                    break
                end
            end
        end

        if not shouldSkip and skipTypeSet then
            local valueType = type(v)
            if skipTypeSet[valueType] then
                shouldSkip = true
            end
        end

        if shouldSkip then
            if keyString then
                skippedKeys[#skippedKeys + 1] = keyString
            end
        else
            copied[k] = v
        end
    end

    if #skippedKeys > 1 then
        table.sort(skippedKeys)
    end

    return copied, skippedKeys
end

function Object:LogBlockedAddon(event, blockedAddon, blockedFunction)
    -- Taint attribution can point at whichever embedded Ace3/CallbackHandler copy is active.
    -- Filter by addon name *or* by stack containing FoxFrames, to avoid missing the signal.
    local stack
    if debugstack then
        stack = debugstack(2, 20, 20)
    end

    local isRelevant = (blockedAddon == addonName)
        or (blockedAddon == "DevTool")
        or (stack and stack:find("Interface/AddOns/FoxFrames", 1, true) ~= nil)

    if not isRelevant then return end

    self._ffBlockedActionsSeen = self._ffBlockedActionsSeen or {}
    local key = tostring(event) .. ":" .. tostring(blockedAddon) .. ":" .. tostring(blockedFunction)
    if self._ffBlockedActionsSeen[key] then return end
    self._ffBlockedActionsSeen[key] = true

    local payload = {
        event = event,
        blockedAddon = blockedAddon,
        blockedFunction = blockedFunction,
        inCombat = InCombatLockdown and InCombatLockdown() or nil,
    }

    if stack then
        payload.stack = stack
    end

    -- Prevent recursive loops if logging itself triggers another blocked action.
    if self._ffBlockedActionsLogging then return end
    self._ffBlockedActionsLogging = true
    local title = "ADDON_ACTION_BLOCKED: " .. tostring(blockedAddon) .. " -> " .. tostring(blockedFunction)
    if payload.inCombat ~= nil then
        title = title .. " (combat=" .. tostring(payload.inCombat) .. ")"
    end

    local hasDevTool = rawget(_G, "DevTool") ~= nil
    self:Log(title, payload)
    if not hasDevTool then
        local msg = self:C("ff6b6b", "FoxFrames") .. " " .. title
        if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
            DEFAULT_CHAT_FRAME:AddMessage(msg)
        else
            print(msg)
        end
    end
    self._ffBlockedActionsLogging = false
end

function Object:GetRect(frame)
    local point, relativeTo, relativePoint, xOfs, yOfs = frame:GetPoint()
    return {
        point = point,
        relativeTo = relativeTo,
        relativePoint = relativePoint,
        xOfs = xOfs,
        yOfs = yOfs,
    }
end

local function CapturePointDefaults(frame)
    if not (frame and frame.GetPoint) then
        return nil
    end

    local defaults = {}

    if frame.GetNumPoints then
        local okNum, numPoints = pcall(frame.GetNumPoints, frame)
        if okNum and type(numPoints) == "number" and numPoints > 0 then
            local points = {}
            for i = 1, numPoints do
                local okPoint, point, relativeTo, relativePoint, xOfs, yOfs = pcall(frame.GetPoint, frame, i)
                if okPoint and point then
                    local args = { n = 5, point, relativeTo, relativePoint, xOfs, yOfs }
                    points[#points + 1] = args
                end
            end

            if #points > 0 then
                defaults.points = points
                return defaults
            end
        end
    end

    local okPoint, point, relativeTo, relativePoint, xOfs, yOfs = pcall(frame.GetPoint, frame, 1)
    if okPoint and point then
        local args = { n = 5, point, relativeTo, relativePoint, xOfs, yOfs }
        defaults.points = {
            args,
        }
        return defaults
    end
    return nil
end

local function InstallSafeFrameAnchoringHooks(frame)
    if not (frame and frame.SetPoint and frame.ClearAllPoints) then
        return
    end

    if frame._ffSafeAnchoringHooksInstalled == true then
        return
    end
    frame._ffSafeAnchoringHooksInstalled = true
end

local function EnsureRevertingPointState(frame)
    if not frame then
        return
    end

    if frame._ffSafeAnchoringHooksInstalled ~= true then
        local defaults = CapturePointDefaults(frame)
        if type(defaults) ~= "table" then
            defaults = {}
        end
        if type(defaults.points) ~= "table" then
            defaults.points = {}
        end
        frame._ffPointDefaults = defaults
        InstallSafeFrameAnchoringHooks(frame)
    elseif type(frame._ffPointDefaults) ~= "table" then
        frame._ffPointDefaults = { points = {} }
    elseif type(frame._ffPointDefaults.points) ~= "table" then
        frame._ffPointDefaults.points = {}
    end
end

function Object:RevertingClearAllPoints(frame)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    EnsureRevertingPointState(frame)

    frame._ffSafeAnchoringInternal = true
    local ok = pcall(frame.ClearAllPoints, frame)
    frame._ffSafeAnchoringInternal = false

    if ok then
        frame._ffPointCustomized = true
    end

    return ok == true
end

function Object:SetRevertingPoint(frame, ...)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    EnsureRevertingPointState(frame)

    frame._ffSafeAnchoringInternal = true
    local ok = pcall(frame.SetPoint, frame, ...)
    frame._ffSafeAnchoringInternal = false

    if ok then
        frame._ffPointCustomized = true
    end

    return ok == true
end

local function CaptureFontDefaults(fontString)
    if not (fontString and fontString.GetFont) then
        return nil
    end

    local okFont, fontFile, size, flags = pcall(fontString.GetFont, fontString)
    if not okFont then
        return nil
    end

    local n = flags ~= nil and 3 or 2
    return { n = n, fontFile, size, flags }
end

local function CaptureFontColorDefaults(fontString)
    if not (fontString and fontString.GetTextColor) then
        return nil
    end

    local okColor, r, g, b, a = pcall(fontString.GetTextColor, fontString)
    if not okColor then
        return nil
    end

    local n = a ~= nil and 4 or 3
    return { n = n, r, g, b, a }
end

local function InstallRevertingFontHooks(fontString)
    if not fontString then
        return
    end

    if fontString._ffSafeFontHooksInstalled == true then
        return
    end
    fontString._ffSafeFontHooksInstalled = true
end

local function InstallRevertingFontColorHooks(fontString)
    if not fontString then
        return
    end

    if fontString._ffSafeFontColorHooksInstalled == true then
        return
    end
    fontString._ffSafeFontColorHooksInstalled = true
end

function Object:SetRevertingFont(fontString, ...)
    if not (fontString and fontString.SetFont) then
        return false
    end

    if fontString._ffSafeFontHooksInstalled ~= true then
        if fontString.GetFont then
            local defaults = CaptureFontDefaults(fontString)
            if type(defaults) == "table" then
                fontString._ffFontDefaults = defaults
            end
        end
        InstallRevertingFontHooks(fontString)
    end

    fontString._ffSafeFontInternal = true
    local ok = pcall(fontString.SetFont, fontString, ...)
    fontString._ffSafeFontInternal = false

    if ok then
        fontString._ffFontCustomized = true
    end

    return ok == true
end

function Object:RevertCustomFont(fontString)
    if not (fontString and fontString.SetFont) then
        return false
    end

    local args = fontString._ffFontDefaults
    if type(args) ~= "table" then
        return false
    end

    local n = args.n
    if type(n) ~= "number" or n <= 0 then
        return false
    end

    fontString._ffSafeFontInternal = true
    pcall(fontString.SetFont, fontString, unpack(args, 1, n))
    fontString._ffSafeFontInternal = false

    fontString._ffFontCustomized = false
    return true
end

function Object:SetRevertingTextColor(fontString, ...)
    if not (fontString and fontString.SetTextColor) then
        return false
    end

    if fontString._ffSafeFontColorHooksInstalled ~= true then
        if fontString.GetTextColor then
            local defaults = CaptureFontColorDefaults(fontString)
            if type(defaults) == "table" then
                fontString._ffFontColorDefaults = defaults
            end
        end
        InstallRevertingFontColorHooks(fontString)
    end

    fontString._ffSafeFontInternal = true
    local ok = pcall(fontString.SetTextColor, fontString, ...)
    fontString._ffSafeFontInternal = false

    if ok then
        fontString._ffFontColorCustomized = true
    end

    return ok == true
end

function Object:RevertCustomFontColor(fontString)
    if not (fontString and fontString.SetTextColor) then
        return false
    end

    local args = fontString._ffFontColorDefaults
    if type(args) ~= "table" then
        return false
    end

    local n = args.n
    if type(n) ~= "number" or n <= 0 then
        return false
    end

    fontString._ffSafeFontInternal = true
    pcall(fontString.SetTextColor, fontString, unpack(args, 1, n))
    fontString._ffSafeFontInternal = false

    fontString._ffFontColorCustomized = false
    return true
end

function Object:RevertCustomPoint(frame)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    local defaults = frame._ffPointDefaults
    if defaults == nil then
        return false
    end

    local points = type(defaults.points) == "table" and defaults.points or {}

    frame._ffSafeAnchoringInternal = true

    local allOk = true
    local okClear = pcall(frame.ClearAllPoints, frame)
    if not okClear then
        frame._ffSafeAnchoringInternal = false
        return false
    end

    Object:Log("Reverting to default point for frame", {
        frame = frame,
        points = points
    })

    for i, args in ipairs(points) do
        local n = type(args) == "table" and args.n
        if type(n) == "number" and n > 0 then
            local okPoint, err = pcall(frame.SetPoint, frame, unpack(args, 1, n))
            if not okPoint then
                allOk = false
                Object:Log("ERROR: SetPoint", {
                    frame = frame,
                    index = i,
                    args = args,
                    error = err,
                })
            end
        end
    end

    frame._ffSafeAnchoringInternal = false

    if allOk then
        frame._ffPointCustomized = false
    end

    return allOk
end

function Object:ClampNumber(value, minValue, maxValue, fallback)
    local num = value
    if type(num) ~= "number" then
        num = tonumber(num)
    end
    if type(num) ~= "number" then
        num = fallback
    end
    if type(num) ~= "number" then
        num = minValue
    end
    if num < minValue then
        num = minValue
    elseif num > maxValue then
        num = maxValue
    end
    return num
end

function Object:ClampInteger(value, minValue, maxValue, fallback)
    local num = self:ClampNumber(value, minValue, maxValue, fallback)
    return math.floor(num + 0.5)
end

function Object:RoundToDecimals(value, decimals, fallback)
    local num = value
    if type(num) ~= "number" then
        num = tonumber(num)
    end
    if type(num) ~= "number" then
        num = fallback
    end
    if type(num) ~= "number" then
        return nil
    end

    local places = decimals
    if type(places) ~= "number" then
        places = tonumber(places)
    end
    if type(places) ~= "number" then
        places = 0
    end
    places = math.floor(places + 0.5)
    if places < 0 then
        places = 0
    end

    local multiplier = 10 ^ places
    return math.floor((num * multiplier) + 0.5) / multiplier
end

function Object:SanitizeOption(value, options)
    if value == nil then
        return nil
    end
    if type(options) ~= "table" then
        return nil
    end

    if options[value] ~= nil then
        return value
    end

    return nil
end

function Object:SanitizeAxis(value, fallback)
    return self:SanitizeLayoutAxis(value, fallback)
end

function Object:SanitizeLayoutAxis(value, fallback)
    return self:SanitizeOption(value, Constants.LAYOUT_AXIS) or fallback
end

function Object:SanitizeGrowthDirection(value, fallback)
    return self:SanitizeOption(value, Constants.GROWTH_DIRECTIONS) or fallback
end

function Object:SanitizeAnchorPoint(value, fallback)
    return self:SanitizeOption(value, Constants.ANCHOR_POINTS) or fallback
end

function Object:SanitizeAnchorMode(value, fallback)
    local mode = value

    -- Compatibility: old "OUTSIDE" mode was renamed to AUTO.
    if mode == "OUTSIDE" then
        mode = Constants.ANCHOR_MODES.AUTO
    end

    return self:SanitizeOption(mode, Constants.ANCHOR_MODES) or fallback
end

function Object:SanitizeColor(value, fallback)
    local fallbackColor = fallback
    if type(fallbackColor) ~= "table" then
        fallbackColor = { r = 1, g = 1, b = 1 }
    end

    local color = value
    if type(color) ~= "table" then
        color = fallbackColor
    end

    return {
        r = self:ClampNumber(color.r, 0, 1, fallbackColor.r or 1),
        g = self:ClampNumber(color.g, 0, 1, fallbackColor.g or 1),
        b = self:ClampNumber(color.b, 0, 1, fallbackColor.b or 1),
    }
end

function Object:SanitizeBoolean(value, fallback)
    if value == nil then
        return fallback
    end
    return value == true
end

function Object:SanitizeString(value, fallback, allowEmpty)
    if value == nil then
        return fallback
    end

    if type(value) ~= "string" then
        return fallback
    end

    if allowEmpty ~= true and value == "" then
        return fallback
    end

    return value
end

function Object:SanitizeOpacity(value, fallback)
    local sanitizedFallback = self:ClampNumber(fallback, 0, 1, 1)
    local opacity = self:ClampNumber(value, 0, 1, sanitizedFallback)
    return self:RoundToDecimals(opacity, 2, sanitizedFallback)
end

function Object:IsAnchorRightAligned(point)
    return point == anchorPoints.TOPRIGHT or point == anchorPoints.RIGHT or point == anchorPoints.BOTTOMRIGHT
end

function Object:IsAnchorLeftAligned(point)
    return point == anchorPoints.TOPLEFT or point == anchorPoints.LEFT or point == anchorPoints.BOTTOMLEFT
end

function Object:IsAnchorTopAligned(point)
    return point == anchorPoints.TOPLEFT or point == anchorPoints.TOP or point == anchorPoints.TOPRIGHT
end

function Object:IsAnchorBottomAligned(point)
    return point == anchorPoints.BOTTOMLEFT or point == anchorPoints.BOTTOM or point == anchorPoints.BOTTOMRIGHT
end

function Object:IsAnchorVerticalAligned(point)
    return point == anchorPoints.LEFT or point == anchorPoints.CENTER or point == anchorPoints.RIGHT
end

function Object:IsAnchorHorizontalAligned(point)
    return point == anchorPoints.TOP or point == anchorPoints.CENTER or point == anchorPoints.BOTTOM
end

local function FlipVerticalAnchorPoint(point)
    return flipVerticalAnchorPoints[point] or point
end

local function FlipHorizontalAnchorPoint(point)
    return flipHorizontalAnchorPoints[point] or point
end

function Object:FlipVerticalAnchorPoint(point)
    return FlipVerticalAnchorPoint(point)
end

function Object:FlipHorizontalAnchorPoint(point)
    return FlipHorizontalAnchorPoint(point)
end

function Object:FlipToRelativeOffsets(offsetX, offsetY, point)
    local x = offsetX
    local y = offsetY

    if self:IsAnchorRightAligned(point) and type(x) == "number" then
        x = -x
    end

    if (self:IsAnchorTopAligned(point) or self:IsAnchorVerticalAligned(point)) and type(y) == "number" then
        y = -y
    end

    return x, y
end

function Object:EnsureFontString(region)
    if not region then
        return nil
    end

    local isObjectType = region.IsObjectType
    if type(isObjectType) == "function" then
        local ok, isFontString = pcall(isObjectType, region, "FontString")
        if ok and isFontString then
            return region
        end
        return nil
    end

    local getObjectType = region.GetObjectType
    if type(getObjectType) == "function" then
        local ok, objectType = pcall(getObjectType, region)
        if ok and objectType == "FontString" then
            return region
        end
    end

    return nil
end

function Object:EnsureTexturePath(statusBar)
    if not (statusBar and statusBar.GetStatusBarTexture) then
        return nil
    end

    local textureObject = statusBar:GetStatusBarTexture()
    if not (textureObject and textureObject.GetTexture) then
        return nil
    end

    local ok, textureRef = pcall(textureObject.GetTexture, textureObject)
    if not ok then
        return nil
    end

    if type(textureRef) == "number" then
        return textureRef
    end

    if type(textureRef) == "string" and textureRef ~= "" then
        return textureRef
    end

    return nil
end

function Object:GetCooldownCountdownFontString(cooldown)
    if not (cooldown and cooldown.GetCountdownFontString) then
        return nil
    end

    local ok, fontString = pcall(cooldown.GetCountdownFontString, cooldown)
    if not ok then
        return nil
    end

    if not (fontString and fontString.GetFont and fontString.SetFont) then
        return nil
    end

    return fontString
end

function Object:SetHideCountdownNumbersSafe(cooldown, hideCountdownNumbers)
    if not (cooldown and cooldown.SetHideCountdownNumbers) then
        return false
    end

    return pcall(cooldown.SetHideCountdownNumbers, cooldown, hideCountdownNumbers)
end

function Object:C(hex, text)
    local value = tostring(text or "")
    local color = type(hex) == "string" and hex or "ffffff"

    color = color:gsub("^#", "")

    if #color == 8 then
        return ("|c%s%s|r"):format(color, value)
    end

    if #color == 6 then
        return ("|cff%s%s|r"):format(color, value)
    end

    return value
end

local utils = Object:New()

if addon then
    addon.Utils = utils
end
