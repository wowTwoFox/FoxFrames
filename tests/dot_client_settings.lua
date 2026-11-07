local forever = false
local selected = { name = "Buff", id = 1, group = "primary" }
local buffStyle = "DOT"
FoxFrames = {
    DOTS_GROUP_ORDER = { "primary" },
    DOTS_GROUPS = { primary = "Primary" },
    GetUnassignedDotSpells = function() return {} end,
    GetDotList = function() return { "Buff" } end,
    ResolveTrackedSpell = function() return 1 end,
    GetDotColor = function() return 1, 1, 1 end,
    GetDotStyle = function() return buffStyle end,
    GetDotFlash = function() return true end,
    GetDotCountdownThreshold = function() return 5 end,
    IsDotFlashAvailable = function() return not forever end,
}

local function widget()
    local w = {}
    function w:RegisterEvent() end
    function w:SetScript() end
    function w:SetPoint() end
    function w:SetFrameStrata() end
    function w:SetFrameLevel() end
    function w:GetFrameLevel() return 1 end
    function w:SetClampedToScreen() end
    function w:EnableMouse() end
    function w:SetJustifyH() end
    function w:CreateFontString() return widget() end
    function w:SetShown(value) self.shown = value end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetSize() end
    function w:SetHeight() end
    function w:GetHeight() return 200 end
    function w:GetWidth() return 200 end
    function w:UpdateScrollChildRect() end
    function w:SetTitle() end
    function w:SetPortraitToAsset() end
    function w:SetText() end
    function w:SetAlpha(value) self.alpha = value end
    function w:GetChildren() end
    return w
end

rawset(_G, "CreateFrame", function() return widget() end)
rawset(_G, "C_Spell", { GetSpellTexture = function() return 1 end })
local addon = {
    FormRows = {},
    CollapsibleSection = {},
    BuffTile = { SIZE = 36, DOT_SIZE = 10, DOT_GAP = 1 },
    Panel = {},
    WindowPosition = {},
    DotPreview = {},
    DB = {
        DOT_STYLES = { DOT = "DOT", ICON = "ICON" },
    },
}
assert(loadfile("Settings/DotOrganizer.lua"))("FoxFrames", addon)
local organizer = addon.DotOrganizer
organizer.sections = {}
organizer.Child = widget()
organizer.Scroll = widget()
local noteWidth
organizer.Note = { SetWidth = function(_, width) noteWidth = width end, GetStringHeight = function() return 12 end }
organizer.UpdateDetailsPosition = function() end
organizer.GetSelectedEntry = function() return selected end
local flashUpdates = 0
organizer.Detail = widget()
local detail = organizer.Detail
detail.Subtitle = widget()
detail.ResetGroupSettings = widget()
detail.SpellSettingsHeader = widget()
detail.StyleRow = widget()
detail.ColorRow = widget()
detail.ThresholdRow = widget()
detail.FlashRow = widget()
detail.GroupSectionHeaders = {}
detail.GroupControls = {}
detail.SetColor = function() end
local selectedStyle
detail.SetStyle = function(value) selectedStyle = value end
local thresholdValue
detail.SetThreshold = function(value) thresholdValue = value end
detail.SetFlash = function(value)
    assert(value)
    flashUpdates = flashUpdates + 1
end

organizer:Refresh()
assert(detail.FlashRow.shown and flashUpdates == 1, "Retail must show the flash option")
assert(detail.ThresholdRow.shown and thresholdValue == 5)
assert(detail.StyleRow.shown and selectedStyle == "DOT" and detail.ColorRow.alpha ~= 0.4)
buffStyle = "ICON"
organizer:Refresh()
assert(selectedStyle == "ICON" and detail.ColorRow.alpha == 0.4, "icon style must disable the dot color")
forever = true
organizer:Refresh()
assert(not detail.FlashRow.shown and flashUpdates == 2, "Forever must hide the flash option")
assert(detail.ThresholdRow.shown and thresholdValue == 5, "Forever must show the countdown threshold")
selected = nil
organizer.groupSettingsKey = "primary"
organizer:Refresh()
assert(not detail.FlashRow.shown, "group settings must not show the flash option")
assert(not detail.ThresholdRow.shown)
assert(not detail.StyleRow.shown)
organizer.groupSettingsKey = nil
organizer:Refresh()
assert(not detail.FlashRow.shown, "no selection must not show the flash option")
assert(not detail.ThresholdRow.shown)
assert(not detail.StyleRow.shown)

local offsets = {}
organizer.sections = { { groupKey = "primary" }, { groupKey = "available" } }
organizer.LayoutSection = function(_, section, topOffset)
    offsets[section.groupKey] = topOffset
    return 40
end
organizer:Refresh()
assert(noteWidth == 160 and offsets.primary == 24 and offsets.available == 64,
    "note must occupy the top of the scroll content before all sections")

local callbacks = {}
addon.Panel.Create = function()
    local panel = widget()
    panel.CloseButton = widget()
    panel.Inset = widget()
    return panel, widget()
end
addon.FormRows.CreateHeader = function() return widget() end
addon.FormRows.CreateRow = function(_, _, label, y)
    local column = { label = label }
    return widget(), nil, column, y
end
addon.FormRows.CreateColorSwatch = function() return function() end end
local styleSelect, styleSelected
addon.FormRows.CreateSingleSelectDropdown = function(_, column, options, isSelected, onSelect)
    assert(column.label == "Style" and options.values[1] == "DOT" and options.values[2] == "ICON")
    styleSelect, styleSelected = onSelect, isSelected
    return function() end
end
addon.FormRows.CreateCheckbox = function(_, column, onChange)
    callbacks[column.label] = onChange
    return function() end
end
addon.FormRows.CreateSlider = function(_, column, range, onChange)
    assert(range.min == 0 and range.max == 60 and range.step == 1)
    callbacks[column.label] = onChange
    return function() end
end
organizer.CreateGroupSettingRow = function() return widget() end
organizer.Frame = widget()
local changedName, changedValue
function FoxFrames:SetDotCountdownThreshold(name, value)
    changedName, changedValue = name, value
end
function FoxFrames:SetDotStyle(name, value)
    changedName, changedValue = name, value
end
forever = false
organizer:CreateDetails()
selected = { name = "Other", id = 2, group = "primary" }
organizer.Refresh = function() end
assert(styleSelected("ICON"))
styleSelect("DOT")
assert(changedName == "Other" and changedValue == "DOT", "style must update the selected buff")
assert(not callbacks["Show countdown"], "countdown checkbox must not be created")
callbacks["Countdown threshold"](0)
assert(changedName == "Other" and changedValue == 0, "slider must disable the selected buff")
callbacks["Countdown threshold"](30)
assert(changedName == "Other" and changedValue == 30, "slider must update the selected buff")
selected = nil
styleSelect("DOT")
callbacks["Countdown threshold"](10)
assert(changedName == "Other" and changedValue == 30, "no selection must not update a buff")
print("Dot client settings tests passed")
