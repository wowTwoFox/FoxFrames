local events, timers = {}, {}
local solo = false
local shown = true
local setShownCalls = 0

FoxFrames = {
    Print = function() end,
    RegisterEvent = function(_, event, handler) events[event] = handler end,
    RequestFrameRefresh = function() end,
    InAllowedGroup = function() return false end,
    EDIT_MODE_LAYOUTS_UPDATED = function() end,
    ShowPlayerFrameIfNeeded = function() end,
}

local addon = {
    Utils = {
        GetLogChatFrame = function() end,
        Log = function() end,
    },
    Blizzard = {
        InSoloMode = function() return solo end,
    },
    DB = {
        GetShowInSolo = function() return true end,
    },
    GlobalsDB = {},
}

rawset(_G, "LibStub", function(library)
    assert(library == "AceAddon-3.0")
    return {
        NewAddon = function() return FoxFrames end,
    }
end)
rawset(_G, "C_Timer", {
    After = function(delay, callback)
        timers[#timers + 1] = { delay = delay, callback = callback }
    end,
})
rawset(_G, "CompactPartyFrame", {
    SetShown = function(_, value)
        shown = value
        setShownCalls = setShownCalls + 1
    end,
})

assert(loadfile("Modules/FoxFrames.lua"))("FoxFrames", addon)
string.trim = function(text) return text:match("^%s*(.-)%s*$") end
local hideRequested
FoxFrames.SetHideBlizzardBuffs = function(_, hidden) hideRequested = hidden end
FoxFrames.GetHideBlizzardBuffs = function() return hideRequested end
FoxFrames:SlashCommand("buffs blizzard hide")
assert(hideRequested == true, "hide command must invoke the Blizzard buff experiment")
FoxFrames:SlashCommand("buffs blizzard show")
assert(hideRequested == false, "show command must restore Blizzard buff counts")
assert(loadfile("Core.lua"))("FoxFrames", addon)
FoxFrames.EDIT_MODE_LAYOUTS_UPDATED = function() end
FoxFrames.InAllowedGroup = function() return false end
FoxFrames.RequestFrameRefresh = function() end
FoxFrames:OnEnable()

events.GROUP_ROSTER_UPDATE(FoxFrames, "GROUP_ROSTER_UPDATE")
assert(#timers == 1 and timers[1].delay == 0.1, "expected one delayed party-frame visibility correction")
assert(setShownCalls == 0, "visibility correction should wait for Blizzard's roster updates")
solo = true
timers[1].callback()
assert(shown and setShownCalls == 1, "solo party frames should be restored after leaving a group")

events.GROUP_ROSTER_UPDATE(FoxFrames, "GROUP_ROSTER_UPDATE")
solo = false
timers[2].callback()
assert(shown and setShownCalls == 1, "group visibility should remain controlled by Blizzard")

print("Party frame visibility tests passed")
