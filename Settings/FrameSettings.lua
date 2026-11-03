local addonName, addon = ...
local FF = FoxFrames
local Utils = addon.Utils
local DB = addon.DB
local SettingsCommon = addon.SettingsCommon
local Constants = addon.Constants

local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")
local SETTINGS_PREFIX = "FoxFrames_"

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

    local function CreateCustomizeControl(section, label)
        local key = "customize" .. section
        if opts.isRaid then
            SettingsCommon:CreateDropdown(category, {
                path = path .. "." .. key .. "Type",
                name = "Customize",
                values = {
                    PARTY = "Use Party Settings",
                    ENABLED = "Enabled",
                    DISABLED = "Disabled",
                },
                order = { "PARTY", "ENABLED", "DISABLED" },
                sanitize = function(value, fallback)
                    return Utils:SanitizeOption(value, DB.RAID_FRAME_OVERRIDE_TYPES) or fallback
                end,
                onChanged = function(_)
                    onChanged(key .. "Type")
                end,
                prefix = prefix,
                desc = "Use the Party " .. label .. " settings, customize it separately for raids, or leave it as Blizzard's default.",
            })
        else
            SettingsCommon:CreateCheckbox(category, {
                path = path .. "." .. key,
                name = "Customize",
                prefix = prefix,
                onChanged = function()
                    onChanged(key)
                end,
                desc = "When off, Blizzard's default " .. label .. " is used.",
            })
        end
    end

    SettingsLib:CreateHeader(category, {
        name = "Text",
    })

    CreateCustomizeControl("Text", "text")

    SettingsCommon:AddTextSettings(category, {
        path = path .. ".text",
        prefix = prefix,
        onChanged = function(settingKey)
            onChanged(settingKey)
        end,
    })

    SettingsLib:CreateHeader(category, {
        name = "Placement",
    })

    CreateCustomizeControl("Frame", "placement")

    SettingsCommon:AddFrameSettings(category, {
        path = path .. ".frame",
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

    SettingsLib:CreateHeader(category, {
        name = "Frame Settings",
    })

    SettingsLib:CreateText(
        category,
        "You need to enable 'Raid Style Party Frames' in 'Edit Mode' to benefit from these settings."
    )

    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.showInSolo",
        name = "Show In Solo",
        onChanged = function(_)
            FF:ShowPartyFrameIfNeeded()
        end,
        desc = "Toggle the frame visibility when solo.",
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

    local playerNameCategory = SettingsLib:CreateCategory(rootCategory, "Party: Player Name")
    CreatePlayerElementSettings(playerNameCategory, {
        prefix = prefix .. "PlayerName_",
        path = basePath .. ".playerName",
        onChanged = function(_)
            FF:ApplyPlayerNameSettings()
        end,
    })

    local playerStatusCategory = SettingsLib:CreateCategory(rootCategory, "Party: Player Status")
    CreatePlayerElementSettings(playerStatusCategory, {
        prefix = prefix .. "PlayerStatus_",
        path = basePath .. ".playerStatus",
        onChanged = function(_)
            FF:ApplyPlayerStatusSettings()
        end,
    })
end

function FrameSettings:CreateRaidSettings(rootCategory, options)
    local opts = type(options) == "table" and options or {}
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil

    if not (rootCategory and prefix) then
        return
    end

    local basePath = "profile.raidFrame"

    local raidPlayerNameCategory = SettingsLib:CreateCategory(rootCategory, "Raid: Player Name")
    CreatePlayerElementSettings(raidPlayerNameCategory, {
        isRaid = true,
        prefix = prefix .. "PlayerName_",
        path = basePath .. ".playerName",
        onChanged = function(_)
            FF:ApplyPlayerNameSettings()
        end,
    })

    local raidPlayerStatusCategory = SettingsLib:CreateCategory(rootCategory, "Raid: Player Status")
    CreatePlayerElementSettings(raidPlayerStatusCategory, {
        isRaid = true,
        prefix = prefix .. "PlayerStatus_",
        path = basePath .. ".playerStatus",
        onChanged = function(_)
            FF:ApplyPlayerStatusSettings()
        end,
    })
end
