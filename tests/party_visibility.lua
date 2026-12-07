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
local textureMode = "BLIZZARD"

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
        GetClassTokenForUnit = function(_, unit) return unit == "party1" and "MAGE" end,
    },
    DB = {
        HEALTH_BAR_TEXTURE_MODES = { CLASS = "CLASS" },
        GetShowInSolo = function() return showInSolo end,
        GetAllowAnyAnchoring = function() return allowAnyAnchoring end,
        GetHealthBarTextureMode = function() return textureMode end,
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
local region = { path = "original", horizontal = false, vertical = true, alpha = 0.65 }
function region:GetAlpha() return self.alpha end
function region:SetAlpha() error("native health textures must not be made transparent") end
function region:GetHorizTile() return self.horizontal end
function region:GetVertTile() return self.vertical end
function region:SetHorizTile(value) self.horizontal = value end
function region:SetVertTile(value) self.vertical = value end
function region:SetTexCoord(...) self.coords = { ... } end
function region:SetTexture(path, horizontal, vertical)
    self.path, self.wrapHorizontal, self.wrapVertical = path, horizontal, vertical
    return true
end
local bar = {}
function bar:GetStatusBarTexture() return region end
function bar.HookScript() error("native texture rendering must not install resize hooks") end
function bar.CreateTexture() error("native texture rendering must not add overlays") end
function bar.CreateMaskTexture() error("native texture rendering must not add masks") end
rawset(_G, "CreateFrame", function() error("native texture rendering must not add clipping frames") end)
local astral = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-starfield.tga"
local streaks = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-streaks.tga"
function bar:SetStatusBarTexture(path) region.path = path end
addon.Utils.EnsureTexturePath = function() return region.path end
local selected = astral
local selectedClassToken
addon.DB.GetHealthBarTexture = function(_, classToken)
    selectedClassToken = classToken
    return selected
end
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == astral and region.horizontal and region.vertical and region.alpha == 0.65)
selected = streaks
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == streaks and region.horizontal and region.vertical,
    "streaks must retain native-size rendering rather than stretching")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-center-glow.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(not region.horizontal and region.vertical and region.alpha == 0.65,
    "smooth gradients must retain native rendering")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-canopy.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and region.horizontal and region.vertical and region.alpha == 0.65)
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and region.horizontal and region.vertical and region.alpha == 0.65)
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-shaman-portrait.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and region.horizontal and region.vertical and region.alpha == 0.65,
    "portrait-inspired class textures must retain native-size rendering")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-shaman-icon-inspired.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and region.horizontal and region.vertical and region.alpha == 0.65,
    "icon-inspired class textures must retain native-size rendering")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-center-glow.tga"
region:SetTexCoord(0, 0.4, 0, 0.6)
FoxFrames:UpdateHealthBarTexture(bar)
assert(not region.horizontal and region.vertical and region.coords[2] == 1 and region.coords[4] == 1,
    "switching to center glow must clear cropped coordinates")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-star-glow.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and not region.horizontal and region.vertical and region.alpha == 0.65,
    "Star Glow must render its combined image directly, without hiding the native fill")
selected = astral
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == astral and region.horizontal and region.vertical and region.alpha == 0.65)
textureMode = "CLASS"
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage.tga"
FoxFrames:UpdateTextures({ healthBar = bar, unit = "party1" })
assert(selectedClassToken == "MAGE" and region.path == selected,
    "class mode must select the texture for each frame's unit class")
textureMode = "BLIZZARD"
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\satin.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(not region.horizontal and region.vertical and region.alpha == 0.65,
    "switching to gradients must preserve native opacity")
selected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-star-glow.tga"
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == selected and region.alpha == 0.65,
    "reselecting Star Glow must keep the combined native image visible")
selected = nil
FoxFrames:UpdateHealthBarTexture(bar)
assert(region.path == "original" and not region.horizontal and region.vertical)
assert(region.alpha == 0.65,
    "disabling custom textures must restore the original native rendering")
addon.DB.GetHealthBarTexture = function() return nil end
FoxFrames:SetAllowAnyAnchoring()
assert(PartyFrame.alwaysUseTopLeftAnchor == false
    and CompactRaidFrameContainer.alwaysUseTopLeftAnchor == false,
    "anchoring flags change without changing frame points")
local setupHook, nameHook, updateAllHook, healthColorHook
rawset(_G, "DefaultCompactUnitFrameSetup", function() end)
rawset(_G, "CompactUnitFrame_UpdateName", function() end)
rawset(_G, "CompactUnitFrame_UpdateAll", function() end)
rawset(_G, "CompactUnitFrame_UpdateHealthColor", function() end)
rawset(_G, "hooksecurefunc", function(target, callback)
    if target == "DefaultCompactUnitFrameSetup" then setupHook = callback end
    if target == "CompactUnitFrame_UpdateName" then nameHook = callback end
    if target == "CompactUnitFrame_UpdateAll" then updateAllHook = callback end
    if target == "CompactUnitFrame_UpdateHealthColor" then healthColorHook = callback end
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
nameHook(scaledFrame)
assert(#refreshed == 1 and refreshed[1] == "name",
    "name changes must not reposition independently anchored status text")
refreshed = {}
nameHook({})
assert(#refreshed == 0, "unmanaged name updates must not update status text")
FoxFrames.UpdateTextElement = originalUpdateText

local managedFrame = { healthBar = bar, unit = "party1" }
addon.Blizzard.IsManagedFrame = function(_, frame) return frame == managedFrame end
local memberClass = "DRUID"
addon.Blizzard.GetClassTokenForUnit = function(_, unit)
    assert(unit == "party1")
    return memberClass
end
addon.DB.GetHealthBarTexture = function(_, classToken)
    return classToken or "grain"
end
textureMode = "CLASS"
assert(updateAllHook and healthColorHook, "class textures must follow Blizzard unit and class updates")
updateAllHook(managedFrame)
assert(region.path == "DRUID", "the current member's class texture must be applied")
memberClass = "SHAMAN"
updateAllHook(managedFrame)
assert(region.path == "SHAMAN", "a reused unit token must select the new member's class texture")
memberClass = nil
updateAllHook(managedFrame)
assert(region.path == "grain", "an unresolved class must not retain the previous member's texture")
memberClass = "SHAMAN"
healthColorHook(managedFrame)
assert(region.path == "SHAMAN", "late class information must replace the fallback texture")
memberClass = "DRUID"
updateAllHook({ healthBar = bar, unit = "party1" })
assert(region.path == "SHAMAN", "unmanaged frames must not be customized")
textureMode = "CUSTOM"
healthColorHook(managedFrame)
assert(region.path == "SHAMAN", "class refresh hooks must not change custom textures")
textureMode = "CLASS"
FoxFrames.IsEnabled = function() return false end
updateAllHook(managedFrame)
assert(region.path == "SHAMAN", "disabled FoxFrames must not refresh class textures")
FoxFrames.IsEnabled = function() return true end
textureMode = "BLIZZARD"
addon.DB.GetHealthBarTexture = function() return nil end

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
