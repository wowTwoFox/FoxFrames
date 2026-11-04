local addonName, addon = ...

local Utils = assert(addon and addon.Utils, "FoxFrames: Utils missing (load order issue)")

function Utils:IsDebugEnabled()
    local globals = addon.GlobalsDB
    local profile = globals and globals.GetDBProfile and globals:GetDBProfile()
    return profile ~= nil and profile.debug == true
end

function Utils:SetDebugEnabled(enabled)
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

function Utils:FormatLogValue(value)
    local ok, text = pcall(FormatLogValue, value, 0)
    if not ok then
        return "<unprintable>"
    end

    if #text > LOG_MAX_LENGTH then
        text = text:sub(1, LOG_MAX_LENGTH) .. "..."
    end
    return text
end

-- Debug lines go to a chat tab named "FoxFrames" when one exists, so they stay out of the main chat.
function Utils:GetLogChatFrame()
    for index = 1, NUM_CHAT_WINDOWS or 0 do
        local name = GetChatWindowInfo and GetChatWindowInfo(index)
        if name == "FoxFrames" then
            return _G["ChatFrame" .. index]
        end
    end
    return nil
end

function Utils:Log(title, ...)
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
        local line = "|cffff9900[FF " .. date("%H:%M:%S") .. "]|r " .. titleText .. detail
        local chatFrame = self:GetLogChatFrame()
        if chatFrame then
            chatFrame:AddMessage(line)
        else
            print(line)
        end
    end

    if DevTool and DevTool.AddData then
        pcall(DevTool.AddData, DevTool, logObject, titleWithDate)
    end
end

function Utils:LogBlockedAddon(event, blockedAddon, blockedFunction)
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
