local debugEnabled = false
local messages = {}
FoxFrames = { Print = function(_, message) messages[#messages + 1] = message end }
local function widget()
    local w = { scripts = {}, shown = false }
    function w:SetScript(name, callback) self.scripts[name] = callback end
    function w:SetSize(width, height) self.width, self.height = width, height end
    function w:SetWidth(width) self.width = width end
    function w:SetHeight(height) self.height = height end
    function w:GetWidth() return self.width or 80 end
    function w:GetHeight() return self.height or 100 end
    function w:GetEffectiveScale() return 1 end
    function w:GetCenter() return 200, 200 end
    function w:GetRect() return 0, 0, self:GetWidth(), self:GetHeight() end
    function w:GetLeft() return 0 end
    function w:GetRight() return 100 end
    function w:GetTop() return 100 end
    function w:GetBottom() return -200 end
    function w:ClearAllPoints() end
    function w:SetPoint(...) self.point = { ... } end
    function w:SetShown(value) self.shown = value end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:IsMouseOver() return false end
    function w:EnableMouse() end
    function w:RegisterForDrag() end
    function w:UpdateScrollChildRect() end
    function w:SetTexture(value) self.texture = value end
    function w:SetAtlas(value) self.atlas = value end
    function w:SetDesaturated(value) self.desaturated = value end
    function w:SetText(value) self.text = value end
    function w:SetFrameStrata() end
    function w:SetClampedToScreen() end
    function w:CreateFontString() return widget() end
    return w
end
rawset(_G, "UIParent", widget())
rawset(_G, "CreateFrame", function(_, name)
    local frame = widget()
    if name then rawset(_G, name, frame) end
    return frame
end)
rawset(_G, "LibStub", function() return nil end)
rawset(_G, "ReloadUI", function() end)
local x, y = 0, 0
rawset(_G, "GetCursorPosition", function() return x, y end)
local addon = {
    Utils = { IsDebugEnabled = function() return debugEnabled end },
    GlobalsDB = { db = { global = {} } },
    IconTile = { SIZE = 36 },
    Panel = {},
    WindowPosition = {},
    CollapsibleSection = { GetContentWidth = function() return 80 end },
}
function addon.IconTile:Create()
    local tile = widget()
    tile.Icon, tile.Highlight = widget(), widget()
    return tile
end
function addon.IconTile:SetSize(tile, size) tile:SetSize(size, size) end
assert(loadfile("Components/Toolbar.lua"))("FoxFrames", addon)

local function order()
    return table.concat(FoxFrames:GetToolbarOrder(), ",")
end
local default = "settings,dots,cooldowns,clickCasting,macros,editMode,reload,rebuildDots"
assert(order() == default, "existing default order must be preserved")
FoxFrames:SetupUserToolbar()
local toolbar = rawget(_G, "FoxFramesToolbar")
assert(toolbar.buttons.settings:IsShown() and not toolbar.buttons.rebuildDots:IsShown())
assert(not toolbar.buttons.toolbarOrganizer:IsShown())

assert(FoxFrames:MoveToolbarAction("toolbarOrganizer", "toolbar", "dots"))
assert(order() == "settings,toolbarOrganizer,dots,cooldowns,clickCasting,macros,editMode,reload,rebuildDots")
assert(toolbar.buttons.toolbarOrganizer:IsShown())
assert(FoxFrames:MoveToolbarAction("settings", "available"))
assert(order() == "toolbarOrganizer,dots,cooldowns,clickCasting,macros,editMode,reload,rebuildDots")
assert(not toolbar.buttons.settings:IsShown())
assert(FoxFrames:MoveToolbarAction("reload", "toolbar", "dots"))
assert(order() == "toolbarOrganizer,reload,dots,cooldowns,clickCasting,macros,editMode,rebuildDots")
assert(not FoxFrames:MoveToolbarAction("settings", "toolbar", "unknown"))
assert(#messages == 1, "invalid move should be reported")

debugEnabled = true
FoxFrames:UpdateToolbar()
assert(toolbar.buttons.rebuildDots:IsShown())
debugEnabled = false
FoxFrames:UpdateToolbar()
assert(not toolbar.buttons.rebuildDots:IsShown() and order():find("rebuildDots", 1, true))
debugEnabled = true
FoxFrames:UpdateToolbar()
assert(toolbar.buttons.rebuildDots:IsShown(), "debug selection must survive toggles")

local actions = FoxFrames:GetToolbarActions()
local opened = 0
addon.ToolbarOrganizer = { Open = function() opened = opened + 1 end }
actions.toolbarOrganizer.onClick()
assert(opened == 1, "toolbar action should open the organizer")

assert(loadfile("Settings/ToolbarOrganizer.lua"))("FoxFrames", addon)
local organizer = addon.ToolbarOrganizer
organizer.Child, organizer.Scroll, organizer.DropMarker, organizer.DragIcon = widget(), widget(), widget(), widget()
organizer.DragIcon.Icon = widget()
local function section(key, top, bottom)
    local result = { key = key, title = key, expanded = true, buttons = {}, Frame = widget(), Content = widget() }
    function result.Frame:GetTop() return top end
    function result.Frame:GetBottom() return bottom end
    function result.Content:GetTop() return top - 10 end
    function result:Layout(_, _, _, height) self.contentHeight = height; return height end
    function result:SetTitle() end
    return result
end
local selected = section("toolbar", 100, -20)
local available = section("available", -21, -200)
organizer.sections = { selected, available }
organizer:Refresh()
assert(#selected.items == 8 and selected.contentHeight == 4 * 44 - 8,
    "multi-row toolbar must reserve its full height")

local first = selected.buttons[1]
first.scripts.OnDragStart()
x, y = 2, 90 - 44 - 2
organizer:UpdateDrag()
assert(organizer.DropMarker.shown and organizer.DropMarker.point[5] == -44 - 18)
first.scripts.OnDragStop()
assert(order():find("reload,toolbarOrganizer", 1, true) == 1, "multi-row drag must reorder")

first = selected.buttons[1]
first.scripts.OnDragStart()
x, y = 5, -50
first.scripts.OnDragStop()
assert(not toolbar.buttons.reload:IsShown(), "drag to Available must immediately remove action")
local availableButton
for _, button in ipairs(available.buttons) do
    if button.id == "reload" then availableButton = button end
end
assert(availableButton, "removed action must appear in Available")
availableButton.scripts.OnDragStart()
x, y = 2, 88
availableButton.scripts.OnDragStop()
assert(order():sub(1, 6) == "reload" and toolbar.buttons.reload:IsShown(), "drag in must restore action")

debugEnabled = false
organizer:Refresh()
for _, id in ipairs(selected.items) do assert(id ~= "rebuildDots") end
for _, id in ipairs(available.items) do assert(id ~= "rebuildDots") end
assert(order():find("rebuildDots", 1, true))
assert(FoxFrames:MoveToolbarAction("settings", "toolbar", "reload"))
assert(order():find("rebuildDots", 1, true), "editing while debug is off must preserve hidden actions")
debugEnabled = true
organizer:Refresh()

addon.GlobalsDB.db.global.userToolbar.actions = { "obsoleteAction", "settings", "settings", 42 }
assert(order() == "obsoleteAction,settings", "unknown IDs should survive and duplicate IDs should be ignored")
assert(FoxFrames:MoveToolbarAction("dots", "toolbar"))
assert(order() == "obsoleteAction,settings,dots", "unknown IDs must survive edits")

for _, id in ipairs(FoxFrames:GetToolbarOrder()) do
    if id ~= "obsoleteAction" then assert(FoxFrames:MoveToolbarAction(id, "available")) end
end
assert(not toolbar.firstVisible and toolbar:GetWidth() >= 1, "no visible actions must be safe")
addon.GlobalsDB.db.global.userToolbar.actions = {}
FoxFrames:UpdateToolbar()
assert(order() == "" and toolbar:GetWidth() >= 1, "empty toolbar must be safe")
assert(FoxFrames:ResetToolbarActions() and order() == default, "reset must restore defaults")

local settingsButtons = {}
local settingsLib = {
    CreateRootCategory = function() return {} end,
    CreateHeader = function() end,
    CreateButton = function(_, _, info) settingsButtons[info.text] = info end,
    CreateCheckbox = function() end,
    CreateScrollDropdown = function() end,
}
rawset(_G, "LibStub", function() return settingsLib end)
addon.DB = {
    PLAYER_FRAME_SHOW_TYPES = { ALWAYS = "always", SOLO = "solo", NEVER = "never" },
    DEFAULT_SETTINGS = { partyFrame = {} },
}
addon.SettingsCommon = {
    GetTextures = function() return { { path = "texture" } } end,
    AddFrameSettings = function() end,
    AddTextSettings = function() end,
    CreateCheckbox = function() end,
    CreateDropdown = function() end,
    CreateSlider = function() end,
}
addon.ProfileSettings = { CreateProfilesSettings = function() end }
addon.FrameSettings = { CreatePartySettings = function() end, CreateRaidSettings = function() end }
assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:SetupOptions()
local settingsOpened = 0
organizer.Open = function() settingsOpened = settingsOpened + 1 end
assert(settingsButtons["Open Toolbar Organizer"])
addon.GlobalsDB.db.global.userToolbar.actions = {}
FoxFrames:SetToolbarEnabled(false)
settingsButtons["Open Toolbar Organizer"].click()
assert(settingsOpened == 1, "settings button must open the organizer even when the toolbar is empty or disabled")
print("Toolbar organizer tests passed")
