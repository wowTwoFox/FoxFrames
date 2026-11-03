
local addonName, addon = ...

assert(addon and addon.Utils and addon.Constants, "FoxFrames: addon table, Constants, or Utils missing (load order issue)")

local Constants = addon.Constants
local Utils = addon.Utils

local Object = {}
Object.__index = Object

local anchorPoints = Constants.ANCHOR_POINTS
local growthDirections = Constants.GROWTH_DIRECTIONS
local layoutAxisValues = Constants.LAYOUT_AXIS

local anchorModes = Constants.ANCHOR_MODES

local frameAnchorTargets = {
    FRAME = "FRAME",
    HEALTHBAR = "HEALTHBAR",
}

local playerFrameShowTypes = {
    ALWAYS = "ALWAYS",
    SOLO = "SOLO",
    NEVER = "NEVER",
}

local raidFrameOverrideTypes = {
    ENABLED = "ENABLED",
    DISABLED = "DISABLED",
    PARTY = "PARTY",
}

local colorModes = {
    CLASS = "CLASS",
    CUSTOM = "CUSTOM",
    DEFAULT = "DEFAULT",
}

local raidColorModes = {
    PARTY = "PARTY",
    CLASS = "CLASS",
    CUSTOM = "CUSTOM",
    DEFAULT = "DEFAULT",
}

local defaultColorSettings = { r = 1, g = 1, b = 1 }

-- Position picks where the element goes. Align picks which edge it lines up with along that side.
local positions = {
    INSIDE_TOP = "INSIDE_TOP",
    INSIDE_CENTER = "INSIDE_CENTER",
    INSIDE_BOTTOM = "INSIDE_BOTTOM",
    OUTSIDE_LEFT = "OUTSIDE_LEFT",
    OUTSIDE_RIGHT = "OUTSIDE_RIGHT",
    OUTSIDE_ABOVE = "OUTSIDE_ABOVE",
    OUTSIDE_BELOW = "OUTSIDE_BELOW",
}

-- START is left (or top for left/right sides), END is right (or bottom).
local alignments = {
    START = "START",
    CENTER = "CENTER",
    END = "END",
}

-- Anchor points by alignment: { element point, frame point }
local positionAnchors = {
    INSIDE_TOP = { START = { "TOPLEFT", "TOPLEFT" }, CENTER = { "TOP", "TOP" }, END = { "TOPRIGHT", "TOPRIGHT" } },
    INSIDE_CENTER = { START = { "LEFT", "LEFT" }, CENTER = { "CENTER", "CENTER" }, END = { "RIGHT", "RIGHT" } },
    INSIDE_BOTTOM = { START = { "BOTTOMLEFT", "BOTTOMLEFT" }, CENTER = { "BOTTOM", "BOTTOM" }, END = { "BOTTOMRIGHT", "BOTTOMRIGHT" } },
    OUTSIDE_ABOVE = { START = { "BOTTOMLEFT", "TOPLEFT" }, CENTER = { "BOTTOM", "TOP" }, END = { "BOTTOMRIGHT", "TOPRIGHT" } },
    OUTSIDE_BELOW = { START = { "TOPLEFT", "BOTTOMLEFT" }, CENTER = { "TOP", "BOTTOM" }, END = { "TOPRIGHT", "BOTTOMRIGHT" } },
    OUTSIDE_LEFT = { START = { "TOPRIGHT", "TOPLEFT" }, CENTER = { "RIGHT", "LEFT" }, END = { "BOTTOMRIGHT", "BOTTOMLEFT" } },
    OUTSIDE_RIGHT = { START = { "TOPLEFT", "TOPRIGHT" }, CENTER = { "LEFT", "RIGHT" }, END = { "BOTTOMLEFT", "BOTTOMRIGHT" } },
}

local defaultFrameSettings = {
    anchorTarget = frameAnchorTargets.FRAME,
    position = positions.INSIDE_CENTER,
    align = alignments.CENTER,
    positionOffset = 0,
    alignOffset = 0,
}

local defaultNameFrameSettings = {
    anchorTarget = frameAnchorTargets.FRAME,
    position = positions.INSIDE_TOP,
    align = alignments.CENTER,
    positionOffset = 3,
    alignOffset = 0,
}

local defaultPlayerNameTextSettings = {
    fontSize = 8,
    opacity = 1,
    color = defaultColorSettings,
}

local defaultPlayerStatusTextSettings = {
    fontSize = 17,
    opacity = 1,
    color = defaultColorSettings,
}

local defaultPartyPlayerStatusSettings = {
    customizeText = true,
    customizeFrame = true,
    colorMode = colorModes.DEFAULT,
    text = defaultPlayerStatusTextSettings,
    frame = defaultFrameSettings,
}

local defaultPartyPlayerNameSettings = {
    customizeText = true,
    customizeFrame = true,
    colorMode = colorModes.DEFAULT,
    text = defaultPlayerNameTextSettings,
    frame = defaultNameFrameSettings,
}

local defaultRaidPlayerStatusSettings = {
    customizeTextType = raidFrameOverrideTypes.PARTY,
    customizeFrameType = raidFrameOverrideTypes.PARTY,
    colorMode = raidColorModes.PARTY,
    text = defaultPlayerStatusTextSettings,
    frame = defaultFrameSettings,
}

local defaultRaidPlayerNameSettings = {
    customizeTextType = raidFrameOverrideTypes.PARTY,
    customizeFrameType = raidFrameOverrideTypes.PARTY,
    colorMode = raidColorModes.PARTY,
    text = defaultPlayerNameTextSettings,
    frame = defaultNameFrameSettings,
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
        playerStatus = defaultPartyPlayerStatusSettings,
        playerName = defaultPartyPlayerNameSettings,
        allowAnyAnchoring = true,
    },
    raidFrame = {
        playerStatus = defaultRaidPlayerStatusSettings,
        playerName = defaultRaidPlayerNameSettings,
    },
}

local function GetTextColorAndOpacity(profile)
    local color = profile.color
    local r = Utils:ClampNumber(color and color.r, 0, 1, 1)
    local g = Utils:ClampNumber(color and color.g, 0, 1, 1)
    local b = Utils:ClampNumber(color and color.b, 0, 1, 1)
    local a = Utils:ClampNumber(profile.opacity, 0, 1, 1)
    return r, g, b, a
end

local function GetTextProfile(parentProfile)
    local profile = parentProfile
    if type(profile) ~= "table" then
        profile = {}
    end

    local textProfile = profile.text
    if type(textProfile) ~= "table" then
        textProfile = {}
    end

    return textProfile
end

local function NewDBInstance()
    local instance = setmetatable({}, Object)
    return instance
end

-- Returns the element anchor, the frame anchor, and the screen offsets.
-- Position Offset is the gap along the main axis: positive moves further inside for inside positions
-- (down for Inside Center) and further out for outside ones.
-- Alignment Offset slides along the aligned edge: positive moves away from the aligned edge
-- (right or up when centered).
local function GetPlacementAnchorsAndOffsets(frameProfile, defaults, offsetMin, offsetMax)
    local configured = type(frameProfile) == "table" and frameProfile or {}
    local fallbacks = type(defaults) == "table" and defaults or {}

    local position = Utils:SanitizeOption(configured.position, positions)
        or Utils:SanitizeOption(fallbacks.position, positions)
        or positions.INSIDE_CENTER
    local align = Utils:SanitizeOption(configured.align, alignments)
        or Utils:SanitizeOption(fallbacks.align, alignments)
        or alignments.CENTER

    local anchors = positionAnchors[position][align]
    local point, relativePoint = anchors[1], anchors[2]

    local positionOffset = Utils:ClampInteger(configured.positionOffset, offsetMin, offsetMax, fallbacks.positionOffset or 0)
    local alignOffset = Utils:ClampInteger(configured.alignOffset, offsetMin, offsetMax, fallbacks.alignOffset or 0)

    local offsetX, offsetY
    if position == positions.OUTSIDE_LEFT or position == positions.OUTSIDE_RIGHT then
        local shiftSign = align == alignments.START and -1 or 1
        offsetX = position == positions.OUTSIDE_LEFT and -positionOffset or positionOffset
        offsetY = alignOffset * shiftSign
    else
        local shiftSign = align == alignments.END and -1 or 1
        local distanceSign = 1
        if position == positions.INSIDE_TOP or position == positions.INSIDE_CENTER or position == positions.OUTSIDE_BELOW then
            distanceSign = -1
        end
        offsetX = alignOffset * shiftSign
        offsetY = positionOffset * distanceSign
    end

    return point, relativePoint, offsetX, offsetY
end

-- Resolves a section ("Text" or "Frame") of an element. Raid can reuse the party settings,
-- use its own, or be disabled. Returns whether it is customized and which base path to read.
local function ResolveSection(self, isRaid, element, section)
    local partyBase = "profile.partyFrame." .. element
    if isRaid == true then
        local raidBase = "profile.raidFrame." .. element
        local overrideType = self.storage:GetOptionAtPath(raidBase .. ".customize" .. section .. "Type", raidFrameOverrideTypes)
            or raidFrameOverrideTypes.PARTY
        if overrideType == raidFrameOverrideTypes.DISABLED then
            return false, partyBase
        end
        if overrideType == raidFrameOverrideTypes.ENABLED then
            return true, raidBase
        end
    end

    return self.storage:GetBooleanAtPath(partyBase .. ".customize" .. section) == true, partyBase
end

local function GetElementAnchorsAndOffsets(self, isRaid, element)
    local _, basePath = ResolveSection(self, isRaid, element, "Frame")
    local profile, defaults = self.storage:GetValueAndDefaultAtPath(basePath .. ".frame")
    defaults = type(defaults) == "table" and defaults or {}
    local target = Utils:SanitizeOption(profile and profile.anchorTarget, frameAnchorTargets)
        or defaults.anchorTarget
        or frameAnchorTargets.FRAME
    local point, relativePoint, offsetX, offsetY = GetPlacementAnchorsAndOffsets(profile, defaults, -40, 40)
    return point, relativePoint, target, offsetX, offsetY
end

-- Color has its own mode (class, custom or Blizzard default); raid can also reuse the party mode.
local function ResolveColorMode(self, isRaid, element)
    local partyBase = "profile.partyFrame." .. element
    if isRaid == true then
        local raidBase = "profile.raidFrame." .. element
        local raidMode = self.storage:GetOptionAtPath(raidBase .. ".colorMode", raidColorModes) or raidColorModes.PARTY
        if raidMode ~= raidColorModes.PARTY then
            return raidMode, raidBase
        end
    end

    return self.storage:GetOptionAtPath(partyBase .. ".colorMode", colorModes) or colorModes.DEFAULT, partyBase
end

local function GetElementColor(self, isRaid, element)
    local _, colorBase = ResolveColorMode(self, isRaid, element)
    local colorProfile = GetTextProfile(self.storage:GetValuesTableAtPath(colorBase))
    local textCustomized, textBase = ResolveSection(self, isRaid, element, "Text")
    local opacityProfile = textCustomized and GetTextProfile(self.storage:GetValuesTableAtPath(textBase)) or {}
    local r, g, b = GetTextColorAndOpacity(colorProfile)
    local _, _, _, a = GetTextColorAndOpacity({ opacity = opacityProfile.opacity })
    return r, g, b, a
end

local function GetElementColorMode(self, isRaid, element)
    return (ResolveColorMode(self, isRaid, element))
end

local function GetElementFontSize(self, isRaid, element)
    local _, basePath = ResolveSection(self, isRaid, element, "Text")
    return self.storage:GetIntegerAtPath(basePath .. ".text.fontSize", 8, 32) or 10
end

function Object:GetEffectivePlayerStatusFrameCustomize(isRaid)
    return (ResolveSection(self, isRaid, "playerStatus", "Frame"))
end

function Object:GetEffectivePlayerStatusTextCustomize(isRaid)
    return (ResolveSection(self, isRaid, "playerStatus", "Text"))
end

function Object:GetEffectivePlayerNameFrameCustomize(isRaid)
    return (ResolveSection(self, isRaid, "playerName", "Frame"))
end

function Object:GetEffectivePlayerNameTextCustomize(isRaid)
    return (ResolveSection(self, isRaid, "playerName", "Text"))
end

function Object:GetEffectivePlayerStatusAnchorsAndOffsets(_, isRaid)
    return GetElementAnchorsAndOffsets(self, isRaid, "playerStatus")
end

function Object:GetEffectivePlayerNameAnchorsAndOffsets(_, isRaid)
    return GetElementAnchorsAndOffsets(self, isRaid, "playerName")
end

function Object:GetEffectivePlayerStatusColor(isRaid)
    return GetElementColor(self, isRaid, "playerStatus")
end

function Object:GetEffectivePlayerStatusColorMode(isRaid)
    return GetElementColorMode(self, isRaid, "playerStatus")
end

function Object:GetEffectivePlayerStatusFontSize(isRaid)
    return GetElementFontSize(self, isRaid, "playerStatus")
end

function Object:GetEffectivePlayerNameColor(isRaid)
    return GetElementColor(self, isRaid, "playerName")
end

function Object:GetEffectivePlayerNameColorMode(isRaid)
    return GetElementColorMode(self, isRaid, "playerName")
end

function Object:GetEffectivePlayerNameFontSize(isRaid)
    return GetElementFontSize(self, isRaid, "playerName")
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
db.RAID_FRAME_OVERRIDE_TYPES = raidFrameOverrideTypes
db.COLOR_MODES = colorModes
db.RAID_COLOR_MODES = raidColorModes
db.POSITIONS = positions
db.ALIGNMENTS = alignments

if addon then
    addon.DB = db
end
