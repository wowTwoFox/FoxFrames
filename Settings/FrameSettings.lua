local _, addon = ...
local FF = FoxFrames
local SettingsCommon = addon.SettingsCommon
local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local FrameSettings = {}
addon.FrameSettings = FrameSettings

function FrameSettings:CreatePartySettings(rootCategory, options)
    local prefix = options and options.prefix
    if not (rootCategory and type(prefix) == "string" and prefix ~= "") then return end

    local category = rootCategory
    SettingsLib:CreateHeader(category, { name = "Party Frames" })
    addon:CreateSettingsWarning(
        category,
        "Warning: Standard party frames",
        "Enable Use Raid-Style Party Frames in Edit Mode to apply FoxFrames settings in a party. Show In Solo still works.",
        function() return not BlizzardSettings:GetUseRaidStylePartyFrames() end
    )
    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.showInSolo", name = "Show In Solo",
        onChanged = function() FF:ShowPartyFrameIfNeeded() end,
        desc = "Show the compact party frame while solo, regardless of party-frame style. Blizzard controls the preview in Edit Mode.",
        prefix = prefix,
    })
    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.showTitle", name = "Show Title",
        onChanged = function() FF:ShowPartyFrameTitleIfNeeded() end,
        desc = "Toggle the title visibility on the frame.",
        prefix = prefix,
    })
    SettingsCommon:CreateCheckbox(category, {
        path = "profile.partyFrame.allowAnyAnchoring", name = "Allow Any Anchoring",
        onChanged = function() FF:SetAllowAnyAnchoring() end,
        desc = "By default, Blizzard's party frames will convert anchoring to top-left. This results in always top-left alignment of frames. Enabling this will allow you to use other anchor points such as center, bottom or right. You will need to re-anchor the party frames after changing this setting.",
        prefix = prefix,
    })
    SettingsLib:CreateText(category, "You will need to re-center the party frames on the UI to set the new anchor point.")
end
