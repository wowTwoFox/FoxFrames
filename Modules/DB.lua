
local addonName, addon = ...

assert(addon and addon.Utils and addon.Constants, "FoxFrames: addon table, Constants, or Utils missing (load order issue)")

local Utils = addon.Utils

local Object = {}
Object.__index = Object

local frameAnchorTargets = {
    FRAME = "FRAME",
    HEALTHBAR = "HEALTHBAR",
}

local playerFrameShowTypes = {
    ALWAYS = "ALWAYS",
    SOLO = "SOLO",
    NEVER = "NEVER",
}

-- Position picks where the element goes. Align picks which edge it lines up with along that side.
local positions = {
    INSIDE_TOP = "INSIDE_TOP",
    INSIDE_CENTER = "INSIDE_CENTER",
    INSIDE_BOTTOM = "INSIDE_BOTTOM",
    OUTSIDE_START = "OUTSIDE_START",
    OUTSIDE_END = "OUTSIDE_END",
}

-- START is left (or top for left/right sides), END is right (or bottom).
local alignments = {
    START = "START",
    CENTER = "CENTER",
    END = "END",
}

local defaultSettings = {
    playerFrame = {
        showType = playerFrameShowTypes.NEVER,
    },
    partyFrame = {
        healthBar = {
            useCustomTexture = false,
            texture = "",
        },
        showTitle = false,
        roleIcons = {
            showTankRoleIcon = true,
            showHealerRoleIcon = true,
            showDPSRoleIcon = false,
        },
        showInSolo = true,
        allowAnyAnchoring = true,
    },
}

local function NewDBInstance()
    local instance = setmetatable({}, Object)
    return instance
end

function Object:GetAllowAnyAnchoring()
    local value = self.storage:GetBooleanAtPath("profile.partyFrame.allowAnyAnchoring")
    return value == true
end

function Object:GetShowInSolo()
    local value = self.storage:GetBooleanAtPath("profile.partyFrame.showInSolo")
    return value == true
end

function Object:GetPlayerFrameShowType()
    local configuredTypes = self.PLAYER_FRAME_SHOW_TYPES or playerFrameShowTypes
    local profile = self.storage:GetValuesTableAtPath("profile.playerFrame")
    local defaultValue = configuredTypes.ALWAYS
    local value = profile and profile.showType

    return Utils:SanitizeOption(value, configuredTypes) or defaultValue
end

function Object:GetShowPartyFrameTitle()
    local value = self.storage:GetBooleanAtPath("profile.partyFrame.showTitle")
    return value == true
end

function Object:GetShowRoleIcon(role)
    local keyMap = {
        TANK = "showTankRoleIcon",
        HEALER = "showHealerRoleIcon",
        DAMAGER = "showDPSRoleIcon",
    }

    local key = keyMap[role]
    if not key then
        return false
    end

    local value = self.storage:GetBooleanAtPath("profile.partyFrame.roleIcons." .. key)
    return value == true
end

function Object:GetHealthBarTexture()
    local useCustom = self.storage:GetBooleanAtPath("profile.partyFrame.healthBar.useCustomTexture")
    if useCustom ~= true then
        return nil
    end

    local texture = self.storage:GetStringAtPath("profile.partyFrame.healthBar.texture")
    if type(texture) ~= "string" or texture == "" then
        return nil
    end
    return texture
end

function Object:SetProfile(profileName)
    local storage = self.storage
    local previousProfileName = storage:GetCurrentProfile()
    local profileAlreadyExists = storage:HasProfile(profileName)

    storage:SetProfile(profileName)

    if not profileAlreadyExists and previousProfileName and previousProfileName ~= profileName then
        -- Copy from previous profile if new and not the same name
        storage:CopyProfile(previousProfileName, profileName)
    end

    Utils:Log("Switched profile", storage:GetCurrentProfile())
    self:MigrateAndSanitizeDB()

    -- Remove AceDB's "Default" profile if it exists and is not the current profile.
    local currentProfile = storage:GetCurrentProfile()
    if currentProfile ~= "Default" and storage:HasProfile("Default") then
        storage:DeleteProfile("Default")
    end
    return true
end

function Object:ResetProfile()
    -- Ensure the active profile table exists before AceDB mutates it.
    local _ = self.storage and self.storage.db and self.storage.db.profile

    self.storage:ResetProfile()
    Utils:Log("Reset profile", self.storage:GetCurrentProfile())
    self:MigrateAndSanitizeDB()
    return true
end

function Object:CopyProfile(sourceProfileName, isSilent)
    self.storage:CopyProfile(sourceProfileName, isSilent)
    self:MigrateAndSanitizeDB()

    Utils:Log("Copied profile", {
        from = sourceProfileName,
        to = self.storage:GetCurrentProfile(),
    })
end

function Object:InitializeDB()
    local defaults = {
        profile = self.DEFAULT_SETTINGS or {},
    }

    local Storage = addon and addon.Storage
    assert(Storage, "FoxFrames: Storage object missing (load order issue)")

    self.storage = Storage:New("FoxFramesDB", defaults)
    self.db = self.storage.db
    Utils:Log("Loaded profile", self.storage:GetCurrentProfile())
    self:MigrateAndSanitizeDB()
end

local db = NewDBInstance()
db.DEFAULT_SETTINGS = defaultSettings
db.FRAME_ANCHOR_TARGETS = frameAnchorTargets
db.PLAYER_FRAME_SHOW_TYPES = playerFrameShowTypes
db.POSITIONS = positions
db.ALIGNMENTS = alignments

if addon then
    addon.DB = db
end
