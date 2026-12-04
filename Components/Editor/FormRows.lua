local _, addon = ...

-- Label-and-control rows for sidebar style panels. Rows hold no state: callers pass getters and
-- callbacks, and each control hands back a setter that refreshes what it shows without firing callbacks.
local FormRows = {}

local ROW_HEIGHT = 32
local TOOLBAR_HEIGHT = 26
local DEFAULT_LABEL_WIDTH = 130
-- The slider draws its value label to the right of the bar, so leave room for it inside the column.
local SLIDER_LABEL_ROOM = 36

function FormRows:CreateHeader(parent, title, y)
    local header = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -y)
    header:SetText(title)
    return header
end

-- Only creates the container; callers anchor it and place its contents.
function FormRows:CreateToolbar(parent)
    local toolbar = CreateFrame("Frame", nil, parent)
    toolbar:SetHeight(TOOLBAR_HEIGHT)
    return toolbar
end

-- Returns the row, its label, and the column that controls should fill. A description adds a tooltip
-- with the label and that text when hovering the label.
function FormRows:CreateRow(parent, label, y, indent, labelWidth, description)
    local row = CreateFrame("Frame", nil, parent)
    function row.SetRowOffset(target, offset)
        target:ClearAllPoints()
        target:SetPoint("TOPLEFT", parent, "TOPLEFT", 12 + (indent or 0), -offset)
        target:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -offset)
    end

    row:SetRowOffset(y)
    row:SetHeight(ROW_HEIGHT)

    local labelText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelText:SetPoint("LEFT", row, "LEFT", 0, 0)
    labelText:SetWidth(labelWidth or DEFAULT_LABEL_WIDTH)
    labelText:SetJustifyH("LEFT")
    labelText:SetText(label)

    if description then
        local hover = CreateFrame("Frame", nil, row)
        hover:SetAllPoints(labelText)
        hover:SetScript("OnEnter", function(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(description, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        hover:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end

    local valueColumn = CreateFrame("Frame", nil, row)
    valueColumn:SetPoint("LEFT", labelText, "RIGHT", 3, 0)
    valueColumn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    valueColumn:SetPoint("TOP", row, "TOP")
    valueColumn:SetPoint("BOTTOM", row, "BOTTOM")
    return row, labelText, valueColumn
end

function FormRows:CreateSettingsRow(parent, label, y, indent, labelWidth, description)
    local row, labelText, column = self:CreateRow(parent, label, y, indent, labelWidth, description)
    function row.SetRowOffset(target, offset)
        target:ClearAllPoints()
        target:SetPoint("TOPLEFT", parent, "TOPLEFT", 12 + (indent or 0), -offset)
        target:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -offset)
    end
    row:SetRowOffset(y)
    return row, labelText, column
end

-- range = { min, max, step, suffix }. onChange(value) only runs for user changes.
function FormRows:CreateSlider(column, range, onChange)
    local slider = CreateFrame("Frame", nil, column, "MinimalSliderWithSteppersTemplate")
    slider:SetPoint("LEFT", column, "LEFT")
    slider:SetPoint("RIGHT", column, "RIGHT", -SLIDER_LABEL_ROOM, 0)
    local rightLabel = MinimalSliderWithSteppersMixin.Label.Right
    local formatter = CreateMinimalSliderFormatter(rightLabel, function(value)
        return (range.formatter and range.formatter(value) or value) .. (range.suffix or "")
    end)
    slider:Init(range.min, range.min, range.max, (range.max - range.min) / range.step,
        { [rightLabel] = formatter })

    local updating = false
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
        if not updating then
            onChange(math.floor(value / range.step + 0.5) * range.step)
        end
    end, slider)

    return function(value)
        updating = true
        slider.Slider:SetValue(tonumber(value) or range.min)
        updating = false
    end, slider
end

-- Single-select dropdown (radio menu). options = { values = { ... }, labels = { [value] = text } }. isSelected(value) and onSelect(value) are
-- called while the menu is used; options.refresh can update choices before opening. options.scrollHeight
-- limits the menu height. The dropdown is returned second.
function FormRows:CreateSingleSelectDropdown(column, options, isSelected, onSelect)
    local dropdown = CreateFrame("DropdownButton", nil, column, "WowStyle1DropdownTemplate")
    dropdown:SetPoint("LEFT", column, "LEFT")
    dropdown:SetPoint("RIGHT", column, "RIGHT")
    dropdown:SetHeight(28)
    dropdown:SetDefaultText("")
    dropdown:SetupMenu(function(_, rootDescription)
        if options.refresh then options.refresh() end
        if options.scrollHeight then rootDescription:SetScrollMode(options.scrollHeight) end
        for _, value in ipairs(options.values) do
            rootDescription:CreateRadio(options.labels[value], function()
                return isSelected(value)
            end, function()
                onSelect(value)
            end)
        end
    end)

    return function(value)
        local text = options.labels[value] or tostring(value)
        if dropdown.OverrideText then
            dropdown:OverrideText(text)
        else
            dropdown:SetText(text)
        end
    end, dropdown
end

-- A small color swatch button at the right of the column. onClick runs on click; the returned setter
-- shows the given color.
function FormRows:CreateColorSwatch(column, onClick)
    local swatch = CreateFrame("Button", nil, column)
    swatch:SetSize(24, 18)
    swatch:SetPoint("RIGHT", column, "RIGHT")
    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.8, 0.8, 0.8, 1)
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    swatch:SetScript("OnClick", onClick)

    return function(r, g, b)
        fill:SetColorTexture(r, g, b)
    end
end

-- A checkbox without text, at the right of the column. onToggle(checked) runs on click; the returned setter
-- shows the given state. The checkbox itself is returned second for callers that need to disable it.
function FormRows:CreateCheckbox(column, onToggle)
    local checkbox = CreateFrame("CheckButton", nil, column, "UICheckButtonTemplate")
    checkbox:SetSize(26, 26)
    checkbox:SetPoint("RIGHT", column, "RIGHT")
    checkbox.Text:Hide()
    checkbox:SetScript("OnClick", function(button)
        onToggle(button:GetChecked() and true or false)
    end)

    return function(checked)
        checkbox:SetChecked(checked and true or false)
    end, checkbox
end

addon.FormRows = FormRows
