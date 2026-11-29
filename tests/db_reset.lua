local addon = {
    DB = {},
    ClientFlavor = { interface = 120105 },
    Utils = { Log = function() end },
}
assert(loadfile("Modules/DBReset.lua"))("FoxFrames", addon)

local otherAddon = { settings = { enabled = true } }
local editMode = { layouts = { "My layout" } }
rawset(_G, "FoxAurasDB", otherAddon)
rawset(_G, "EditModeManagerFrame", editMode)

local function SetSavedData()
    rawset(_G, "FoxFramesDB", {
        profiles = { Default = { migrationIndex = 6 }, Custom = { setting = true } },
        char = { character = { discovery = { 123 } } },
        global = { setting = true },
        profileKeys = { character = "Custom" },
    })
    rawset(_G, "FoxFramesGlobalsDB", {
        profiles = { Default = { setting = true } },
        global = { debug = true, skipRaidStylePartyFramesPrompt = true },
    })
end

local messages = {}
rawset(_G, "FoxFrames", {
    RegisterEvent = function() end,
    RegisterChatCommand = function() end,
    SetAllowAnyAnchoring = function() end,
    GetCompatibilityIssues = function() return {} end,
    SetupOptions = function() end,
    Print = function(_, message) messages[#messages + 1] = message end,
})
addon.SetupQuickbar = function() end
addon.GlobalsDB = {
    InitializeDB = function()
        assert(next(FoxFramesGlobalsDB) == nil, "reset must run before GlobalsDB initialization")
        FoxFramesGlobalsDB.global = { skipRaidStylePartyFramesPrompt = false }
    end,
}
addon.DB.InitializeDB = function()
    assert(FoxFramesGlobalsDB.global, "GlobalsDB must initialize first")
    assert(FoxFramesDB.profiles == nil and FoxFramesDB.char == nil
        and FoxFramesDB.global == nil and FoxFramesDB.profileKeys == nil,
        "all old main database scopes must be removed before initialization")
    FoxFramesDB.profiles = { Default = { enabled = true } }
end
assert(loadfile("Core.lua"))("FoxFrames", addon)
SetSavedData()
FoxFrames:OnInitialize()
assert(#messages == 1 and messages[1]:find("reset", 1, true),
    "existing Retail data reset must be announced")
assert(FoxFramesDB.profiles.Default.enabled
    and not FoxFramesGlobalsDB.global.skipRaidStylePartyFramesPrompt)
assert(rawget(_G, "FoxAurasDB") == otherAddon and otherAddon.settings.enabled
    and EditModeManagerFrame == editMode and editMode.layouts[1] == "My layout",
    "other addon data and Blizzard layouts must be untouched")

FoxFramesDB.profiles.Custom = { setting = "new" }
FoxFramesGlobalsDB.global.debug = true
local saved, globals = FoxFramesDB, FoxFramesGlobalsDB
local reloadedAddon = { DB = {}, ClientFlavor = addon.ClientFlavor }
assert(loadfile("Modules/DBReset.lua"))("FoxFrames", reloadedAddon)
assert(not reloadedAddon.DB:PrepareSavedVariables())
assert(FoxFramesDB == saved and FoxFramesGlobalsDB == globals
    and FoxFramesDB.profiles.Custom.setting == "new" and FoxFramesGlobalsDB.global.debug,
    "new settings in both roots must survive subsequent startup")

rawset(_G, "FoxFramesDB", nil)
rawset(_G, "FoxFramesGlobalsDB", nil)
assert(not addon.DB:PrepareSavedVariables(), "fresh installs need no reset announcement")
assert(type(FoxFramesDB) == "table" and next(FoxFramesGlobalsDB) == nil)
saved, globals = FoxFramesDB, FoxFramesGlobalsDB
assert(not addon.DB:PrepareSavedVariables()
    and FoxFramesDB == saved and FoxFramesGlobalsDB == globals,
    "fresh installs must also retain the reset marker")

rawset(_G, "FoxFramesDB", nil)
rawset(_G, "FoxFramesGlobalsDB", { global = { debug = true } })
assert(addon.DB:PrepareSavedVariables() and next(FoxFramesGlobalsDB) == nil,
    "existing GlobalsDB must reset even when the main database is absent")

for _, interface in ipairs({ 16000, 19999, 50500 }) do
    addon.ClientFlavor.interface = interface
    SetSavedData()
    saved, globals = FoxFramesDB, FoxFramesGlobalsDB
    assert(not addon.DB:PrepareSavedVariables())
    assert(FoxFramesDB == saved and FoxFramesGlobalsDB == globals
        and saved.profiles.Custom.setting and globals.global.debug,
        "Forever and other non-Retail clients must retain all saved data")
    rawset(_G, "FoxFramesDB", nil)
    rawset(_G, "FoxFramesGlobalsDB", nil)
    assert(not addon.DB:PrepareSavedVariables()
        and FoxFramesDB == nil and FoxFramesGlobalsDB == nil,
        "non-Retail clients must not receive a Retail reset marker")
end

print("FoxFrames saved-data reset tests passed")
