local events, timers, editModeCallbacks = {}, {}, {}
local solo = false
local showInSolo = true
local previewShown = false
local shown = true
local setShownCalls = 0
local allowAnyAnchoring = true
local combat = false
local unitAffectingCombat = false
local layoutUpdates = 0
local messages = {}

FoxFrames = {
    Print = function(_, message) messages[#messages + 1] = message end,
    IsEnabled = function() return true end,
    RegisterEvent = function(_, event, handler) events[event] = handler end,
    RegisterChatCommand = function() end,
    RequestFrameRefresh = function() end,
    InAllowedGroup = function() return false end,
    EDIT_MODE_LAYOUTS_UPDATED = function() end,
    ShowPlayerFrameIfNeeded = function() end,
    ApplyPlayerStatusSettingsForFrame = function() end,
    ApplyPlayerNameSettingsForFrame = function() end,
    SetupOptions = function() end,
}

local addon = {
    Utils = {
        GetLogChatFrame = function() end,
        Log = function() end,
    },
    Blizzard = {
        InSoloMode = function() return solo end,
        GetFrames = function() return {} end,
    },
    DB = {
        InitializeDB = function() end,
        GetShowInSolo = function() return showInSolo end,
        GetAllowAnyAnchoring = function() return allowAnyAnchoring end,
    },
    GlobalsDB = {
        db = { global = {} },
        InitializeDB = function() end,
    },
    SetupQuickbar = function() end,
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
rawset(_G, "InCombatLockdown", function() return combat end)
rawset(_G, "UnitAffectingCombat", function() return unitAffectingCombat end)
rawset(_G, "hooksecurefunc", function(target, method, handler)
    if type(target) == "string" then
        if type(method) == "function" and handler == nil then
            handler = method
        end
        local original = _G[target]
        if type(original) == "function" then
            _G[target] = function(...)
                original(...)
                handler(...)
            end
        end
        return
    end
    local original = target[method]
    target[method] = function(...)
        original(...)
        handler(...)
    end
end)
local editModeManager = { editModeActive = false }
rawset(_G, "EditModeManagerFrame", editModeManager)
rawset(_G, "EventRegistry", {
    RegisterCallback = function(_, event, callback, owner)
        assert(owner == FoxFrames)
        editModeCallbacks[event] = callback
    end,
})
local firstMember = {}
rawset(_G, "CompactPartyFrame", {
    SetShown = function(_, value)
        shown = value
        setShownCalls = setShownCalls + 1
    end,
    UpdateVisibility = function()
        shown = previewShown
        FoxFrames:ShowPartyFrameIfNeeded() -- Simulate the post-hook on Blizzard's visibility update.
    end,
    SetSize = function() end,
    ClearAllPoints = function() end,
    SetPoint = function() end,
    RefreshMembers = function() end,
    memberUnitFrames = { firstMember },
})
rawset(_G, "PartyFrame", {
    alwaysUseTopLeftAnchor = true,
    SetPoint = function() end,
    SetSize = function() end,
    SetShown = function() end,
    Hide = function() end,
    Show = function() end,
    UpdatePaddingAndLayout = function() end,
    UpdateSpacingAndLayout = function()
        layoutUpdates = layoutUpdates + 1
    end,
})
rawset(_G, "CompactUnitFrame_UpdateAll", function() end)
rawset(_G, "CompactRaidFrameContainer", {
    alwaysUseTopLeftAnchor = true,
})

assert(loadfile("Modules/BlizzardSettings.lua"))("FoxFrames", addon)
assert(loadfile("Modules/FoxFrames.lua"))("FoxFrames", addon)
rawset(string, "trim", function(text) return text:match("^%s*(.-)%s*$") end)
local hideRequested
FoxFrames.SetHideBlizzardBuffs = function(_, hidden) hideRequested = hidden end
FoxFrames:SlashCommand("buffs blizzard hide")
assert(hideRequested == nil and messages[#messages]:find("removed", 1, true),
    "the removed command must not alter Blizzard buff visibility")
FoxFrames:SlashCommand("buffs settings show")
assert(messages[#messages]:find("removed", 1, true), "experimental settings cannot be re-enabled")
addon.DB.GetHealthBarTexture = function() return nil end
FoxFrames:UpdateFrame({ IsShown = function() return false end, healthBar = {} })
FoxFrames:SetAllowAnyAnchoring()
assert(PartyFrame.alwaysUseTopLeftAnchor == false
    and CompactRaidFrameContainer.alwaysUseTopLeftAnchor == false,
    "anchoring flags change without changing frame points")
assert(loadfile("Core.lua"))("FoxFrames", addon)
FoxFrames.EDIT_MODE_LAYOUTS_UPDATED = function() end
FoxFrames.InAllowedGroup = function() return false end
FoxFrames.RequestFrameRefresh = function() end
FoxFrames:OnInitialize()
PartyFrame:UpdatePaddingAndLayout()
assert(layoutUpdates == 1, "completing Blizzard padding layout must trigger an immediate full layout")
timers[#timers].callback()
assert(layoutUpdates == 1, "the leftover timer must not repeat the completed layout")
table.remove(timers)
layoutUpdates = 0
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

solo = true
editModeManager.editModeActive = true
editModeCallbacks["EditMode.Enter"]()
assert(not shown and setShownCalls == 1, "entering Edit Mode should remove the already-shown solo frame")
previewShown = true
showInSolo = false
CompactPartyFrame:UpdateVisibility()
assert(shown and setShownCalls == 1, "the solo preference must not hide Blizzard's compact preview")

editModeManager.editModeActive = false
editModeCallbacks["EditMode.Exit"]()
assert(#timers == 3, "exiting Edit Mode should schedule restoration after Blizzard's preview cleanup")
timers[3].callback()
assert(not shown and setShownCalls == 2, "exiting should restore the disabled solo preference")
showInSolo = true
editModeCallbacks["EditMode.Exit"]()
timers[4].callback()
assert(shown and setShownCalls == 3, "exiting should also restore an enabled solo preference")

editModeManager.UseRaidStylePartyFrames = function() return false end
local popup
rawset(_G, "StaticPopupDialogs", {})
rawset(_G, "StaticPopup_Show", function(key)
    popup = assert(StaticPopupDialogs[key])
    return popup
end)
local function CheckStartupPrompt()
    events.PLAYER_ENTERING_WORLD("PLAYER_ENTERING_WORLD")
    local timer = timers[#timers]
    assert(timer.delay == 1, "check the prompt after the active layout loads")
    timer.callback()
end
local aurasEnabled = true
rawset(_G, "FoxAuras", {
    IsEnabled = function() return aurasEnabled end,
    MaybePromptForRaidStylePartyFrames = function() end,
})
CheckStartupPrompt()
assert(not popup, "FoxFrames must leave dialog ownership to FoxAuras when both are enabled")
aurasEnabled = false
CheckStartupPrompt()
assert(popup and popup.text:find("FoxFrames needs", 1, true) and popup.button3 == "Don't Ask Again",
    "FoxFrames owns the standalone prompt when FoxAuras is not enabled")
local opened
rawset(_G, "ShowUIPanel", function(frame) opened = frame end)
popup.OnAccept()
assert(opened == editModeManager, "standalone prompt opens Blizzard Edit Mode")
popup.OnAlt()
assert(addon.GlobalsDB.db.global.skipRaidStylePartyFramesPrompt, "standalone dismissal is saved")
popup = nil
FoxFrames._raidStylePartyFramesPromptChecked = nil
_G.FoxRaidStylePartyFramesPromptShown = nil
CheckStartupPrompt()
assert(not popup, "persisted dismissal suppresses the standalone prompt on a new login")

combat = true
FoxFrames:UNIT_MODEL_CHANGED("UNIT_MODEL_CHANGED", "player")
assert(layoutUpdates == 0, "combat model changes must not call protected layout functions")
timers[#timers].callback()
assert(layoutUpdates == 0, "the scheduled layout must remain deferred throughout combat")
combat = false
FoxFrames:PLAYER_REGEN_ENABLED()
timers[#timers].callback()
assert(layoutUpdates == 1, "the deferred layout must retry after combat")

print("Party frame visibility tests passed")
