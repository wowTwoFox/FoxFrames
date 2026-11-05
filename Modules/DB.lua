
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
    OUTSIDE_START = "OUTSIDE_START",
    OUTSIDE_END = "OUTSIDE_END",
}

-- The Outside positions have no fixed side. They sit beside the frame when frames are stacked vertically
-- (anything above or below would land on a neighbouring frame) and above or below it when frames sit side
-- by side. Start is left or above, End is right or below.
local outsideSides = {
    OUTSIDE_START = { vertical = "OUTSIDE_LEFT", horizontal = "OUTSIDE_ABOVE" },
    OUTSIDE_END = { vertical = "OUTSIDE_RIGHT", horizontal = "OUTSIDE_BELOW" },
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

-- Experimental buffs start inside the bottom-left of the health bar, 2 px in from the left and bottom edges.
local defaultBuffFrameSettings = {
    anchorTarget = frameAnchorTargets.HEALTHBAR,
    position = positions.INSIDE_BOTTOM,
    align = alignments.START,
    positionOffset = 2,
    alignOffset = 2,
}

-- Dot groups: where the markers sit, which way they grow (AUTO grows away from the anchored edge) and the gap.
local dotDirections = {
    AUTO = "AUTO",
    RIGHT = "RIGHT",
    LEFT = "LEFT",
    DOWN = "DOWN",
    UP = "UP",
}

local dotStyles = {
    DOT = "DOT",
    ICON = "ICON",
}

local function DotGroupDefaults(position, align)
    return {
        frame = {
            anchorTarget = frameAnchorTargets.HEALTHBAR,
            position = position,
            align = align,
            positionOffset = 2,
            alignOffset = 2,
        },
        direction = dotDirections.AUTO,
        spacing = 1,
        style = dotStyles.DOT,
        size = 10,
    }
end

local defaultDotSettings = {
    primary = DotGroupDefaults(positions.INSIDE_TOP, alignments.START),
    secondary = DotGroupDefaults(positions.INSIDE_TOP, alignments.END),
    tertiary = DotGroupDefaults(positions.INSIDE_BOTTOM, alignments.START),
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
    textScale = 80,
    placementScale = 80,
    text = defaultPlayerStatusTextSettings,
    frame = defaultFrameSettings,
}

local defaultRaidPlayerNameSettings = {
    customizeTextType = raidFrameOverrideTypes.PARTY,
    customizeFrameType = raidFrameOverrideTypes.PARTY,
    colorMode = raidColorModes.PARTY,
    textScale = 80,
    placementScale = 80,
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
    buffs = {
        frame = defaultBuffFrameSettings,
    },
    dots = defaultDotSettings,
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

-- Whether Edit Mode lays the frames out side by side. Read-only; defaults to vertical when unknown.
local function UsesHorizontalLayout(isRaid)
    local indices = Enum and Enum.EditModeUnitFrameSystemIndices
    local settings = Enum and Enum.EditModeUnitFrameSetting
    if not (EditModeManagerFrame and indices and settings and Enum.RaidGroupDisplayType) then
        return false
    end
    local ok, value = pcall(function()
        local system = Enum.EditModeSystem.UnitFrame
        if isRaid then
            local display = EditModeManagerFrame:GetSettingValue(system, indices.Raid, settings.RaidGroupDisplayType)
            return display == Enum.RaidGroupDisplayType.SeparateGroupsHorizontal
                or display == Enum.RaidGroupDisplayType.CombineGroupsHorizontal
        end
        return EditModeManagerFrame:GetSettingValue(system, indices.Party, settings.UseHorizontalGroups) == 1
    end)
    return ok and value == true
end

-- Returns the element anchor, the frame anchor, and the screen offsets.
-- Position Offset is the gap along the main axis: positive moves further inside for inside positions
-- (down for Inside Center) and further out for outside ones.
-- Alignment Offset slides along the aligned edge: positive moves away from the aligned edge
-- (right or up when centered).
local function GetPlacementAnchorsAndOffsets(frameProfile, defaults, offsetMin, offsetMax, isRaid, insideOnly, offsetScale)
    local configured = type(frameProfile) == "table" and frameProfile or {}
    local fallbacks = type(defaults) == "table" and defaults or {}

    local position = Utils:SanitizeOption(configured.position, positions)
        or Utils:SanitizeOption(fallbacks.position, positions)
        or positions.INSIDE_CENTER
    local align = Utils:SanitizeOption(configured.align, alignments)
        or Utils:SanitizeOption(fallbacks.align, alignments)
        or alignments.CENTER

    local outside = outsideSides[position]
    if outside and insideOnly then
        -- Frames that touch their neighbours can't have anything outside, so use the nearest inside edge.
        position = position == positions.OUTSIDE_START and positions.INSIDE_TOP or positions.INSIDE_BOTTOM
    elseif outside then
        position = UsesHorizontalLayout(isRaid) and outside.horizontal or outside.vertical
    end

    local anchors = positionAnchors[position][align]
    local point, relativePoint = anchors[1], anchors[2]

    local positionOffset = Utils:ClampInteger(configured.positionOffset, offsetMin, offsetMax, fallbacks.positionOffset or 0)
    local alignOffset = Utils:ClampInteger(configured.alignOffset, offsetMin, offsetMax, fallbacks.alignOffset or 0)
    if offsetScale and offsetScale ~= 1 then
        positionOffset = math.floor(positionOffset * offsetScale + 0.5)
        alignOffset = math.floor(alignOffset * offsetScale + 0.5)
    end

    local offsetX, offsetY
    if position == "OUTSIDE_LEFT" or position == "OUTSIDE_RIGHT" then
        local shiftSign = align == alignments.START and -1 or 1
        offsetX = position == "OUTSIDE_LEFT" and -positionOffset or positionOffset
        offsetY = alignOffset * shiftSign
    else
        local shiftSign = align == alignments.END and -1 or 1
        local distanceSign = 1
        if position == positions.INSIDE_TOP or position == positions.INSIDE_CENTER or position == "OUTSIDE_BELOW" then
            distanceSign = -1
        end
        offsetX = alignOffset * shiftSign
        offsetY = positionOffset * distanceSign
    end

    return point, relativePoint, offsetX, offsetY
end

-- Picks the settings base for an element: raid uses its own unless `key` says "Same as Party".
-- Returns the base path, plus the raid-specific choice when the raid base was picked.
local function ResolveBase(self, isRaid, element, key, options, partyValue)
    if isRaid == true then
        local raidBase = "profile.raidFrame." .. element
        local choice = self.storage:GetOptionAtPath(raidBase .. "." .. key, options) or partyValue
        if choice ~= partyValue then
            return raidBase, choice
        end
    end

    return "profile.partyFrame." .. element, nil
end

-- Returns whether a section ("Text" or "Frame") of an element is customized and which base to read.
local function ResolveSection(self, isRaid, element, section)
    local base, raidChoice = ResolveBase(
        self, isRaid, element, "customize" .. section .. "Type", raidFrameOverrideTypes, raidFrameOverrideTypes.PARTY)
    if raidChoice then
        return raidChoice == raidFrameOverrideTypes.ENABLED, base
    end

    return self.storage:GetBooleanAtPath(base .. ".customize" .. section) == true, base
end

-- Raid elements that follow Party can be scaled down (50-100%) so they keep the Party look on smaller frames.
-- Returns 1 for anything that has its own settings.
local function GetInheritedScale(self, isRaid, element, section, key)
    if isRaid ~= true then
        return 1
    end
    local raidBase = "profile.raidFrame." .. element
    local choice = self.storage:GetOptionAtPath(raidBase .. ".customize" .. section .. "Type", raidFrameOverrideTypes)
        or raidFrameOverrideTypes.PARTY
    if choice ~= raidFrameOverrideTypes.PARTY then
        return 1
    end
    return (self.storage:GetIntegerAtPath(raidBase .. "." .. key, 50, 100) or 100) / 100
end

local function GetElementAnchorsAndOffsets(self, isRaid, element)
    local _, basePath = ResolveSection(self, isRaid, element, "Frame")
    local profile, defaults = self.storage:GetValueAndDefaultAtPath(basePath .. ".frame")
    defaults = type(defaults) == "table" and defaults or {}
    local target = Utils:SanitizeOption(profile and profile.anchorTarget, frameAnchorTargets)
        or defaults.anchorTarget
        or frameAnchorTargets.FRAME
    local point, relativePoint, offsetX, offsetY = GetPlacementAnchorsAndOffsets(profile, defaults, -40, 40, isRaid, isRaid == true,
        GetInheritedScale(self, isRaid, element, "Frame", "placementScale"))
    return point, relativePoint, target, offsetX, offsetY
end

-- Color has its own mode (class, custom or Blizzard default); raid can also reuse the party mode.
local function ResolveColorMode(self, isRaid, element)
    local base, raidMode = ResolveBase(self, isRaid, element, "colorMode", raidColorModes, raidColorModes.PARTY)
    if raidMode then
        return raidMode, base
    end

    return self.storage:GetOptionAtPath(base .. ".colorMode", colorModes) or colorModes.DEFAULT, base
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

local function GetElementFontSize(self, isRaid, element)
    local _, basePath = ResolveSection(self, isRaid, element, "Text")
    local size = self.storage:GetIntegerAtPath(basePath .. ".text.fontSize", 8, 32) or 10
    return math.max(6, math.floor(size * GetInheritedScale(self, isRaid, element, "Text", "textScale") + 0.5))
end

-- Per-element accessors; element is one of DB.ELEMENTS.
function Object:IsElementFrameCustomized(element, isRaid)
    return (ResolveSection(self, isRaid, element, "Frame"))
end

function Object:IsElementTextCustomized(element, isRaid)
    return (ResolveSection(self, isRaid, element, "Text"))
end

function Object:GetElementAnchors(element, isRaid)
    return GetElementAnchorsAndOffsets(self, isRaid, element)
end

-- Returns the buff container anchor, the frame anchor, the anchor target and the offsets.
function Object:GetBuffAnchors(isRaid)
    local profile, defaults = self.storage:GetValueAndDefaultAtPath("profile.buffs.frame")
    defaults = type(defaults) == "table" and defaults or {}
    local target = Utils:SanitizeOption(profile and profile.anchorTarget, frameAnchorTargets)
        or defaults.anchorTarget
        or frameAnchorTargets.FRAME
    local position = Utils:SanitizeOption(profile and profile.position, positions) or defaults.position
    if outsideSides[position] then
        -- Outside placements sit beside the frame, never against the health bar.
        target = frameAnchorTargets.FRAME
    end
    local point, relativePoint, offsetX, offsetY = GetPlacementAnchorsAndOffsets(profile, defaults, -40, 40, isRaid)
    return point, relativePoint, target, offsetX, offsetY
end

-- Same as GetBuffAnchors, for a dot group ("primary", "secondary" or "tertiary").
function Object:GetDotAnchors(group, isRaid)
    local profile, defaults = self.storage:GetValueAndDefaultAtPath("profile.dots." .. group .. ".frame")
    defaults = type(defaults) == "table" and defaults or {}
    local target = Utils:SanitizeOption(profile and profile.anchorTarget, frameAnchorTargets)
        or defaults.anchorTarget
        or frameAnchorTargets.FRAME
    local point, relativePoint, offsetX, offsetY = GetPlacementAnchorsAndOffsets(profile, defaults, -40, 40, isRaid)
    return point, relativePoint, target, offsetX, offsetY
end

function Object:GetDotDirection(group)
    return self.storage:GetOptionAtPath("profile.dots." .. group .. ".direction", dotDirections) or dotDirections.AUTO
end

function Object:GetDotSpacing(group)
    return self.storage:GetIntegerAtPath("profile.dots." .. group .. ".spacing", 0, 10) or 1
end

function Object:GetDotStyle(group)
    return self.storage:GetOptionAtPath("profile.dots." .. group .. ".style", dotStyles) or dotStyles.DOT
end

function Object:GetDotSize(group)
    return self.storage:GetIntegerAtPath("profile.dots." .. group .. ".size", 4, 24) or 10
end

function Object:ResetDotGroupSettings(group)
    local settings = defaultDotSettings[group]
    if not settings then
        return false
    end
    for key, value in pairs(settings.frame) do
        self.storage:SetValue("profile.dots." .. group .. ".frame." .. key, value)
    end
    self.storage:SetValue("profile.dots." .. group .. ".direction", settings.direction)
    self.storage:SetValue("profile.dots." .. group .. ".spacing", settings.spacing)
    self.storage:SetValue("profile.dots." .. group .. ".style", settings.style)
    self.storage:SetValue("profile.dots." .. group .. ".size", settings.size)
    return true
end

function Object:ResetDotSettings()
    for group in pairs(defaultDotSettings) do
        self:ResetDotGroupSettings(group)
    end
end

function Object:ResetBuffFrameSettings()
    for key, value in pairs(defaultBuffFrameSettings) do
        self.storage:SetValue("profile.buffs.frame." .. key, value)
    end
end

function Object:GetElementColor(element, isRaid)
    return GetElementColor(self, isRaid, element)
end

function Object:GetElementColorMode(element, isRaid)
    return (ResolveColorMode(self, isRaid, element))
end

function Object:GetElementFontSize(element, isRaid)
    return GetElementFontSize(self, isRaid, element)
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
db.ELEMENTS = { NAME = "playerName", STATUS = "playerStatus" }
db.POSITIONS = positions
db.ALIGNMENTS = alignments
db.DOT_DIRECTIONS = dotDirections
db.DOT_STYLES = dotStyles

if addon then
    addon.DB = db
end
