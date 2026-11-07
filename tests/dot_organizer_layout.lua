local lists = { primary = { "A", "B", "C", "D" } }
FoxFrames = {
    GetDotList = function(_, group) return lists[group] or {} end,
    SetDotList = function(_, group, names) lists[group] = names end,
    GetDotColor = function() return 1, 1, 1 end,
}

local function widget()
    local w = { scripts = {} }
    function w:RegisterEvent() end
    function w:SetScript(name, callback) self.scripts[name] = callback end
    function w:ClearAllPoints() end
    function w:SetPoint(...) self.point = { ... } end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(value) self.shown = value end
    function w:IsMouseOver() return false end
    function w:GetLeft() return 0 end
    function w:GetRight() return 100 end
    function w:GetTop() return 100 end
    function w:GetBottom() return -200 end
    function w:GetWidth() return 80 end
    return w
end

rawset(_G, "CreateFrame", function() return widget() end)
rawset(_G, "C_Spell", { GetSpellTexture = function(id) return id end })
rawset(_G, "CooldownViewerDraggedItem_Pickup", function() end)
rawset(_G, "CooldownViewerDraggedItem_Clear", function() end)
local cursorX, cursorY = 0, 0
rawset(_G, "GetCursorPosition", function() return cursorX, cursorY end)
rawset(_G, "UIParent", { GetEffectiveScale = function() return 1 end })

local addon = {
    FormRows = {},
    CollapsibleSection = { GetContentWidth = function() return 80 end },
    BuffTile = { SIZE = 36, DOT_SIZE = 8, DOT_GAP = 2 },
    Panel = {},
    WindowPosition = {},
    DotPreview = {},
}
function addon.BuffTile:Create()
    local tile = widget()
    tile.Icon = { SetTexture = function() end, SetDesaturated = function() end }
    tile.Highlight = widget()
    return tile
end
function addon.BuffTile:SetDotColor() end
function addon.BuffTile:SetSelected() end

assert(loadfile("Settings/DotOrganizer.lua"))("FoxFrames", addon)
local organizer = addon.DotOrganizer
organizer.Child = widget()
organizer.Refresh = function() end
organizer.DropMarker = widget()
local section = { expanded = true, title = "Primary", groupKey = "primary", buttons = {},
    Frame = widget(), Content = widget() }
function section:Layout(_, _, _, height) self.contentHeight = height; return height end
function section:SetTitle() end
organizer.sections = { section }

local items = {
    { name = "A", id = 1 }, { name = "B", id = 2 },
    { name = "C", id = 3 }, { name = "D", id = 4 },
    { name = "E", id = 5 },
}
organizer:LayoutSection(section, 0, 80, { items[1], items[2] })
assert(section.contentHeight == 46, "single-row height must stay unchanged")
assert(section.buttons[1].point[5] == 0 and section.buttons[2].point[4] == 44)
organizer:LayoutSection(section, 0, 80, items)
assert(section.contentHeight == 46 + 2 * 54, "height must reserve space for each row's dots")
assert(section.buttons[3].point[5] == -54 and section.buttons[5].point[5] == -108)
assert(54 - (36 + 2 + 8 + 1) >= 1, "dot border must not overlap the next icon")

section.buttons[1].scripts.OnDragStart()
cursorX, cursorY = 5, 100 - 54 - 5
organizer:UpdateDropMarker()
assert(organizer.DropMarker.shown and organizer.DropMarker.point[5] == -54 - 18,
    "drop marker must align with the second row")
section.buttons[1].scripts.OnDragStop()
assert(table.concat(lists.primary, ",") == "B,A,C,D", "drag insertion must use the new row pitch")

print("Dot organizer layout tests passed")
