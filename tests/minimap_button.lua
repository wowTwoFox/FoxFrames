local enabled, combat, settingsShown = true, false, false
local opened, closed, messages = 0, 0, {}
local registered, object
local icon = { visible = false, registrations = 0 }
local broker = {
    NewDataObject = function(_, name, data)
        assert(name == "FoxFramesDev")
        object = data
        return data
    end,
}
rawset(_G, "LibStub", {
    GetLibrary = function(_, name)
        if name == "LibDataBroker-1.1" then return broker end
        if name == "LibDBIcon-1.0" then return icon end
        error("Unexpected library " .. name)
    end,
})
function icon:Register(name, data, db)
    assert(name == "FoxFramesDev" and data == object)
    registered, self.db = name, db
    self.registrations = self.registrations + 1
    self.visible = not db.hide
end
function icon:Show(name) assert(name == registered); self.visible = true end
function icon:Hide(name) assert(name == registered); self.visible = false end

FoxFrames = {
    IsEnabled = function() return enabled end,
    OpenSettings = function() opened = opened + 1; settingsShown = true end,
    Print = function(_, message) messages[#messages + 1] = message end,
}
rawset(_G, "InCombatLockdown", function() return combat end)
rawset(_G, "SettingsPanel", { IsShown = function() return settingsShown end })
rawset(_G, "HideUIPanel", function() closed = closed + 1; settingsShown = false end)
local global = { showMinimapButton = true, minimap = { hide = true, minimapPos = 90 } }
local addon = { GlobalsDB = { db = { global = global } } }
assert(loadfile("Modules/Quickbar.lua"))("FoxFramesDev", addon)
assert(loadfile("Modules/MinimapButton.lua"))("FoxFramesDev", addon)
local minimap = addon.MinimapButton
minimap:Initialize()
minimap:Initialize()
assert(registered == "FoxFramesDev" and icon.registrations == 1 and icon.db == global.minimap)
assert(icon.visible and not global.minimap.hide and global.minimap.minimapPos == 90)
assert(object.icon == "Interface\\AddOns\\FoxFramesDev\\Assets\\foxframes-blue-gold-fox.png")
object.OnClick(nil, "RightButton")
assert(opened == 0)
object.OnClick(nil, "LeftButton")
object.OnClick(nil, "LeftButton")
assert(opened == 1 and closed == 1)
combat = true
object.OnClick(nil, "LeftButton")
assert(opened == 1 and #messages == 1)
combat = false
local tooltip = {}
function tooltip:SetText(text) self.text = text end
function tooltip:AddLine(text) self.line = text end
object.OnTooltipShow(tooltip)
assert(tooltip.text == "FoxFrames" and tooltip.line:find("Drag to move", 1, true))

global.showMinimapButton = false
minimap:UpdateVisibility()
assert(not icon.visible and global.minimap.hide)
global.showMinimapButton = true
enabled = false
minimap:UpdateVisibility()
assert(not icon.visible)
enabled = true
minimap:UpdateVisibility()
assert(icon.visible)
rawset(_G, "FoxBarAPI", { version = 1, RegisterAction = function() end })
minimap:UpdateVisibility()
assert(not icon.visible and global.showMinimapButton, "FoxBar must not overwrite the user's preference")
rawset(_G, "FoxBarAPI", { version = 2 })
minimap:UpdateVisibility()
assert(icon.visible, "an unsupported FoxBar API must not hide the button")
minimap:Hide()
assert(not icon.visible)

rawset(_G, "FoxBarAPI", { version = 1, RegisterAction = function() end })
local withBar = { GlobalsDB = addon.GlobalsDB, Quickbar = addon.Quickbar }
assert(loadfile("Modules/MinimapButton.lua"))("FoxFramesDev", withBar)
withBar.MinimapButton:Initialize()
assert(not withBar.MinimapButton.dbIcon and icon.registrations == 1)
print("Minimap button tests passed")
