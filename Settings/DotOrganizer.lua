-- Spell assignment organizer and its group display controls.
local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local FormRows = assert(addon.FormRows, "FoxFrames: FormRows missing (load order issue)")
local CollapsibleSection = assert(addon.CollapsibleSection, "FoxFrames: CollapsibleSection missing (load order issue)")
local BuffTile = assert(addon.BuffTile, "FoxFrames: BuffTile missing (load order issue)")
local Panel = assert(addon.Panel, "FoxFrames: Panel missing (load order issue)")
local WindowPosition = assert(addon.WindowPosition, "FoxFrames: WindowPosition missing (load order issue)")
local DotPreview = assert(addon.DotPreview, "FoxFrames: DotPreview missing (load order issue)")
local Organizer = {}
addon.DotOrganizer = Organizer

-- Same size and position as Blizzard's CooldownViewerSettings frame.
local WINDOW_WIDTH = 399
local WINDOW_HEIGHT = 609
local DEFAULT_WINDOW_X = 16
local DEFAULT_WINDOW_Y = -116
local DETAIL_WIDTH = 360
local DETAIL_SPELL_HEIGHT = 238
local DETAIL_SPELL_HEIGHT_NO_FLASH = 204
local DETAIL_GROUP_HEIGHT = 500
local DETAIL_GAP = 18
local PREVIEW_TOP_OFFSET = 4
local ICON_SIZE = BuffTile.SIZE
local ICON_GAP = 8
local DOT_SIZE = BuffTile.DOT_SIZE
local DOT_GAP = BuffTile.DOT_GAP
local AVAILABLE_NOTE_GAP = 6
local activeDrag

local function StyleSpellDot(tile, name)
    BuffTile:SetDotColor(tile, FF:GetDotColor(name))
end

local function RemoveFromList(group, name)
    local names = FF:GetDotList(group)
    for index, existing in ipairs(names) do
        if existing == name then
            table.remove(names, index)
            break
        end
    end
    FF:SetDotList(group, names)
end

local function MoveToGroup(name, oldGroup, newGroup, insertIndex)
    if oldGroup == newGroup then
        if not newGroup then
            return
        end
        local names = FF:GetDotList(newGroup)
        local oldIndex
        for index, existing in ipairs(names) do
            if existing == name then
                oldIndex = index
                table.remove(names, index)
                break
            end
        end
        if not oldIndex then
            return
        end
        insertIndex = insertIndex or (#names + 1)
        if oldIndex < insertIndex then
            insertIndex = insertIndex - 1
        end
        table.insert(names, math.max(1, math.min(insertIndex, #names + 1)), name)
        FF:SetDotList(newGroup, names)
        return
    end

    if oldGroup then
        RemoveFromList(oldGroup, name)
    end
    if newGroup then
        local names = FF:GetDotList(newGroup)
        table.insert(names, math.max(1, math.min(insertIndex or (#names + 1), #names + 1)), name)
        FF:SetDotList(newGroup, names)
    end
end

local function GetDropIndex(section, cursorX, cursorY, count)
    local content = section.Content
    local left, top = content:GetLeft(), content:GetTop()
    -- Collapsed sections and drops on the header append to the end.
    if not section.expanded or not left or not top or cursorY > top then
        return count + 1
    end

    local step = ICON_SIZE + ICON_GAP
    local columns = math.max(1, math.floor((content:GetWidth() + ICON_GAP) / step))
    local relativeX = math.max(0, cursorX - left)
    local noteOffset = section.NoteOffset or 0
    local relativeY = math.max(0, top - cursorY - noteOffset)
    local row = math.floor(relativeY / step)
    local column = math.floor(relativeX / step)
    local index = row * columns + column + 1
    if relativeX % step >= ICON_SIZE / 2 then
        index = index + 1
    end
    return math.max(1, math.min(index, count + 1))
end

local function GetUICursorPosition()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

local function FindSectionAt(cursorX, cursorY)
    for _, target in ipairs(Organizer.sections) do
        local left, bottom = target.Frame:GetLeft(), target.Frame:GetBottom()
        local right, top = target.Frame:GetRight(), target.Frame:GetTop()
        if left and bottom and right and top
            and cursorX >= left and cursorX <= right
            and cursorY >= bottom and cursorY <= top then
            return target
        end
    end
end

-- Shows the insertion marker in the gap where a dragged spell would land, or hides it.
function Organizer:UpdateDropMarker()
    local marker = self.DropMarker
    local target
    if activeDrag then
        local cursorX, cursorY = GetUICursorPosition()
        target = FindSectionAt(cursorX, cursorY)
        if target and target.groupKey ~= "available" and target.expanded then
            local count = #FF:GetDotList(target.groupKey)
            local index = GetDropIndex(target, cursorX, cursorY, count)
            local step = ICON_SIZE + ICON_GAP
            local columns = math.max(1, math.floor((target.Content:GetWidth() + ICON_GAP) / step))
            local column = (index - 1) % columns
            local row = math.floor((index - 1) / columns)
            marker:ClearAllPoints()
            marker:SetPoint("CENTER", target.Content, "TOPLEFT",
                column * step - ICON_GAP / 2, -row * step - ICON_SIZE / 2)
            marker:Show()
            return
        end
    end
    marker:Hide()
end

local function RefreshSettingsLayout()
    if addon.SettingsCommon then
        addon.SettingsCommon:RefreshSettingsLayout()
    end
end

local GROUP_SETTING_CHOICES = {
    anchorTarget = {
        values = { "FRAME", "HEALTHBAR" },
        labels = { FRAME = "Unit Frame", HEALTHBAR = "Health Bar" },
    },
    position = {
        values = { "INSIDE_TOP", "INSIDE_CENTER", "INSIDE_BOTTOM", "OUTSIDE_START", "OUTSIDE_END" },
        labels = {
            INSIDE_TOP = "Inside: Top",
            INSIDE_CENTER = "Inside: Center",
            INSIDE_BOTTOM = "Inside: Bottom",
            OUTSIDE_START = "Outside: Before",
            OUTSIDE_END = "Outside: After",
        },
    },
    align = {
        values = { "START", "CENTER", "END" },
        labels = { START = "Start", CENTER = "Middle", END = "End" },
    },
    direction = {
        values = { "AUTO", "RIGHT", "LEFT", "DOWN", "UP" },
        labels = { AUTO = "Auto", RIGHT = "Right", LEFT = "Left", DOWN = "Down", UP = "Up" },
    },
}

local DOT_STYLE_CHOICES = {
    values = { "DOT", "ICON" },
    labels = { DOT = "Colored Dot", ICON = "Spell Icon" },
}

local SETTING_DESCRIPTIONS = {
    anchorTarget = "What the dots attach to: the whole unit frame or just its health bar. Unavailable for Outside positions, which always use the unit frame.",
    position = "Where the dots sit relative to the frame. Outside positions go beside the frame, or above and below it when frames sit side by side.",
    positionOffset = "Moves the dots toward or away from the anchor edge, in pixels.",
    align = "Which part of the chosen edge the dots start from: start, middle or end.",
    alignOffset = "Shifts the dots along the edge from their alignment point, in pixels.",
    direction = "The way additional dots grow from the first. Auto grows horizontally, away from the anchored side.",
    spacing = "The gap between dots, in pixels.",
    size = "The width and height of each dot, in pixels.",
}

local GROUP_SETTING_NUMBERS = {
    positionOffset = { min = -40, max = 40, step = 1, suffix = "px" },
    alignOffset = { min = -40, max = 40, step = 1, suffix = "px" },
    spacing = { min = 0, max = 10, step = 1, suffix = "px" },
    size = { min = 4, max = 24, step = 1, suffix = "px" },
}

local function GroupSettingPath(group, key)
    if key == "anchorTarget" or key == "position" or key == "positionOffset" or key == "align"
        or key == "alignOffset" then
        return "profile.dots." .. group .. ".frame." .. key
    end
    return "profile.dots." .. group .. "." .. key
end

local function GetGroupSetting(group, key)
    local path = GroupSettingPath(group, key)
    local storage = addon.DB.storage
    local value = storage and storage:GetValueAtPath(path)
    if value ~= nil then
        return value
    end
    return storage and storage:GetDefaultAtPath(path)
end

local function SetGroupSetting(group, key, value)
    local storage = addon.DB.storage
    if storage and storage:SetValue(GroupSettingPath(group, key), value) then
        FF:RebuildDots()
        Organizer:Refresh()
    end
end

local function IsOutsidePosition(group)
    local position = GetGroupSetting(group, "position")
    return position == "OUTSIDE_START" or position == "OUTSIDE_END"
end

local function SetControlsEnabled(row, enabled)
    row:SetAlpha(enabled and 1 or 0.4)
    for _, column in ipairs({ row:GetChildren() }) do
        for _, control in ipairs({ column:GetChildren() }) do
            control:SetEnabled(enabled)
        end
    end
end

function Organizer:CreateGroupSettingRow(parent, label, y, key, indent)
    local row, _, column = FormRows:CreateRow(parent, label, y, indent, nil, SETTING_DESCRIPTIONS[key])
    local function Current()
        local group = self.groupSettingsKey
        if group and key == "anchorTarget" and IsOutsidePosition(group) then
            return "FRAME"
        end
        return group and GetGroupSetting(group, key)
    end

    local choice = GROUP_SETTING_CHOICES[key]
    local setValue
    if choice then
        setValue = FormRows:CreateSingleSelectDropdown(column, choice, function(value)
            return Current() == value
        end, function(value)
            SetGroupSetting(self.groupSettingsKey, key, value)
        end)
    else
        setValue = FormRows:CreateSlider(column, GROUP_SETTING_NUMBERS[key], function(value)
            if self.groupSettingsKey and value ~= Current() then
                SetGroupSetting(self.groupSettingsKey, key, value)
            end
        end)
    end
    row.Update = function()
        setValue(Current())
        if key == "anchorTarget" then
            local group = self.groupSettingsKey
            SetControlsEnabled(row, not (group and IsOutsidePosition(group)))
        end
    end
    return row
end

local function PickColor(name, onChanged)
    local r, g, b = FF:GetDotColor(name)
    ColorPickerFrame:SetupColorPickerAndShow({
        r = r,
        g = g,
        b = b,
        hasOpacity = false,
        swatchFunc = function()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            FF:SetDotColor(name, nr, ng, nb)
            onChanged()
        end,
        cancelFunc = function(previous)
            FF:SetDotColor(name, previous.r, previous.g, previous.b)
            onChanged()
        end,
    })
end

function Organizer:GetSelectedEntry()
    if not self.selectedName then
        return nil
    end
    for _, group in ipairs(FF.DOTS_GROUP_ORDER) do
        local names = FF:GetDotList(group)
        for _, name in ipairs(names) do
            if name == self.selectedName then
                return { name = name, group = group }
            end
        end
    end
    for _, spell in ipairs(self.availableSpells or {}) do
        if spell.name == self.selectedName then
            return spell
        end
    end
end

function Organizer:SetSelectedSpell(name)
    self.selectedName = name
    self.groupSettingsKey = nil
    CooldownViewerDraggedItem_Clear()
end

function Organizer:CreateSpellButton(section)
    local button = BuffTile:Create(section.Content)
    button:SetScript("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == "LeftButton" and upInside and button.spell then
            if button.dragging then
                button.dragging = false
                return
            end
            if Organizer.selectedName == button.spell.name then
                Organizer:SetSelectedSpell(nil)
            else
                Organizer:SetSelectedSpell(button.spell.name)
            end
            Organizer:Refresh()
        end
    end)
    button:SetScript("OnEnter", function()
        if button.spell then
            button.Highlight:Show()
            BuffTile:SetSelected(button, button.spell.name == Organizer.selectedName)
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            local spellID = button.spell.id or FF:ResolveTrackedSpell(button.spell.name)
            if spellID and GameTooltip.SetSpellByID then
                GameTooltip:SetSpellByID(spellID)
            else
                GameTooltip:SetText(button.spell.name, 1, 1, 1)
            end
            if button.spell.class then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(button.spell.class, 0.8, 0.8, 0.8)
            end
            if spellID then
                GameTooltip:AddLine("Spell ID: " .. spellID, 0.5, 0.5, 0.5)
            end
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function()
        button.Highlight:Hide()
        GameTooltip:Hide()
    end)

    button:SetScript("OnDragStart", function()
        if not button.spell then
            return
        end
        button.dragging = true
        activeDrag = {
            name = button.spell.name,
            id = button.spell.id,
            source = section.groupKey or "available",
            button = button,
        }
        Organizer:Refresh()
        CooldownViewerDraggedItem_Pickup(C_Spell.GetSpellTexture(button.spell.id) or 134400)
    end)
    button:SetScript("OnDragStop", function()
        if not activeDrag or activeDrag.source ~= (section.groupKey or "available") then
            return
        end
        local drag = activeDrag
        activeDrag = nil
        CooldownViewerDraggedItem_Clear()

        local cursorX, cursorY = GetUICursorPosition()
        local target = FindSectionAt(cursorX, cursorY)
        if target then
            local destinationGroup = target.groupKey ~= "available" and target.groupKey or nil
            local destinationCount = destinationGroup and #FF:GetDotList(destinationGroup) or 0
            local insertIndex = destinationGroup
                and GetDropIndex(target, cursorX, cursorY, destinationCount)
                or nil
            MoveToGroup(drag.name, drag.source == "available" and nil or drag.source,
                destinationGroup, insertIndex)
            RefreshSettingsLayout()
        end
        Organizer:Refresh()
    end)
    return button
end

function Organizer:CreateSection(title, groupKey)
    local section = CollapsibleSection:Create(self.Child, title, function()
        self:Refresh()
    end)
    section.groupKey = groupKey
    section.buttons = {}

    if groupKey ~= "available" then
        section.SettingsButton = CreateFrame("Button", nil, section.Header)
        section.SettingsButton:SetSize(20, 20)
        section.SettingsButton:SetPoint("RIGHT", section.Header, "RIGHT", -30, 0)
        if section.SettingsButton.SetPropagateMouseClicks then
            section.SettingsButton:SetPropagateMouseClicks(false)
        end
        section.SettingsButton:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
        section.SettingsButton:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        section.SettingsButton:SetScript("OnClick", function()
            self.selectedName = nil
            if self.groupSettingsKey == groupKey then
                self.groupSettingsKey = nil
            else
                self.groupSettingsKey = groupKey
            end
            self:Refresh()
        end)
        section.SettingsButton:SetScript("OnEnter", function(button)
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetText("Configure " .. title .. " display settings")
            GameTooltip:Show()
        end)
        section.SettingsButton:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end
    if groupKey == "available" then
        section.Note = section.Content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        section.Note:SetPoint("TOPLEFT", section.Content, "TOPLEFT", 0, 0)
        section.Note:SetJustifyH("LEFT")
        section.Note:SetText("Drag a buff into a group to track it. Buffs appear here once they've been seen in game, and only buffs Blizzard's raid frames show can be tracked.")
    end
    self.sections[#self.sections + 1] = section
    return section
end

function Organizer:LayoutSection(section, topOffset, width, items)
    local columns = math.max(1, math.floor(
        (CollapsibleSection.GetContentWidth(width) + ICON_GAP) / (ICON_SIZE + ICON_GAP)))
    local rows = math.ceil(#items / columns)
    local noteOffset = 0
    if section.Note then
        section.Note:SetWidth(CollapsibleSection.GetContentWidth(width))
        noteOffset = math.ceil(section.Note:GetStringHeight()) + AVAILABLE_NOTE_GAP
    end
    section.NoteOffset = noteOffset
    local contentHeight = 0
    if section.expanded then
        contentHeight = noteOffset
        if rows > 0 then
            contentHeight = contentHeight + rows * ICON_SIZE
                + (rows - 1) * ICON_GAP + DOT_SIZE + DOT_GAP
        end
    end
    local height = section:Layout(self.Child, topOffset, width, contentHeight)
    section:SetTitle(section.title .. " (" .. #items .. ")")
    if section.SettingsButton then
        local icon = section.SettingsButton:GetNormalTexture()
        if icon then
            local active = self.groupSettingsKey == section.groupKey
            icon:SetVertexColor(active and 0.5 or 1, active and 0.5 or 1, active and 0.5 or 1)
        end
    end

    if section.expanded then
        for index, spell in ipairs(items) do
            local button = section.buttons[index]
            if not button then
                button = self:CreateSpellButton(section)
                section.buttons[index] = button
            end
            local column = (index - 1) % columns
            local row = math.floor((index - 1) / columns)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", section.Content, "TOPLEFT",
                column * (ICON_SIZE + ICON_GAP),
                -noteOffset - row * (ICON_SIZE + ICON_GAP))
            button.spell = spell
            button.Icon:SetTexture(C_Spell.GetSpellTexture(spell.id) or 134400)
            button.Icon:SetDesaturated(activeDrag ~= nil and spell.name == activeDrag.name)
            StyleSpellDot(button, spell.name)
            button.Highlight:SetShown(button:IsMouseOver())
            BuffTile:SetSelected(button, spell.name == self.selectedName)
            button:Show()
        end
    end
    for index = #items + 1, #section.buttons do
        section.buttons[index].spell = nil
        section.buttons[index]:Hide()
    end
    return height
end

function Organizer:CreateDetails()
    local detail, toolbar = Panel:Create(self.Frame, "Buff Settings", "Interface\\Icons\\Spell_Holy_Renew")
    detail:SetSize(DETAIL_WIDTH, DETAIL_SPELL_HEIGHT)
    detail:SetPoint("TOPLEFT", self.Frame, "TOPRIGHT", -8, -54)
    detail:SetFrameStrata("DIALOG")
    detail:SetFrameLevel(self.Frame:GetFrameLevel() + 5)
    detail:SetClampedToScreen(true)
    detail:Hide()
    self.Detail = detail

    detail.CloseButton:SetScript("OnClick", function()
        self:SetSelectedSpell(nil)
        self:Refresh()
    end)

    detail.SubToolbar = toolbar

    detail.Subtitle = detail.SubToolbar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detail.Subtitle:SetPoint("LEFT", detail.SubToolbar, "LEFT")
    detail.Subtitle:SetPoint("RIGHT", detail.SubToolbar, "RIGHT", -88, 0)
    detail.Subtitle:SetJustifyH("LEFT")

    detail.SpellSettingsHeader = FormRows:CreateHeader(detail.Inset, "Appearance", 16)

    detail.ResetGroupSettings = CreateFrame("Button", nil, detail.SubToolbar, "UIPanelButtonTemplate")
    detail.ResetGroupSettings:SetSize(76, 22)
    detail.ResetGroupSettings:SetPoint("RIGHT", detail.SubToolbar, "RIGHT")
    detail.ResetGroupSettings:SetText("Reset")
    detail.ResetGroupSettings:SetScript("OnClick", function()
        local groupKey = self.groupSettingsKey
        if groupKey and addon.DB:ResetDotGroupSettings(groupKey) then
            FF:RebuildDots()
            self:Refresh()
        end
    end)

    local _, styleColumn, colorColumn, thresholdColumn, flashColumn
    detail.StyleRow, _, styleColumn = FormRows:CreateRow(detail.Inset, "Style", 36, 8, 150,
        "Show this buff as a colored dot or its spell icon.")
    detail.SetStyle = FormRows:CreateSingleSelectDropdown(styleColumn, DOT_STYLE_CHOICES, function(value)
        local entry = self:GetSelectedEntry()
        return entry and FF:GetDotStyle(entry.name) == value
    end, function(value)
        local entry = self:GetSelectedEntry()
        if entry and FF:GetDotStyle(entry.name) ~= value then
            FF:SetDotStyle(entry.name, value)
            self:Refresh()
        end
    end)

    detail.ColorRow, _, colorColumn = FormRows:CreateRow(detail.Inset, "Color", 70, 8, 150,
        "The color of this buff's dot. Unavailable when this buff uses the Spell Icon style.")
    detail.SetColor = FormRows:CreateColorSwatch(colorColumn, function()
        local entry = self:GetSelectedEntry()
        if entry then
            PickColor(entry.name, function()
                self:Refresh()
            end)
        end
    end)

    detail.ThresholdRow, _, thresholdColumn = FormRows:CreateRow(detail.Inset, "Countdown threshold", 104, 8, 150,
        "Show the countdown below this many seconds remaining. Set to 0 to never show it.")
    detail.SetThreshold = FormRows:CreateSlider(thresholdColumn, { min = 0, max = 60, step = 1, suffix = "s" },
        function(value)
            local entry = self:GetSelectedEntry()
            if entry and value ~= FF:GetDotCountdownThreshold(entry.name) then
                FF:SetDotCountdownThreshold(entry.name, value)
            end
        end)

    detail.FlashRow, _, flashColumn = FormRows:CreateRow(detail.Inset, "Flash when expiring", 138, 8, 150,
        "Flash when Blizzard marks the buff as being in its pandemic refresh window, if supported for that aura.")
    detail.SetFlash = FormRows:CreateCheckbox(flashColumn, function(checked)
        local entry = self:GetSelectedEntry()
        if entry then
            FF:SetDotFlash(entry.name, checked)
        end
    end)

    detail.GroupControls = {}
    detail.GroupSectionHeaders = {}
    local groupSettingSections = {
        {
            title = "Placement",
            y = 16,
            rows = {
                { "Position", "position" },
                { "Anchor To", "anchorTarget" },
                { "Position Offset", "positionOffset" },
                { "Align", "align" },
                { "Alignment Offset", "alignOffset" },
            },
        },
        {
            title = "Arrangement",
            y = 214,
            rows = {
                { "Direction", "direction" },
                { "Spacing", "spacing" },
            },
        },
        {
            title = "Appearance",
            y = 310,
            rows = {
                { "Size", "size" },
            },
        },
    }
    for sectionIndex, section in ipairs(groupSettingSections) do
        local header = FormRows:CreateHeader(detail.Inset, section.title, section.y)
        detail.GroupSectionHeaders[sectionIndex] = header
        for rowIndex, setting in ipairs(section.rows) do
            local y = section.y + 20 + (rowIndex - 1) * 34
            detail.GroupControls[#detail.GroupControls + 1] = self:CreateGroupSettingRow(
                detail.Inset, setting[1], y, setting[2], 8)
        end
    end

    detail:EnableMouse(true)

end

function Organizer:UpdateDetailsPosition()
    if not self.Detail then
        return
    end

    local leftSpace = self.Frame:GetLeft()
    local rightSpace = UIParent:GetWidth() - self.Frame:GetRight()
    if not leftSpace or not rightSpace then
        return
    end

    -- The preview takes the top of the side column and the details sit under it.
    local onRight = rightSpace >= leftSpace
    local point, relativePoint, x = "TOPRIGHT", "TOPLEFT", -DETAIL_GAP
    if onRight then
        point, relativePoint, x = "TOPLEFT", "TOPRIGHT", DETAIL_GAP
    end
    local previewHeight = self.Preview and self.Preview:GetHeight() or 0
    if self.Preview then
        self.Preview:ClearAllPoints()
        self.Preview:SetPoint(point, self.Frame, relativePoint, x, -PREVIEW_TOP_OFFSET)
    end
    self.Detail:ClearAllPoints()
    local top = PREVIEW_TOP_OFFSET + previewHeight + DETAIL_GAP
    self.Detail:SetPoint(point, self.Frame, relativePoint, x, -top)
    if self.groupSettingsKey then
        -- Category settings run down to the bottom edge of the organizer.
        self.Detail:SetHeight(math.max(1, self.Frame:GetHeight() - top))
    end
end

function Organizer:Refresh()
    if not self.sections then
        return
    end
    local available = FF:GetUnassignedDotSpells()
    self.availableSpells = available
    local sectionItems = {}
    for _, group in ipairs(FF.DOTS_GROUP_ORDER) do
        sectionItems[group] = {}
        for _, name in ipairs(FF:GetDotList(group)) do
            sectionItems[group][#sectionItems[group] + 1] = {
                name = name,
                id = FF:ResolveTrackedSpell(name),
            }
        end
    end
    sectionItems.available = available

    local width = self.Child:GetWidth()
    local topOffset = 0
    for _, section in ipairs(self.sections) do
        local height = self:LayoutSection(section, topOffset, width, sectionItems[section.groupKey])
        topOffset = topOffset + height
    end
    self.Child:SetHeight(math.max(self.Scroll:GetHeight(), topOffset))
    self.Scroll:UpdateScrollChildRect()

    local detail = self.Detail
    local selected = self:GetSelectedEntry()
    local groupKey = self.groupSettingsKey
    detail:SetShown(selected ~= nil or groupKey ~= nil)
    if groupKey then
        detail:SetSize(DETAIL_WIDTH, DETAIL_GROUP_HEIGHT)
        self:UpdateDetailsPosition()
        detail:SetTitle(FF.DOTS_GROUPS[groupKey] .. " Settings")
        detail:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Gear_01")
        detail.Subtitle:SetText("Display settings")
        detail.Subtitle:Show()
        detail.ResetGroupSettings:Show()
        detail.SpellSettingsHeader:Hide()
        detail.StyleRow:Hide()
        detail.ColorRow:Hide()
        detail.ThresholdRow:Hide()
        detail.FlashRow:Hide()
        for _, header in ipairs(detail.GroupSectionHeaders) do
            header:Show()
        end
        for _, row in ipairs(detail.GroupControls) do
            row:Show()
            row.Update()
        end
    elseif selected then
        detail:SetSize(DETAIL_WIDTH, FF:IsDotFlashAvailable() and DETAIL_SPELL_HEIGHT or DETAIL_SPELL_HEIGHT_NO_FLASH)
        self:UpdateDetailsPosition()
        local spellID = selected.id or FF:ResolveTrackedSpell(selected.name)
        local spellIcon = (spellID and C_Spell.GetSpellTexture(spellID)) or 134400
        detail:SetTitle(selected.name)
        detail:SetPortraitToAsset(spellIcon)
        detail.Subtitle:SetText("Spell ID: " .. tostring(spellID or "Unknown"))
        detail.Subtitle:Show()
        detail.ResetGroupSettings:Hide()
        detail.SpellSettingsHeader:Show()
        detail.StyleRow:Show()
        detail.ColorRow:Show()
        detail.ThresholdRow:Show()
        detail.FlashRow:SetShown(FF:IsDotFlashAvailable())
        for _, header in ipairs(detail.GroupSectionHeaders) do
            header:Hide()
        end
        detail.SetColor(FF:GetDotColor(selected.name))
        local style = FF:GetDotStyle(selected.name)
        detail.SetStyle(style)
        detail.SetThreshold(FF:GetDotCountdownThreshold(selected.name))
        if FF:IsDotFlashAvailable() then
            detail.SetFlash(FF:GetDotFlash(selected.name))
        end
        SetControlsEnabled(detail.ColorRow, style ~= addon.DB.DOT_STYLES.ICON)
        for _, row in ipairs(detail.GroupControls) do
            row:Hide()
        end
    else
        detail.ResetGroupSettings:Hide()
        detail.Subtitle:Hide()
        detail.SpellSettingsHeader:Hide()
        detail.StyleRow:Hide()
        detail.ColorRow:Hide()
        detail.ThresholdRow:Hide()
        detail.FlashRow:Hide()
        for _, header in ipairs(detail.GroupSectionHeaders) do
            header:Hide()
        end
        for _, row in ipairs(detail.GroupControls) do
            row:Hide()
        end
    end
end

local function ClearActiveDrag()
    if activeDrag then
        activeDrag.button.Icon:SetDesaturated(activeDrag.name == Organizer.selectedName)
        activeDrag.button.dragging = false
        activeDrag = nil
    end
    CooldownViewerDraggedItem_Clear()
end

function Organizer:CreateWindow()
    local frame, toolbar = Panel:Create(UIParent, "Dot Buff Organizer", addon.BUFF_ORGANIZER_ICON)
    frame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    WindowPosition:Attach(frame, frame.TitleContainer, "dotOrganizer", DEFAULT_WINDOW_X, DEFAULT_WINDOW_Y,
        function()
            self:UpdateDetailsPosition()
        end)
    self.Frame = frame

    local onFrames = CreateFrame("CheckButton", nil, toolbar, "UICheckButtonTemplate")
    onFrames:SetSize(24, 24)
    onFrames:SetPoint("LEFT", toolbar, "LEFT")
    onFrames.text:SetText("Preview on frames")
    onFrames.text:ClearAllPoints()
    onFrames.text:SetPoint("LEFT", onFrames, "RIGHT", 2, 0)
    onFrames:SetHitRectInsets(0, -110, 0, 0)
    onFrames:SetScript("OnClick", function(button)
        DotPreview:SetOnFrames(button:GetChecked())
    end)
    self.PreviewOnFrames = onFrames

    local reset = CreateFrame("Button", nil, toolbar, "UIPanelButtonTemplate")
    reset:SetSize(76, 22)
    reset:SetPoint("RIGHT", toolbar, "RIGHT")
    reset:SetText("Reset")
    reset:SetScript("OnClick", function()
        FF:ResetDots()
        self.selectedName = nil
        self.groupSettingsKey = nil
        self:Refresh()
    end)

    self.Scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    self.Scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -72)
    self.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 8)
    self.Child = CreateFrame("Frame", nil, self.Scroll)
    self.Child:SetSize(math.max(1, self.Scroll:GetWidth()), math.max(1, self.Scroll:GetHeight()))
    self.Scroll:SetScrollChild(self.Child)

    -- Same marker Blizzard's Cooldown Manager shows between icons while reordering.
    self.DropMarker = CreateFrame("Frame", nil, self.Child)
    self.DropMarker:SetSize(ICON_GAP, ICON_SIZE + 14)
    self.DropMarker:SetFrameLevel(self.Child:GetFrameLevel() + 20)
    self.DropMarker.Texture = self.DropMarker:CreateTexture(nil, "ARTWORK")
    self.DropMarker.Texture:SetAtlas("CDM-vertical", true)
    self.DropMarker.Texture:SetPoint("CENTER")
    self.DropMarker.Texture:SetBlendMode("ADD")
    self.DropMarker:Hide()

    self.sections = {}
    self.groupSections = {}
    for _, groupKey in ipairs(FF.DOTS_GROUP_ORDER) do
        self.groupSections[groupKey] = self:CreateSection(FF.DOTS_GROUPS[groupKey], groupKey)
    end
    self.availableSection = self:CreateSection("Available Buffs", "available")
    self:CreateDetails()

    self.Preview = DotPreview:Create(frame)
    self.Preview:SetWidth(DETAIL_WIDTH)
    self:UpdateDetailsPosition()

    self.Scroll:SetScript("OnSizeChanged", function(scroll, width)
        self.Child:SetWidth(math.max(1, width))
        self:Refresh()
    end)
    frame:SetScript("OnUpdate", function()
        if activeDrag or self.DropMarker:IsShown() then
            self:UpdateDropMarker()
        end
    end)
    frame:SetScript("OnHide", function()
        ClearActiveDrag()
        self:SetSelectedSpell(nil)
        self:ClearPreviewOnFrames()
    end)
end

function Organizer:ClearPreviewOnFrames()
    if self.PreviewOnFrames and self.PreviewOnFrames:GetChecked() then
        self.PreviewOnFrames:SetChecked(false)
        DotPreview:SetOnFrames(false)
    end
end

function Organizer:Open()
    if not self.Frame then
        self:CreateWindow()
    end
    self:Refresh()
    self.Frame:Show()
    if self.selectedName then
        self:SetSelectedSpell(self.selectedName)
    end
    self:UpdateDetailsPosition()
end

function Organizer:RefreshIfOpen()
    if self.Frame and self.Frame:IsShown() then
        self:Refresh()
    end
end

local specWatcher = CreateFrame("Frame")
specWatcher:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
specWatcher:RegisterEvent("PLAYER_TALENT_UPDATE")
specWatcher:SetScript("OnEvent", function()
    Organizer:RefreshIfOpen()
end)

local combatWatcher = CreateFrame("Frame")
combatWatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
combatWatcher:SetScript("OnEvent", function()
    Organizer:ClearPreviewOnFrames()
end)

local auraWatcher = CreateFrame("Frame")
local pendingAuraUnits = {}
auraWatcher:RegisterEvent("UNIT_AURA")
auraWatcher:SetScript("OnEvent", function(_, _, unit)
    if type(unit) ~= "string" or pendingAuraUnits[unit]
        or (unit ~= "player" and not unit:find("^party%d") and not unit:find("^raid%d")) then
        return
    end
    pendingAuraUnits[unit] = true
    C_Timer.After(1.1, function()
        pendingAuraUnits[unit] = nil
        Organizer:RefreshIfOpen()
    end)
end)
