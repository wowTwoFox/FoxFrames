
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

local textPlacementModes = {
    CUSTOM = "CUSTOM",
    BLIZZARD = "BLIZZARD",
}

local textColorModes = {
    DEFAULT = "DEFAULT",
    CLASS = "CLASS",
    CUSTOM = "CUSTOM",
}

local healthBarTextureModes = {
    BLIZZARD = "BLIZZARD",
    CLASS = "CLASS",
    CUSTOM = "CUSTOM",
}

local classTextureOptions = {
    { token = "DEATHKNIGHT", suffix = "death-knight", name = "Death Knight", availableOnForever = false },
    { token = "DEMONHUNTER", suffix = "demon-hunter", name = "Demon Hunter", availableOnForever = false },
    { token = "DRUID", suffix = "druid", name = "Druid", availableOnForever = true },
    { token = "EVOKER", suffix = "evoker", name = "Evoker", availableOnForever = false },
    { token = "HUNTER", suffix = "hunter", name = "Hunter", availableOnForever = true },
    { token = "MAGE", suffix = "mage", name = "Mage", availableOnForever = true },
    { token = "MONK", suffix = "monk", name = "Monk", availableOnForever = false },
    { token = "PALADIN", suffix = "paladin", name = "Paladin", availableOnForever = true },
    { token = "PRIEST", suffix = "priest", name = "Priest", availableOnForever = true },
    { token = "ROGUE", suffix = "rogue", name = "Rogue", availableOnForever = true },
    { token = "SHAMAN", suffix = "shaman", name = "Shaman", availableOnForever = true },
    { token = "WARLOCK", suffix = "warlock", name = "Warlock", availableOnForever = true },
    { token = "WARRIOR", suffix = "warrior", name = "Warrior", availableOnForever = true },
}

local classTextureSuffixes, defaultClassTexturePaths = {}, {}
for _, class in ipairs(classTextureOptions) do
    classTextureSuffixes[class.token] = class.suffix
    local filename = "class-" .. class.suffix .. ".tga"
    defaultClassTexturePaths[class.token] = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\" .. filename
end

local defaultSettings = {
    playerFrame = {
        showType = playerFrameShowTypes.NEVER,
    },
    partyFrame = {
        name = {
            placementMode = textPlacementModes.BLIZZARD,
            anchorTarget = frameAnchorTargets.HEALTHBAR,
            inside = {
                position = "TOP",
                align = "MIDDLE",
                verticalPadding = 2,
                horizontalPadding = 2,
            },
            fontScale = 1,
            opacity = 1,
            colorMode = textColorModes.DEFAULT,
            color = { r = 1, g = 1, b = 1 },
        },
        statusText = {
            placementMode = textPlacementModes.BLIZZARD,
            anchorTarget = frameAnchorTargets.HEALTHBAR,
            inside = {
                position = "BOTTOM",
                verticalPadding = 2,
                horizontalPadding = 2,
            },
            fontScale = 1,
            previewBaseFontSize = 0,
            opacity = 1,
            colorMode = textColorModes.DEFAULT,
            color = { r = 1, g = 1, b = 1 },
        },
        healthBar = {
            textureMode = "",
            useCustomTexture = false,
            texture = "",
            classTextures = defaultClassTexturePaths,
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

function Object:GetHealthBarTextureMode()
    local mode = self.storage:GetStringAtPath("profile.partyFrame.healthBar.textureMode")
    if mode == healthBarTextureModes.BLIZZARD or mode == healthBarTextureModes.CLASS
        or mode == healthBarTextureModes.CUSTOM then
        return mode
    end

    if self.storage:GetBooleanAtPath("profile.partyFrame.healthBar.useCustomTexture") == true then
        return healthBarTextureModes.CUSTOM
    end
    return healthBarTextureModes.BLIZZARD
end

function Object:GetHealthBarTexture(classToken)
    local mode = self:GetHealthBarTextureMode()
    if mode == healthBarTextureModes.BLIZZARD then
        return nil
    end

    local texture
    if mode == healthBarTextureModes.CLASS then
        if (issecretvalue and issecretvalue(classToken)) or type(classToken) ~= "string" then
            classToken = nil
        end
        local suffix = classTextureSuffixes[classToken]
        if suffix then
            texture = self.storage:GetStringAtPath(
                "profile.partyFrame.healthBar.classTextures." .. classToken)
            if type(texture) ~= "string" or texture == "" then
                texture = defaultClassTexturePaths[classToken]
            end
        else
            texture = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\grain.tga"
        end
    elseif mode == healthBarTextureModes.CUSTOM then
        texture = self.storage:GetStringAtPath("profile.partyFrame.healthBar.texture")
    end

    if type(texture) ~= "string" or texture == "" then return nil end

    local bundledPrefix = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\"
    if texture:sub(1, #bundledPrefix) == bundledPrefix then
        return "Interface\\AddOns\\" .. addonName .. "\\Assets\\HealthBars\\"
            .. texture:sub(#bundledPrefix + 1)
    end
    return texture
end

function Object:GetNameTextSettings()
    local values = self.storage:GetValuesTableAtPath("profile.partyFrame.name")
    return type(values) == "table" and values or self.DEFAULT_SETTINGS.partyFrame.name
end

function Object:GetStatusTextSettings()
    local values = self.storage:GetValuesTableAtPath("profile.partyFrame.statusText")
    return type(values) == "table" and values or self.DEFAULT_SETTINGS.partyFrame.statusText
end

function Object:RememberStatusTextFontSize(size)
    if (issecretvalue and issecretvalue(size)) or type(size) ~= "number" or size <= 0 then return end
    local settings = self:GetStatusTextSettings()
    if settings.previewBaseFontSize == size then return end
    if not self.storage:SetValue("profile.partyFrame.statusText.previewBaseFontSize", size) then
        Utils:Log("ERROR: could not save status text preview font size", size)
    end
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
    return true
end

function Object:CopyProfile(sourceProfileName, isSilent)
    self.storage:CopyProfile(sourceProfileName, isSilent)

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
end

local db = NewDBInstance()
db.DEFAULT_SETTINGS = defaultSettings
db.FRAME_ANCHOR_TARGETS = frameAnchorTargets
db.PLAYER_FRAME_SHOW_TYPES = playerFrameShowTypes
db.POSITIONS = positions
db.ALIGNMENTS = alignments
db.TEXT_PLACEMENT_MODES = textPlacementModes
db.TEXT_COLOR_MODES = textColorModes
db.HEALTH_BAR_TEXTURE_MODES = healthBarTextureModes
db.CLASS_TEXTURES = classTextureOptions

if addon then
    addon.DB = db
end
