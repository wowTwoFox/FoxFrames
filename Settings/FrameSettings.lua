local addonName, addon = ...
local FF = FoxFrames
local Utils = addon.Utils
local DB = addon.DB
local SettingsCommon = addon.SettingsCommon

local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local FrameSettings = {}
addon.FrameSettings = FrameSettings

assert(SettingsCommon, "FoxFrames: SettingsCommon module missing (load order issue)")
assert(type(SettingsCommon.AddFrameSettings) == "function", "FoxFrames: SettingsCommon missing AddFrameSettings")
assert(type(SettingsCommon.AddTextSettings) == "function", "FoxFrames: SettingsCommon missing AddTextSettings")
assert(type(SettingsCommon.CreateCheckbox) == "function", "FoxFrames: SettingsCommon missing CreateCheckbox")
assert(type(SettingsCommon.CreateDropdown) == "function", "FoxFrames: SettingsCommon missing CreateDropdown")
assert(type(SettingsCommon.CreateSlider) == "function", "FoxFrames: SettingsCommon missing CreateSlider")

local GROWTH_DIRECTION_LABELS = SettingsCommon.GROWTH_DIRECTION_LABELS
assert(type(GROWTH_DIRECTION_LABELS) == "table", "FoxFrames: SettingsCommon missing GROWTH_DIRECTION_LABELS")

local function ValidateSettingsPath(path)
    if DB.storage and type(path) == "string" and path ~= "" then
        DB.storage:ValidatePathExists(path)
    end
end

local function CreatePlayerElementSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    assert(type(onChanged) == "function", "FoxFrames: CreatePlayerElementSettings requires onChanged callback")

    if not (category and path and prefix) then
        return
    end

    ValidateSettingsPath(path)

    local function CreateCustomizeControl(section, label, controlName, expandWith)
        local key = "customize" .. section
        if opts.isRaid then
            local element = SettingsCommon:CreateDropdown(category, {
                path = path .. "." .. key .. "Type",
                name = controlName,
                values = {
                    PARTY = "Same as Party",
                    ENABLED = "Custom",
                    DISABLED = "Blizzard Default",
                },
                order = { "PARTY", "ENABLED", "DISABLED" },
                sanitize = function(value, fallback)
                    return Utils:SanitizeOption(value, DB.RAID_FRAME_OVERRIDE_TYPES) or fallback
                end,
                onChanged = function(_)
                    onChanged(key .. "Type")
                end,
                prefix = prefix,
                expandWith = expandWith,
                desc = "Same as Party uses the Party " .. label .. " settings. Custom uses the settings below. Blizzard Default leaves it untouched.",
            })
            return element, function()
                return DB.storage:GetOptionAtPath(path .. "." .. key .. "Type", DB.RAID_FRAME_OVERRIDE_TYPES) == "ENABLED"
            end
        else
            local booleanPath = path .. "." .. key
            local defaultCustom = DB.storage:GetDefaultAtPath(booleanPath) == true
            local element = SettingsCommon:CreateDropdown(category, {
                key = booleanPath,
                name = controlName,
                default = defaultCustom and "CUSTOM" or "DEFAULT",
                values = {
                    CUSTOM = "Custom",
                    DEFAULT = "Blizzard Default",
                },
                order = { "CUSTOM", "DEFAULT" },
                get = function()
                    return DB.storage:GetBooleanAtPath(booleanPath) == true and "CUSTOM" or "DEFAULT"
                end,
                set = function(value)
                    if DB.storage:SetValue(booleanPath, value == "CUSTOM") then
                        onChanged(key)
                    end
                end,
                prefix = prefix,
                expandWith = expandWith,
                desc = "Custom uses the settings below. Blizzard Default leaves the " .. label .. " untouched.",
            })
            return element, function()
                return DB.storage:GetBooleanAtPath(booleanPath) == true
            end
        end
    end

    local title = opts.title or "Player"

    SettingsLib:CreateHeader(category, {
        name = title,
    })

    local textSection = SettingsLib:CreateExpandableSection(category, {
        name = "Text Style",
        expanded = false,
    })

    local textElement, textIsCustom = CreateCustomizeControl("Text", "text style", "Text Style", textSection)

    local function AddScaleSlider(key, name, desc, section, expandWith)
        SettingsCommon:CreateSlider(category, {
            path = path .. "." .. key,
            name = name,
            min = 50,
            max = 100,
            step = 5,
            formatter = function(value)
                return string.format("%d%%", Utils:ClampInteger(value, 50, 100, 100))
            end,
            sanitize = function(value, fallback)
                return Utils:ClampInteger(value, 50, 100, fallback)
            end,
            onChanged = function()
                onChanged(key)
            end,
            desc = desc,
            prefix = prefix,
            parent = section.element,
            parentCheck = function()
                return DB.storage:GetOptionAtPath(path .. ".customize" .. section.name .. "Type", DB.RAID_FRAME_OVERRIDE_TYPES) == "PARTY"
            end,
            expandWith = expandWith,
        })
    end

    if opts.isRaid then
        AddScaleSlider("textScale", "Text Scale",
            "Shrinks the Party text size on raid frames. Only used while Text Style is Same as Party.",
            { element = textElement, name = "Text" }, textSection)
    end

    SettingsCommon:AddTextSettings(category, {
        path = path .. ".text",
        parent = textElement,
        parentCheck = textIsCustom,
        expandWith = textSection,
        prefix = prefix,
        onChanged = function(settingKey)
            onChanged(settingKey)
        end,
    })

    local colorSection = SettingsLib:CreateExpandableSection(category, {
        name = "Color",
        expanded = false,
    })

    SettingsCommon:AddColorSettings(category, {
        expandWith = colorSection,
        path = path .. ".text",
        modePath = path .. ".colorMode",
        modeEnum = opts.isRaid and DB.RAID_COLOR_MODES or DB.COLOR_MODES,
        modeValues = opts.isRaid and {
            PARTY = "Same as Party",
            CLASS = "Class Color",
            CUSTOM = "Custom",
            DEFAULT = "Blizzard Default",
        } or {
            CLASS = "Class Color",
            CUSTOM = "Custom",
            DEFAULT = "Blizzard Default",
        },
        modeOrder = opts.isRaid and { "PARTY", "CLASS", "CUSTOM", "DEFAULT" } or { "CLASS", "CUSTOM", "DEFAULT" },
        modeDesc = "Class Color uses each unit's class color, Custom uses the color below. Blizzard Default leaves the " .. title:lower() .. " color untouched.",
        prefix = prefix,
        onChanged = function(settingKey)
            onChanged(settingKey)
        end,
    })

    local frameSection = SettingsLib:CreateExpandableSection(category, {
        name = "Placement",
        expanded = false,
    })

    local frameElement, frameIsCustom = CreateCustomizeControl("Frame", "placement", "Placement", frameSection)

    if opts.isRaid then
        AddScaleSlider("placementScale", "Placement Scale",
            "Shrinks the Party position and alignment offsets on raid frames. Only used while Placement is Same as Party.",
            { element = frameElement, name = "Frame" }, frameSection)
    end

    SettingsCommon:AddFrameSettings(category, {
        path = path .. ".frame",
        insideOnly = opts.isRaid == true,
        parent = frameElement,
        parentCheck = frameIsCustom,
        expandWith = frameSection,
        prefix = prefix,
        onChanged = function(settingKey)
            onChanged(settingKey)
        end,
    })
end

function FrameSettings:CreatePartySettings(rootCategory, options)
    local opts = type(options) == "table" and options or {}
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil

    if not (rootCategory and prefix) then
        return
    end

    local category = SettingsLib:CreateCategory(rootCategory, "Party")

    addon:CreateSettingsWarning(
        category,
        "Warning: Standard party frames",
        "Enable Use Raid-Style Party Frames in Edit Mode to apply FoxFrames settings in a party. Show In Solo still works.",
        function()
            return not BlizzardSettings:GetUseRaidStylePartyFrames()
        end
    )

    SettingsLib:CreateHeader(category, {
        name = "Frame Settings",
    })

    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.showInSolo",
        name = "Show In Solo",
        onChanged = function(_)
            FF:ShowPartyFrameIfNeeded()
        end,
        desc = "Show the compact party frame while solo, regardless of party-frame style. Blizzard controls the preview in Edit Mode.",
        prefix = prefix,
    })

    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.showTitle",
        name = "Show Title",
        onChanged = function(_)
            FF:ShowPartyFrameTitleIfNeeded()
        end,
        desc = "Toggle the title visibility on the frame.",
        prefix = prefix,
    })

    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.allowAnyAnchoring",
        name = "Allow Any Anchoring",
        onChanged = function(_)
            FF:SetAllowAnyAnchoring()
        end,
        desc = "By default, Blizzard's party frames will convert anchoring to top-left. This results in always top-left alignment of frames. Enabling this will allow you to use other anchor points such as center, bottom or right. You will need to re-anchor the party frames after changing this setting.",
        prefix = prefix,
    })

    SettingsLib:CreateText(
        category,
        "You will need to re-center the party frames on the UI to set the new anchor point."
    )

    local basePath = "profile.partyFrame"

    CreatePlayerElementSettings(category, {
        title = "Player Name",
        prefix = prefix .. "PlayerName_",
        path = basePath .. ".playerName",
        onChanged = function(_)
            FF:ApplyPlayerNameSettings()
        end,
    })

    CreatePlayerElementSettings(category, {
        title = "Player Status",
        prefix = prefix .. "PlayerStatus_",
        path = basePath .. ".playerStatus",
        onChanged = function(_)
            FF:ApplyPlayerStatusSettings()
        end,
    })

    addon.BuffSettings:CreateBuffSettings(category, {
        prefix = prefix,
    })
end

function FrameSettings:CreateRaidSettings(rootCategory, options)
    local opts = type(options) == "table" and options or {}
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil

    if not (rootCategory and prefix) then
        return
    end

    local basePath = "profile.raidFrame"

    local category = SettingsLib:CreateCategory(rootCategory, "Raid")

    CreatePlayerElementSettings(category, {
        title = "Player Name",
        isRaid = true,
        prefix = prefix .. "PlayerName_",
        path = basePath .. ".playerName",
        onChanged = function(_)
            FF:ApplyPlayerNameSettings()
        end,
    })

    CreatePlayerElementSettings(category, {
        title = "Player Status",
        isRaid = true,
        prefix = prefix .. "PlayerStatus_",
        path = basePath .. ".playerStatus",
        onChanged = function(_)
            FF:ApplyPlayerStatusSettings()
        end,
    })
end
