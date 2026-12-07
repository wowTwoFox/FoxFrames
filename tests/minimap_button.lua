local enabled, combat, editorShown = true, false, false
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
    Print = function(_, message) messages[#messages + 1] = message end,
}
rawset(_G, "InCombatLockdown", function() return combat end)
local global = { showMinimapButton = true, minimap = { hide = true, minimapPos = 90 } }
local addon = {
    GlobalsDB = { db = { global = global } },
    PositionEditor = {
        Open = function(self, selection)
            assert(selection == "name")
            self.activeTab = "positions"
            opened = opened + 1
            editorShown = true
        end,
        Frame = {
            IsShown = function() return editorShown end,
            Hide = function() closed = closed + 1; editorShown = false end,
        },
    },
}
assert(loadfile("Modules/Quickbar.lua"))("FoxFramesDev", addon)
assert(loadfile("Modules/MinimapButton.lua"))("FoxFramesDev", addon)
local minimap = addon.MinimapButton
minimap:Initialize()
minimap:Initialize()
assert(registered == "FoxFramesDev" and icon.registrations == 1 and icon.db == global.minimap)
assert(icon.visible and not global.minimap.hide and global.minimap.minimapPos == 90)
assert(object.icon == "Interface\\AddOns\\FoxFramesDev\\Assets\\foxframes-minimap.png")
object.OnClick(nil, "RightButton")
assert(opened == 0)
object.OnClick(nil, "LeftButton")
object.OnClick(nil, "LeftButton")
assert(opened == 1 and closed == 1)
combat = true
object.OnClick(nil, "LeftButton")
assert(opened == 1 and #messages == 1)
combat = false
local editor = addon.PositionEditor
local frame = editor.Frame
editor.Frame = nil
object.OnClick(nil, "LeftButton")
assert(opened == 2 and editorShown, "the position editor must open before its frame exists")
editor.Frame = frame
object.OnClick(nil, "LeftButton")
assert(closed == 2 and not editorShown)
addon.PositionEditor = nil
object.OnClick(nil, "LeftButton")
assert(opened == 2 and #messages == 2 and messages[2]:find("unavailable", 1, true))
addon.PositionEditor = editor
local tooltip = {}
function tooltip:SetText(text) self.text = text end
function tooltip:AddLine(text) self.line = text end
object.OnTooltipShow(tooltip)
assert(tooltip.text == "FoxFrames" and tooltip.line:find("Editor", 1, true)
    and tooltip.line:find("Drag to move", 1, true))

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
rawset(_G, "FoxBarAPI", { version = 2, RegisterAction = function() end, SetActionActive = function() end })
minimap:UpdateVisibility()
assert(icon.visible and global.showMinimapButton, "FoxBar must not overwrite the user's preference")
rawset(_G, "FoxBarAPI", { version = 2 })
minimap:UpdateVisibility()
assert(icon.visible, "an unsupported FoxBar API must not hide the button")
minimap:Hide()
assert(not icon.visible)

rawset(_G, "FoxBarAPI", { version = 2, RegisterAction = function() end, SetActionActive = function() end })
local withBarGlobal = { minimap = { hide = false, minimapPos = 45 } }
local withBar = {
    GlobalsDB = { db = { global = withBarGlobal } },
    Quickbar = addon.Quickbar,
}
assert(loadfile("Modules/MinimapButton.lua"))("FoxFramesDev", withBar)
withBar.MinimapButton:Initialize()
assert(withBar.MinimapButton.dbIcon and icon.registrations == 2
    and rawget(withBarGlobal, "showMinimapButton") == nil
    and not withBar.MinimapButton:GetShowPreference() and not icon.visible,
    "FoxBar should keep the icon toggle available while defaulting a new preference off")
withBarGlobal.showMinimapButton = true
withBar.MinimapButton:UpdateVisibility()
assert(icon.visible, "the minimap icon should be showable when FoxBar is available")

rawset(_G, "FoxBarAPI", nil)
local lateGlobal = setmetatable({ minimap = { hide = true, minimapPos = 30 } }, {
    __index = { showMinimapButton = true },
})
local lateAddon = { GlobalsDB = { db = { global = lateGlobal } } }
assert(loadfile("Modules/Quickbar.lua"))("FoxFramesDev", lateAddon)
assert(loadfile("Modules/MinimapButton.lua"))("FoxFramesDev", lateAddon)
lateAddon.MinimapButton:Initialize()
assert(icon.visible and rawget(lateGlobal, "showMinimapButton") == nil,
    "without FoxBar, an unset minimap preference should use the shown default")
rawset(_G, "FoxBarAPI", { version = 2, RegisterAction = function() end, SetActionActive = function() end })
lateAddon.MinimapButton:Initialize()
lateAddon.MinimapButton:UpdateVisibility()
assert(not icon.visible and rawget(lateGlobal, "showMinimapButton") == nil
    and not lateAddon.MinimapButton:GetShowPreference(),
    "late FoxBar availability should change only an unset preference to hidden")
rawset(_G, "FoxBarAPI", nil)
lateAddon.MinimapButton:UpdateVisibility()
assert(icon.visible and rawget(lateGlobal, "showMinimapButton") == nil,
    "removing FoxBar should restore the shown default for an unset preference")
print("Minimap button tests passed")
