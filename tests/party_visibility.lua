local events, timers, editModeCallbacks = {}, {}, {}
local solo = false
local showInSolo = true
local previewShown = false
local shown = true
local setShownCalls = 0
local allowAnyAnchoring = true
local messages = {}
local combat = false
local parentSize = { width = 4, height = 2 }
local layoutUpdates = 0

FoxFrames = {
    Print = function(_, message) messages[#messages + 1] = message end,
    IsEnabled = function() return true end,
    RegisterEvent = function(_, event, handler) events[event] = handler end,
    RequestFrameRefresh = function() end,
    InAllowedGroup = function() return false end,
    EDIT_MODE_LAYOUTS_UPDATED = function() end,
    ShowPlayerFrameIfNeeded = function() end,
}

local addon = {
    SetupQuickbar = function() end,
    MinimapButton = { Initialize = function() end, UpdateVisibility = function() end },
    Utils = {
        GetLogChatFrame = function() end,
        Log = function() end,
    },
    Blizzard = {
        InSoloMode = function() return solo end,
    },
    DB = {
        GetShowInSolo = function() return showInSolo end,
        GetAllowAnyAnchoring = function() return allowAnyAnchoring end,
    },
    GlobalsDB = { db = { global = {} } },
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
local editModeManager = { editModeActive = false }
rawset(_G, "EditModeManagerFrame", editModeManager)
rawset(_G, "EventRegistry", {
    RegisterCallback = function(_, event, callback, owner)
        assert(owner == FoxFrames)
        editModeCallbacks[event] = callback
    end,
})
rawset(_G, "CompactPartyFrame", {
    RefreshMembers = function() error("restoring position must not refresh protected member state") end,
    SetShown = function(_, value)
        shown = value
        setShownCalls = setShownCalls + 1
    end,
    UpdateVisibility = function()
        shown = previewShown
        FoxFrames:ShowPartyFrameIfNeeded() -- Simulate the post-hook on Blizzard's visibility update.
    end,
})
rawset(_G, "PartyFrame", {
    alwaysUseTopLeftAnchor = true,
    UpdatePaddingAndLayout = function()
        layoutUpdates = layoutUpdates + 1
        parentSize.width = shown and 304 or 4
        parentSize.height = shown and 152 or 2
    end,
})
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
local setupHook, nameHook
rawset(_G, "DefaultCompactUnitFrameSetup", function() end)
rawset(_G, "CompactUnitFrame_UpdateName", function() end)
rawset(_G, "hooksecurefunc", function(target, callback)
    if target == "DefaultCompactUnitFrameSetup" then setupHook = callback end
    if target == "CompactUnitFrame_UpdateName" then nameHook = callback end
end)
assert(loadfile("Core.lua"))("FoxFrames", addon)
FoxFrames.EDIT_MODE_LAYOUTS_UPDATED = function() end
FoxFrames.InAllowedGroup = function() return false end
FoxFrames.RequestFrameRefresh = function() end
FoxFrames:OnEnable()

local originalUpdateText = FoxFrames.UpdateTextElement
local refreshed = {}
FoxFrames.UpdateTextElement = function(_, _, name) refreshed[#refreshed + 1] = name end
local scaledFrame = { statusText = { _ffLastFontSize = 12 } }
addon.Blizzard.IsManagedFrame = function(_, frame) return frame == scaledFrame end
assert(setupHook, "Blizzard frame setup must refresh scaled text")
setupHook({ statusText = {} })
assert(#refreshed == 0, "unmanaged compact frames must not be customized")
setupHook(scaledFrame)
assert(scaledFrame.statusText._ffLastFontSize == nil and refreshed[1] == "name" and refreshed[2] == "statusText",
    "a Blizzard layout refresh must establish a new status font baseline")
refreshed = {}
addon.DB.storage = { GetValuesTableAtPath = function() return { placementMode = "CUSTOM", anchorTarget = "NAME" } end }
nameHook(scaledFrame)
assert(refreshed[1] == "name" and refreshed[2] == "statusText",
    "name changes must realign status text anchored to the name")
refreshed = {}
nameHook({})
assert(#refreshed == 0, "unmanaged name updates must not update status text")
addon.DB.storage = { GetValuesTableAtPath = function() return { placementMode = "BLIZZARD", anchorTarget = "NAME" } end }
nameHook(scaledFrame)
assert(#refreshed == 1 and refreshed[1] == "name",
    "following Edit Mode must not unnecessarily reposition status after a name update")
addon.DB.storage = nil
FoxFrames.UpdateTextElement = originalUpdateText

events.GROUP_ROSTER_UPDATE(FoxFrames, "GROUP_ROSTER_UPDATE")
assert(#timers == 1 and timers[1].delay == 0.1, "expected one delayed party-frame visibility correction")
assert(setShownCalls == 0, "visibility correction should wait for Blizzard's roster updates")
solo = true
timers[1].callback()
assert(shown and setShownCalls == 1, "solo party frames should be restored after leaving a group")
assert(parentSize.width == 304 and parentSize.height == 152,
    "startup must resize the empty parent even if the solo frame is already shown")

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

shown = false
parentSize.width, parentSize.height = 4, 2
solo = true
showInSolo = true
FoxFrames:ShowPartyFrameIfNeeded()
assert(shown and parentSize.width == 304 and parentSize.height == 152,
    "showing the solo frame must resize the previously empty parent")
showInSolo = false
FoxFrames:ShowPartyFrameIfNeeded()
assert(not shown and parentSize.width == 4 and parentSize.height == 2,
    "hiding the solo frame must also update its parent's size")
local previousLayouts = layoutUpdates
showInSolo = true
combat = true
FoxFrames:ShowPartyFrameIfNeeded()
assert(layoutUpdates == previousLayouts and not shown, "combat must block visibility and layout updates")
combat = false
FoxFrames:PLAYER_REGEN_ENABLED()
assert(shown and parentSize.width == 304 and parentSize.height == 152,
    "combat exit must apply deferred solo visibility with matching parent size")
previousLayouts = layoutUpdates
editModeManager.editModeActive = true
FoxFrames:ShowPartyFrameIfNeeded()
editModeManager.editModeActive = false
solo = false
FoxFrames:ShowPartyFrameIfNeeded()
assert(layoutUpdates == previousLayouts, "Edit Mode and group layouts must remain controlled by Blizzard")

local textRefreshReason
FoxFrames.UpdateFrames = function(_, reason) textRefreshReason = reason end
FoxFrames._ffTextLayoutPending = true
FoxFrames:PLAYER_REGEN_ENABLED()
assert(not FoxFrames._ffTextLayoutPending and textRefreshReason == "restore text layout after combat",
    "combat exit must retry a deferred text layout restoration")

print("Party frame visibility tests passed")
