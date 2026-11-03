local addonName, addon = ...

assert(addon and addon.Constants, "FoxFrames: addon table or Constants missing (load order issue)")

local Object = {}
Object.__index = Object -- When a key is missing, look in BlizzardSettings

function Object:New()
    local instance = setmetatable({}, Object)
    return instance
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
