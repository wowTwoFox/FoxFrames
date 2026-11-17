local buttons, checkboxes = {}, {}
local settingsLib = {
    CreateRootCategory = function() return {} end,
    CreateHeader = function() end,
    CreateButton = function(_, _, info) buttons[info.text] = info end,
    CreateCheckbox = function(_, _, info) checkboxes[info.key] = info end,
    CreateScrollDropdown = function() end,
}
rawset(_G, "LibStub", function() return settingsLib end)
FoxFrames = {}
local addon = {
    Utils = {},
    DB = {
        PLAYER_FRAME_SHOW_TYPES = { ALWAYS = "always", SOLO = "solo", NEVER = "never" },
        DEFAULT_SETTINGS = { partyFrame = {} },
    },
    SettingsCommon = {
        GetTextures = function() return { { path = "texture" } } end,
        AddFrameSettings = function() end,
        AddTextSettings = function() end,
        CreateCheckbox = function() end,
        CreateDropdown = function() end,
        CreateSlider = function() end,
    },
    ProfileSettings = { CreateProfilesSettings = function() end },
    FrameSettings = { CreatePartySettings = function() end, CreateRaidSettings = function() end },
}
assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:SetupOptions()
assert(not buttons["Open Dot Buff Organizer"])
assert(not buttons["Open Toolbar Organizer"] and not checkboxes.ShowToolbar)
print("Main settings tests passed")
