local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")

-- A full-width settings row: a scrollable list of tracked buffs on the left, and settings for the selected buff on the right.
local TABLE_HEIGHT = 230
local ROW_HEIGHT = 26
local SIDE_PADDING = 20
local DETAIL_WIDTH = 260
local ICON_SIZE = 18

FoxFrames_DotTableMixin = CreateFromMixins(SettingsListElementMixin)

-- Every buff in use across all groups, or only those of one group.
local function CollectRows(onlyPosition)
    local rows = {}
    for _, position in ipairs(FF.DOTS_GROUP_ORDER) do
        if not onlyPosition or onlyPosition == position then
            local names = FF:GetDotList(position)
            for index, name in ipairs(names) do
                rows[#rows + 1] = { name = name, position = position, index = index, count = #names }
            end
        end
    end
    return rows
end

local function RemoveFromList(position, name)
    local names = FF:GetDotList(position)
    for index, existing in ipairs(names) do
        if existing == name then
            table.remove(names, index)
            break
        end
    end
    FF:SetDotList(position, names)
end

local function MoveWithinList(position, index, delta)
    local names = FF:GetDotList(position)
    local target = index + delta
    if not names[index] or not names[target] then
        return
    end
    names[index], names[target] = names[target], names[index]
    FF:SetDotList(position, names)
end

local function MoveToPosition(entry, newPosition)
    if entry.position == newPosition then
        return
    end
    RemoveFromList(entry.position, entry.name)
    local names = FF:GetDotList(newPosition)
    names[#names + 1] = entry.name
    FF:SetDotList(newPosition, names)
end

local function PickColor(entry, onChanged)
    local r, g, b = FF:GetDotColor(entry.name)
    ColorPickerFrame:SetupColorPickerAndShow({
        r = r, g = g, b = b,
        hasOpacity = false,
        swatchFunc = function()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            FF:SetDotColor(entry.name, nr, ng, nb)
            onChanged()
        end,
        cancelFunc = function(previous)
            FF:SetDotColor(entry.name, previous.r, previous.g, previous.b)
            onChanged()
        end,
    })
end

function FoxFrames_DotTableMixin:Select(name)
    self.selected = name
    self:Refresh()
end

function FoxFrames_DotTableMixin:CreateRow()
    local row = CreateFrame("Button", nil, self.Child)
    row:SetHeight(ROW_HEIGHT)
    row.Stripe = row:CreateTexture(nil, "BACKGROUND")
    row.Stripe:SetAllPoints()
    row.Stripe:SetColorTexture(1, 1, 1, 0.04)
    row.Selected = row:CreateTexture(nil, "BORDER")
    row.Selected:SetAllPoints()
    row.Selected:SetColorTexture(1, 0.82, 0, 0.22)
    row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    row:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.1)

    row.Icon = row:CreateTexture(nil, "ARTWORK")
    row.Icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.Icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.Chip = row:CreateTexture(nil, "ARTWORK")
    row.Chip:SetSize(12, 12)
    row.Chip:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.Label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.Label:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
    row.Label:SetPoint("RIGHT", row.Chip, "LEFT", -6, 0)
    row.Label:SetJustifyH("LEFT")
    row.Label:SetWordWrap(false)
    row:SetScript("OnClick", function()
        self:Select(row.entry.name)
    end)
    return row
end

function FoxFrames_DotTableMixin:CreateDetail()
    local detail = CreateFrame("Frame", nil, self.Body)
    detail:SetPoint("TOPRIGHT", self, "TOPRIGHT", -SIDE_PADDING, -28)
    detail:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -SIDE_PADDING, 38)
    detail:SetWidth(DETAIL_WIDTH)
    self.Detail = detail

    detail.Bg = detail:CreateTexture(nil, "BACKGROUND")
    detail.Bg:SetAllPoints()
    detail.Bg:SetColorTexture(1, 1, 1, 0.04)

    detail.Icon = detail:CreateTexture(nil, "ARTWORK")
    detail.Icon:SetSize(28, 28)
    detail.Icon:SetPoint("TOPLEFT", 10, -10)
    detail.Title = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    detail.Title:SetPoint("LEFT", detail.Icon, "RIGHT", 8, 0)
    detail.Title:SetPoint("RIGHT", detail, "RIGHT", -10, 0)
    detail.Title:SetJustifyH("LEFT")

    detail.Position = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    detail.Position:SetSize(110, 24)
    detail.Position:SetScript("OnClick", function(button)
        MenuUtil.CreateContextMenu(button, function(_, root)
            for _, group in ipairs(FF.DOTS_GROUP_ORDER) do
                root:CreateRadio(FF.DOTS_GROUPS[group], function()
                    local entry = self:GetSelectedEntry()
                    return entry and entry.position == group
                end, function()
                    local entry = self:GetSelectedEntry()
                    if entry then
                        MoveToPosition(entry, group)
                        self.selected = nil
                        self:Refresh()
                        if addon.SettingsCommon then
                            addon.SettingsCommon:RefreshSettingsLayout()
                        end
                    end
                end)
            end
        end)
    end)

    detail.ColorLabel = detail:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    detail.ColorLabel:SetPoint("TOPLEFT", detail.Icon, "BOTTOMLEFT", 0, -16)
    detail.ColorLabel:SetText("Color")
    detail.Color = CreateFrame("Button", nil, detail)
    detail.Color:SetSize(40, 20)
    detail.Color:SetPoint("LEFT", detail, "LEFT", 90, 0)
    detail.Color:SetPoint("TOP", detail.ColorLabel, "TOP", 0, 2)
    detail.Color.Border = detail.Color:CreateTexture(nil, "BACKGROUND")
    detail.Color.Border:SetAllPoints()
    detail.Color.Border:SetColorTexture(0.8, 0.8, 0.8, 1)
    detail.Color.Fill = detail.Color:CreateTexture(nil, "ARTWORK")
    detail.Color.Fill:SetPoint("TOPLEFT", 1, -1)
    detail.Color.Fill:SetPoint("BOTTOMRIGHT", -1, 1)
    detail.Color:SetScript("OnClick", function()
        local entry = self:GetSelectedEntry()
        if entry then
            PickColor(entry, function()
                self:Refresh()
            end)
        end
    end)

    detail.OrderLabel = detail:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    detail.OrderLabel:SetPoint("TOPLEFT", detail.ColorLabel, "BOTTOMLEFT", 0, -22)
    detail.OrderLabel:SetText("Order")
    detail.Earlier = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    detail.Earlier:SetSize(72, 22)
    detail.Earlier:SetText("Earlier")
    detail.Earlier:SetPoint("LEFT", detail, "LEFT", 90, 0)
    detail.Earlier:SetPoint("TOP", detail.OrderLabel, "TOP", 0, 4)
    detail.Later = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    detail.Later:SetSize(72, 22)
    detail.Later:SetText("Later")
    detail.Later:SetPoint("LEFT", detail.Earlier, "RIGHT", 6, 0)
    for button, delta in pairs({ [detail.Earlier] = -1, [detail.Later] = 1 }) do
        button:SetScript("OnClick", function()
            local entry = self:GetSelectedEntry()
            if entry then
                MoveWithinList(entry.position, entry.index, delta)
                self:Refresh()
            end
        end)
    end

    detail.Flash = CreateFrame("CheckButton", nil, detail, "UICheckButtonTemplate")
    detail.Flash:SetSize(26, 26)
    detail.Flash:SetPoint("TOPLEFT", detail.OrderLabel, "BOTTOMLEFT", -4, -14)
    detail.Flash.Text:SetText("Flash when expiring")
    detail.Flash:SetScript("OnClick", function(button)
        local entry = self:GetSelectedEntry()
        if entry then
            FF:SetDotFlash(entry.name, button:GetChecked())
        end
    end)

    detail.Remove = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    detail.Remove:SetSize(110, 24)
    detail.Remove:SetText("Remove")
    detail.Remove:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 10, 10)
    detail.Position:SetPoint("LEFT", detail.Remove, "RIGHT", 6, 0)
    detail.Remove:SetScript("OnClick", function()
        local entry = self:GetSelectedEntry()
        if entry then
            RemoveFromList(entry.position, entry.name)
            self.selected = nil
            self:Refresh()
        end
    end)

    detail.Empty = detail:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    detail.Empty:SetPoint("CENTER")
    detail.Empty:SetWidth(DETAIL_WIDTH - 30)
    detail.Empty:SetText("Select a buff to change its group, color and order.")
end

function FoxFrames_DotTableMixin:GetSelectedEntry()
    for _, entry in ipairs(self.entries or {}) do
        if entry.name == self.selected then
            return entry
        end
    end
end

function FoxFrames_DotTableMixin:OnLoad()
    SettingsListElementMixin.OnLoad(self)
    self:SetHeight(TABLE_HEIGHT)
    if self.Text then
        self.Text:Hide()
    end
    if self.Tooltip and self.Tooltip.HoverBackground then
        self.Tooltip.HoverBackground:SetAlpha(0)
    end

    -- The settings row captures the mouse for its hover highlight; keep our controls above it.
    self.Body = CreateFrame("Frame", nil, self)
    self.Body:SetAllPoints()
    self.Body:SetFrameLevel(self:GetFrameLevel() + 10)

    self:CreateDetail()

    self.Scroll = CreateFrame("ScrollFrame", nil, self.Body, "UIPanelScrollFrameTemplate")
    self.Scroll:SetPoint("TOPLEFT", self, "TOPLEFT", SIDE_PADDING, -28)
    self.Scroll:SetPoint("BOTTOMRIGHT", self.Detail, "BOTTOMLEFT", -30, 0)
    self.Child = CreateFrame("Frame", nil, self.Scroll)
    self.Child:SetSize(1, 1)
    self.Scroll:SetScrollChild(self.Child)
    self.Scroll:SetScript("OnSizeChanged", function(scroll, width)
        self.Child:SetWidth(width)
        scroll:UpdateScrollChildRect()
    end)

    local header = self.Body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("BOTTOMLEFT", self.Scroll, "TOPLEFT", 0, 6)
    header:SetText("Buffs")

    self.Empty = self.Body:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    self.Empty:SetPoint("CENTER", self.Scroll, "CENTER")
    self.Empty:SetText("No buffs yet. Use Add Buff to start.")

    self.AddButton = CreateFrame("Button", nil, self.Body, "UIPanelButtonTemplate")
    self.AddButton:SetSize(110, 24)
    self.AddButton:SetPoint("TOPLEFT", self.Scroll, "BOTTOMLEFT", 0, -8)
    self.AddButton:SetText("Add Buff")
    self.AddButton:SetScript("OnClick", function(button)
        MenuUtil.CreateContextMenu(button, function(_, root)
            local used = {}
            for _, entry in ipairs(CollectRows()) do
                used[entry.name] = true
            end
            local groups = FF:GetAvailableSpellGroups()
            if #groups == 0 then
                root:CreateTitle("No trackable buffs for this spec")
            end
            for _, group in ipairs(groups) do
                local submenu = root:CreateButton(group[1])
                for _, spell in ipairs(group[2]) do
                    if not used[spell[1]] then
                        submenu:CreateButton(spell[1], function()
                            local names = FF:GetDotList(self.position)
                            names[#names + 1] = spell[1]
                            FF:SetDotList(self.position, names)
                            self.selected = spell[1]
                            self:Refresh()
                        end)
                    end
                end
            end
        end)
    end)

    self.rows = {}
end

function FoxFrames_DotTableMixin:Init(initializer)
    SettingsListElementMixin.Init(self, initializer)
    local position = initializer.data and initializer.data.position
    if self.position ~= position then
        self.position = position
        self.selected = nil
    end
    if self.Text then
        self.Text:SetText("")
    end
    self:Refresh()
end

function FoxFrames_DotTableMixin:Refresh()
    local entries = CollectRows(self.position)
    self.entries = entries
    self.Empty:SetShown(#entries == 0)
    for index, entry in ipairs(entries) do
        local row = self.rows[index]
        if not row then
            row = self:CreateRow()
            self.rows[index] = row
        end
        row.entry = entry
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.Child, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", self.Child, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
        row.Stripe:SetShown(index % 2 == 1)
        row.Selected:SetShown(entry.name == self.selected)
        local spellID = FF:ResolveTrackedSpell(entry.name)
        row.Icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or 134400)
        row.Label:SetText(entry.name)
        row.Chip:SetColorTexture(FF:GetDotColor(entry.name))
        row:Show()
    end
    for index = #entries + 1, #self.rows do
        self.rows[index].entry = nil
        self.rows[index]:Hide()
    end
    self.Child:SetHeight(math.max(1, #entries * ROW_HEIGHT))
    self.Scroll:UpdateScrollChildRect()

    local detail = self.Detail
    local selected = self:GetSelectedEntry()
    for _, region in ipairs({ detail.Icon, detail.Title, detail.Position, detail.ColorLabel,
        detail.Color, detail.OrderLabel, detail.Earlier, detail.Later, detail.Flash, detail.Remove }) do
        region:SetShown(selected ~= nil)
    end
    detail.Empty:SetShown(selected == nil)
    if selected then
        local spellID = FF:ResolveTrackedSpell(selected.name)
        detail.Icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or 134400)
        detail.Title:SetText(selected.name)
        detail.Color.Fill:SetColorTexture(FF:GetDotColor(selected.name))
        detail.Position:SetText("Move")
        detail.Flash:SetChecked(FF:GetDotFlash(selected.name))
        detail.Earlier:SetEnabled(selected.index > 1)
        detail.Later:SetEnabled(selected.index < selected.count)
    end
end

function addon:CreateDotTable(category, position, section)
    local initializer = Settings.CreateElementInitializer("FoxFrames_DotTableTemplate", {
        name = FF.DOTS_GROUPS[position],
        position = position,
    })
    if section and section.data and initializer.AddShownPredicate then
        initializer:AddShownPredicate(function()
            return section.data.expanded ~= false
        end)
    end
    initializer.GetExtent = function()
        return TABLE_HEIGHT
    end
    Settings.RegisterInitializer(category, initializer)
    return initializer
end
