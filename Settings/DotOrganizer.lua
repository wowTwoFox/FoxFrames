-- Spell assignment organizer and its group display controls.
local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Organizer = {}
addon.DotOrganizer = Organizer

-- Same size and position as Blizzard's CooldownViewerSettings frame.
local WINDOW_WIDTH = 399
local WINDOW_HEIGHT = 609
local DEFAULT_WINDOW_X = 16
local DEFAULT_WINDOW_Y = -116
local DETAIL_WIDTH = 360
local DETAIL_SPELL_HEIGHT = 230
local DETAIL_GROUP_HEIGHT = 500
local DETAIL_GAP = 18
local SECTION_HEADER_HEIGHT = 26
local SECTION_PADDING = 12
local SECTION_VERTICAL_PADDING = SECTION_PADDING / 2
local HEADER_INSET = 8
local ICON_SIZE = 38
local ICON_GAP = 8
local DOT_SIZE = 8
local DOT_GAP = 2
local AVAILABLE_NOTE_GAP = 6
local activeDrag

local function CreateSpellDot(parent)
    local dot = CreateFrame("Frame", nil, parent)
    dot:SetSize(DOT_SIZE, DOT_SIZE)
    dot:SetPoint("TOP", parent, "BOTTOM", 0, -DOT_GAP)
    dot.Indicator = addon.DotIndicator:Create(dot, DOT_SIZE)
    return dot
end

local function StyleSpellDot(dot, name)
    local r, g, b = FF:GetDotColor(name)
    addon.DotIndicator:SetColor(dot.Indicator, r, g, b)
end

local function CreateSpellTile(parent)
    local button = CreateFrame("Frame", nil, parent, "CooldownViewerSettingsItemTemplate")
    button:SetSize(ICON_SIZE, ICON_SIZE)
    button.SelectionGlow = button:CreateTexture(nil, "OVERLAY", nil, 7)
    button.HasSelectionGlow = pcall(button.SelectionGlow.SetAtlas, button.SelectionGlow,
        "UI-HUD-ActionBar-Proc-Loop-Flipbook")
    if button.HasSelectionGlow then
        button.SelectionGlow:SetPoint("CENTER", button.Icon, "CENTER")
        button.SelectionGlow:SetSize(ICON_SIZE * 1.5, ICON_SIZE * 1.5)
        button.SelectionGlow:SetBlendMode("ADD")
        button.SelectionGlow:SetVertexColor(0.35, 0.75, 1, 0.65)

        button.SelectionGlowAnimation = button.SelectionGlow:CreateAnimationGroup()
        button.SelectionGlowAnimation:SetLooping("REPEAT")
        local flipbook = button.SelectionGlowAnimation:CreateAnimation("FlipBook")
        flipbook:SetFlipBookRows(6)
        flipbook:SetFlipBookColumns(5)
        flipbook:SetFlipBookFrames(30)
        flipbook:SetDuration(1)
    else
        button.SelectionGlow:Hide()
    end
    button.Dot = CreateSpellDot(button)
    return button
end

local function SetSpellTileSelected(button, selected)
    if not button.HasSelectionGlow then
        return
    end
    if selected then
        button.SelectionGlow:Show()
        if button.SelectionGlowAnimation and not button.SelectionGlowAnimation:IsPlaying() then
            button.SelectionGlowAnimation:Play()
        end
    else
        if button.SelectionGlowAnimation then
            button.SelectionGlowAnimation:Stop()
        end
        button.SelectionGlow:Hide()
    end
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
    style = {
        values = { "DOT", "ICON" },
        labels = { DOT = "Colored Dot", ICON = "Spell Icon" },
    },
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

local function CreateSettingSectionHeader(parent, title, y)
    local header = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -y)
    header:SetText(title)
    return header
end

local function CreateSubToolbar(parent)
    local toolbar = CreateFrame("Frame", nil, parent)
    toolbar:SetHeight(26)
    return toolbar
end

local function CreateSettingRow(parent, label, y, indent, labelWidth)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 12 + (indent or 0), -y)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -y)
    row:SetHeight(32)

    local labelText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelText:SetPoint("LEFT", row, "LEFT", 0, 0)
    labelText:SetWidth(labelWidth or 100)
    labelText:SetJustifyH("LEFT")
    labelText:SetText(label)

    local valueColumn = CreateFrame("Frame", nil, row)
    valueColumn:SetPoint("LEFT", labelText, "RIGHT", 3, 0)
    valueColumn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    valueColumn:SetPoint("TOP", row, "TOP")
    valueColumn:SetPoint("BOTTOM", row, "BOTTOM")
    return row, labelText, valueColumn
end

function Organizer:CreateGroupSettingRow(parent, label, y, key, indent)
    local row, _, valueColumn = CreateSettingRow(parent, label, y, indent)

    local choice = GROUP_SETTING_CHOICES[key]
    if choice then
        local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
        dropdown:SetPoint("LEFT", valueColumn, "LEFT")
        dropdown:SetPoint("RIGHT", valueColumn, "RIGHT")
        dropdown:SetHeight(28)
        dropdown:SetDefaultText("")
        dropdown:SetupMenu(function(_, rootDescription)
            local group = self.groupSettingsKey
            for _, value in ipairs(choice.values) do
                local option = {
                    value = value,
                    group = group,
                    key = key,
                }
                rootDescription:CreateRadio(choice.labels[value], function(data)
                    return GetGroupSetting(data.group, data.key) == data.value
                end, function(data)
                    SetGroupSetting(data.group, data.key, data.value)
                end, option)
            end
        end)
        row.Update = function()
            local value = GetGroupSetting(self.groupSettingsKey, key)
            local labelText = choice.labels[value] or tostring(value)
            if dropdown.OverrideText then
                dropdown:OverrideText(labelText)
            else
                dropdown:SetText(labelText)
            end
        end
    else
        local number = GROUP_SETTING_NUMBERS[key]
        local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
        slider:SetPoint("LEFT", valueColumn, "LEFT")
        -- The value label is drawn to the right of the slider, so leave room for it inside the column.
        slider:SetPoint("RIGHT", valueColumn, "RIGHT", -36, 0)
        local formatter = CreateMinimalSliderFormatter(MinimalSliderWithSteppersMixin.Label.Right,
            function(value)
                return value .. number.suffix
            end)
        slider:Init(number.min, number.min, number.max,
            (number.max - number.min) / number.step, { [MinimalSliderWithSteppersMixin.Label.Right] = formatter })
        local updating = false
        slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
            if updating or not self.groupSettingsKey then
                return
            end
            value = math.floor(value / number.step + 0.5) * number.step
            if value ~= GetGroupSetting(self.groupSettingsKey, key) then
                SetGroupSetting(self.groupSettingsKey, key, value)
            end
        end, slider)
        row.Update = function()
            updating = true
            slider.Slider:SetValue(tonumber(GetGroupSetting(self.groupSettingsKey, key)) or number.min)
            updating = false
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

local function GetAvailableSpells()
    local trackedIDsByName = {}
    for _, group in ipairs(FF:GetTrackedSpellGroups()) do
        for _, spell in ipairs(group[2]) do
            trackedIDsByName[spell[1]:lower()] = { spell[2], spell[3] }
        end
    end

    local assignedNames = {}
    local assignedIDs = {}
    for _, group in ipairs(FF.DOTS_GROUP_ORDER) do
        for _, name in ipairs(FF:GetDotList(group)) do
            local normalizedName = name:lower()
            assignedNames[normalizedName] = true
            for _, id in ipairs(trackedIDsByName[normalizedName] or {}) do
                if id then
                    assignedIDs[id] = true
                end
            end
        end
    end

    local available = {}
    local seenIDs = {}
    local seenNames = {}
    for _, group in ipairs(FF:GetAvailableSpellGroups()) do
        for _, spell in ipairs(group[2]) do
            local name = spell[1]
            local id = tonumber(spell[2])
            local normalizedName = type(name) == "string" and name:lower()
            if normalizedName and id and not assignedNames[normalizedName] and not assignedIDs[id]
                and not seenNames[normalizedName] and not seenIDs[id] then
                available[#available + 1] = {
                    name = name,
                    id = id,
                    class = group[1],
                }
                seenNames[normalizedName] = true
                seenIDs[id] = true
            end
        end
    end
    table.sort(available, function(a, b)
        if a.name == b.name then
            return (a.id or 0) < (b.id or 0)
        end
        return a.name < b.name
    end)
    return available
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
    local button = CreateSpellTile(section.Content)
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
            SetSpellTileSelected(button, button.spell.name == Organizer.selectedName)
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
    local section = {
        title = title,
        groupKey = groupKey,
        expanded = true,
        buttons = {},
    }

    section.Frame = CreateFrame("Frame", nil, self.Child)

    section.Header = CreateFrame("Button", nil, section.Frame, "ListHeaderThreeSliceTemplate")
    section.Header:SetPoint("TOPLEFT", section.Frame, "TOPLEFT", HEADER_INSET, 0)
    section.Header:SetPoint("TOPRIGHT", section.Frame, "TOPRIGHT", -HEADER_INSET, 0)
    section.Header:SetHeight(SECTION_HEADER_HEIGHT)

    section.Header:SetScript("OnClick", function()
        section.expanded = not section.expanded
        section.Header:UpdateCollapsedState(not section.expanded)
        self:Refresh()
    end)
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
    section.Header:SetHeaderText(title)
    section.Header:UpdateCollapsedState(not section.expanded)

    section.Content = CreateFrame("Frame", nil, section.Frame)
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
        (width - (HEADER_INSET + SECTION_PADDING) * 2 + ICON_GAP) / (ICON_SIZE + ICON_GAP)))
    local rows = math.ceil(#items / columns)
    local noteOffset = 0
    if section.Note then
        section.Note:SetWidth(width - (HEADER_INSET + SECTION_PADDING) * 2)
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
    -- Padding lives on the section, equal on all sides; the content (icons and their dots) has none.
    local height = SECTION_HEADER_HEIGHT + SECTION_VERTICAL_PADDING
    if section.expanded then
        height = height + contentHeight + SECTION_VERTICAL_PADDING
    end

    section.Frame:ClearAllPoints()
    section.Frame:SetPoint("TOPLEFT", self.Child, "TOPLEFT", 0, -topOffset)
    section.Frame:SetSize(width, height)
    section.Content:ClearAllPoints()
    section.Content:SetPoint("TOPLEFT", section.Frame, "TOPLEFT",
        HEADER_INSET + SECTION_PADDING, -(SECTION_HEADER_HEIGHT + SECTION_VERTICAL_PADDING))
    section.Content:SetSize(width - (HEADER_INSET + SECTION_PADDING) * 2, contentHeight)
    section.Content:SetShown(section.expanded)
    section.Header:SetHeaderText(section.title .. " (" .. #items .. ")")
    section.Header:UpdateCollapsedState(not section.expanded)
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
            StyleSpellDot(button.Dot, spell.name)
            button.Highlight:SetShown(button:IsMouseOver())
            SetSpellTileSelected(button, spell.name == self.selectedName)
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
    local detail = CreateFrame("Frame", nil, self.Frame, "ButtonFrameTemplate")
    detail:SetSize(DETAIL_WIDTH, DETAIL_SPELL_HEIGHT)
    detail:SetPoint("TOPLEFT", self.Frame, "TOPRIGHT", -8, -54)
    detail:SetFrameStrata("DIALOG")
    detail:SetFrameLevel(self.Frame:GetFrameLevel() + 5)
    detail:SetClampedToScreen(true)
    detail:SetTitle("Buff Settings")
    detail:SetPortraitToAsset("Interface\\Icons\\Spell_Holy_Renew")
    ButtonFrameTemplate_HideButtonBar(detail)
    detail:Hide()
    self.Detail = detail

    local background = detail:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("character-panel-background")
    background:SetPoint("TOPLEFT", detail.Inset, "TOPLEFT")
    background:SetPoint("BOTTOMRIGHT", detail.Inset, "BOTTOMRIGHT")

    detail.CloseButton:SetScript("OnClick", function()
        self:SetSelectedSpell(nil)
        self:Refresh()
    end)

    detail.SubToolbar = CreateSubToolbar(detail)
    detail.SubToolbar:SetPoint("TOPLEFT", detail.TitleContainer, "BOTTOMLEFT", 14, -3)
    detail.SubToolbar:SetPoint("BOTTOMRIGHT", detail.Inset, "TOPRIGHT", -12, -3)

    detail.Subtitle = detail.SubToolbar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detail.Subtitle:SetPoint("LEFT", detail.SubToolbar, "LEFT")
    detail.Subtitle:SetPoint("RIGHT", detail.SubToolbar, "RIGHT", -88, 0)
    detail.Subtitle:SetJustifyH("LEFT")

    detail.SpellSettingsHeader = CreateSettingSectionHeader(detail.Inset, "Appearance", 16)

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

    detail.ColorRow, detail.ColorLabel, detail.ColorValue =
        CreateSettingRow(detail.Inset, "Color", 36, 8, 150)
    detail.Color = CreateFrame("Button", nil, detail.ColorValue)
    detail.Color:SetSize(24, 18)
    detail.Color:SetPoint("CENTER", detail.ColorValue, "CENTER")
    detail.Color.Border = detail.Color:CreateTexture(nil, "BACKGROUND")
    detail.Color.Border:SetAllPoints()
    detail.Color.Border:SetColorTexture(0.8, 0.8, 0.8, 1)
    detail.Color.Fill = detail.Color:CreateTexture(nil, "ARTWORK")
    detail.Color.Fill:SetPoint("TOPLEFT", 1, -1)
    detail.Color.Fill:SetPoint("BOTTOMRIGHT", -1, 1)
    detail.Color:SetScript("OnClick", function()
        local entry = self:GetSelectedEntry()
        if entry then
            PickColor(entry.name, function()
                self:Refresh()
            end)
        end
    end)

    detail.FlashRow, detail.FlashLabel, detail.FlashValue =
        CreateSettingRow(detail.Inset, "Flash when expiring", 70, 8, 150)
    detail.Flash = CreateFrame("CheckButton", nil, detail.FlashValue, "UICheckButtonTemplate")
    detail.Flash:SetSize(26, 26)
    detail.Flash:SetPoint("CENTER", detail.FlashValue, "CENTER")
    detail.Flash.Text:Hide()
    detail.Flash:SetScript("OnClick", function(button)
        local entry = self:GetSelectedEntry()
        if entry then
            FF:SetDotFlash(entry.name, button:GetChecked())
        end
    end)

    detail.GroupControls = {}
    detail.GroupSectionHeaders = {}
    local groupSettingSections = {
        {
            title = "Placement",
            y = 16,
            rows = {
                { "Anchor To", "anchorTarget" },
                { "Position", "position" },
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
                { "Style", "style" },
                { "Size", "size" },
            },
        },
    }
    for sectionIndex, section in ipairs(groupSettingSections) do
        local header = CreateSettingSectionHeader(detail.Inset, section.title, section.y)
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

    self.Detail:ClearAllPoints()
    if rightSpace >= leftSpace then
        self.Detail:SetPoint("TOPLEFT", self.Frame, "TOPRIGHT", DETAIL_GAP, -54)
    else
        self.Detail:SetPoint("TOPRIGHT", self.Frame, "TOPLEFT", -DETAIL_GAP, -54)
    end
end

function Organizer:Refresh()
    if not self.sections then
        return
    end
    local available = GetAvailableSpells()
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
        detail.ColorRow:Hide()
        detail.FlashRow:Hide()
        for _, header in ipairs(detail.GroupSectionHeaders) do
            header:Show()
        end
        for _, row in ipairs(detail.GroupControls) do
            row:Show()
            row.Update()
        end
    elseif selected then
        detail:SetSize(DETAIL_WIDTH, DETAIL_SPELL_HEIGHT)
        self:UpdateDetailsPosition()
        local spellID = selected.id or FF:ResolveTrackedSpell(selected.name)
        local spellIcon = (spellID and C_Spell.GetSpellTexture(spellID)) or 134400
        detail:SetTitle(selected.name)
        detail:SetPortraitToAsset(spellIcon)
        detail.Subtitle:SetText("Spell ID: " .. tostring(spellID or "Unknown"))
        detail.Subtitle:Show()
        detail.ResetGroupSettings:Hide()
        detail.SpellSettingsHeader:Show()
        detail.ColorRow:Show()
        detail.FlashRow:Show()
        for _, header in ipairs(detail.GroupSectionHeaders) do
            header:Hide()
        end
        detail.Color.Fill:SetColorTexture(FF:GetDotColor(selected.name))
        detail.Flash:SetChecked(FF:GetDotFlash(selected.name))
        for _, row in ipairs(detail.GroupControls) do
            row:Hide()
        end
    else
        detail.ResetGroupSettings:Hide()
        detail.Subtitle:Hide()
        detail.SpellSettingsHeader:Hide()
        detail.ColorRow:Hide()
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

local function GetSavedWindowPosition()
    local globals = addon.GlobalsDB
    local store = globals and globals.db and globals.db.global
    if type(store) ~= "table" then
        return nil
    end
    return store
end

-- Offsets are from the top-left of the screen, like Blizzard's Cooldown Manager window.
function Organizer:RestoreWindowPosition(frame)
    local store = GetSavedWindowPosition()
    local saved = store and store.dotOrganizerPosition
    frame:ClearAllPoints()
    if type(saved) == "table" and tonumber(saved.x) and tonumber(saved.y) then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", saved.x, saved.y)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", DEFAULT_WINDOW_X, DEFAULT_WINDOW_Y)
    end
end

function Organizer:SaveWindowPosition(frame)
    local store = GetSavedWindowPosition()
    local left, top, screenTop = frame:GetLeft(), frame:GetTop(), UIParent:GetTop()
    if not (store and left and top and screenTop) then
        return
    end
    store.dotOrganizerPosition = { x = left, y = top - screenTop }
    -- StartMoving leaves the frame anchored to the screen's bottom-left; keep the saved anchor.
    self:RestoreWindowPosition(frame)
end

function Organizer:CreateWindow()
    local frame = CreateFrame("Frame", nil, UIParent, "ButtonFrameTemplate")
    frame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    self:RestoreWindowPosition(frame)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetTitle("Dot Buff Organizer")
    frame.TitleContainer:EnableMouse(true)
    frame.TitleContainer:RegisterForDrag("LeftButton")
    frame.TitleContainer:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    frame.TitleContainer:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:SaveWindowPosition(frame)
        self:UpdateDetailsPosition()
    end)
    frame:SetPortraitToAsset("Interface\\Icons\\Spell_Holy_Renew")
    ButtonFrameTemplate_HideButtonBar(frame)
    self.Frame = frame

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("character-panel-background")
    background:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT")
    background:SetPoint("BOTTOMRIGHT", frame.Inset, "BOTTOMRIGHT")

    local toolbar = CreateSubToolbar(frame)
    toolbar:SetPoint("TOPLEFT", frame.TitleContainer, "BOTTOMLEFT", 14, -3)
    toolbar:SetPoint("BOTTOMRIGHT", frame.Inset, "TOPRIGHT", -12, -3)

    local description = toolbar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    description:SetPoint("LEFT", toolbar, "LEFT")
    description:SetPoint("RIGHT", toolbar, "RIGHT", -88, 0)
    description:SetJustifyH("LEFT")
    description:SetText("Drag buffs into an area.")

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

    self.Scroll:SetScript("OnSizeChanged", function(scroll, width)
        self.Child:SetWidth(math.max(1, width))
        self:Refresh()
    end)
    frame:SetScript("OnUpdate", function()
        if activeDrag or self.DropMarker:IsShown() then
            self:UpdateDropMarker()
        end
        if self.selectedName and not activeDrag and IsMouseButtonDown("LeftButton")
            and not frame:IsMouseOver() and not self.Detail:IsMouseOver() then
            self:SetSelectedSpell(nil)
            self:Refresh()
        end
    end)
    frame:SetScript("OnHide", function()
        ClearActiveDrag()
        self:SetSelectedSpell(nil)
    end)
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
