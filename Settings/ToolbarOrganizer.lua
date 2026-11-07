local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Utils = assert(addon.Utils, "FoxFrames: Utils missing (load order issue)")
local IconTile = assert(addon.IconTile, "FoxFrames: IconTile missing (load order issue)")
local Panel = assert(addon.Panel, "FoxFrames: Panel missing (load order issue)")
local WindowPosition = assert(addon.WindowPosition, "FoxFrames: WindowPosition missing (load order issue)")
local CollapsibleSection = assert(addon.CollapsibleSection, "FoxFrames: CollapsibleSection missing (load order issue)")

local Organizer = {}
addon.ToolbarOrganizer = Organizer

local ICON_SIZE = IconTile.SIZE
local ICON_GAP = 8
local STEP = ICON_SIZE + ICON_GAP
local activeDrag

local function SetIcon(texture, action)
    if action.atlas then
        texture:SetAtlas(action.atlas)
    else
        texture:SetTexture(action.icon)
    end
end

local function CursorPosition()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

local function Contains(frame, x, y)
    local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    return left and right and top and bottom and x >= left and x <= right and y >= bottom and y <= top
end

local function FindSection(x, y)
    if not Contains(Organizer.Scroll, x, y) then return nil end
    for _, section in ipairs(Organizer.sections) do
        if Contains(section.Frame, x, y) then return section end
    end
end

local function DropIndex(section, x, y)
    local content = section.Content
    local left, top = content:GetLeft(), content:GetTop()
    if not section.expanded or not left or not top or y > top then
        return #section.items + 1
    end
    local columns = math.max(1, math.floor((content:GetWidth() + ICON_GAP) / STEP))
    local relativeX, relativeY = math.max(0, x - left), math.max(0, top - y)
    local row = math.floor(relativeY / STEP)
    local column = math.floor(relativeX / STEP)
    local index = row * columns + column + 1
    if relativeX % STEP >= ICON_SIZE / 2 then index = index + 1 end
    return math.max(1, math.min(index, #section.items + 1))
end

function Organizer:UpdateDrag()
    if not activeDrag then
        self.DropMarker:Hide()
        self.DragIcon:Hide()
        return
    end
    local x, y = CursorPosition()
    self.DragIcon:ClearAllPoints()
    self.DragIcon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    local section = FindSection(x, y)
    if section and section.key == "toolbar" and section.expanded then
        local index = DropIndex(section, x, y)
        local columns = math.max(1, math.floor((section.Content:GetWidth() + ICON_GAP) / STEP))
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        self.DropMarker:ClearAllPoints()
        self.DropMarker:SetPoint("CENTER", section.Content, "TOPLEFT",
            column * STEP - ICON_GAP / 2, -row * STEP - ICON_SIZE / 2)
        self.DropMarker:Show()
    else
        self.DropMarker:Hide()
    end
end

function Organizer:CreateActionButton(section)
    local button = IconTile:Create(section.Content)
    button:EnableMouse(true)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnEnter", function()
        if not button.id then return end
        local actions = FF:GetToolbarActions()
        local action = actions[button.id]
        button.Highlight:Show()
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(action.name)
        GameTooltip:AddLine(action.description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        button.Highlight:Hide()
        GameTooltip:Hide()
    end)
    button:SetScript("OnDragStart", function()
        if not button.id then return end
        activeDrag = { id = button.id, button = button }
        button.Icon:SetDesaturated(true)
        local actions = FF:GetToolbarActions()
        SetIcon(self.DragIcon.Icon, actions[button.id])
        self.DragIcon:Show()
        self:UpdateDrag()
    end)
    button:SetScript("OnDragStop", function()
        if not activeDrag or activeDrag.button ~= button then return end
        local id = activeDrag.id
        button.Icon:SetDesaturated(false)
        activeDrag = nil
        self:UpdateDrag()
        local x, y = CursorPosition()
        local target = FindSection(x, y)
        if target then
            local before = target.key == "toolbar" and target.items[DropIndex(target, x, y)] or nil
            if before ~= id then
                FF:MoveToolbarAction(id, target.key, before)
            end
        end
        self:Refresh()
    end)
    return button
end

function Organizer:LayoutSection(section, topOffset, width, items)
    section.items = items
    local columns = math.max(1, math.floor((CollapsibleSection.GetContentWidth(width) + ICON_GAP) / STEP))
    local rows = math.ceil(#items / columns)
    local height = section:Layout(self.Child, topOffset, width, rows > 0 and ICON_SIZE + (rows - 1) * STEP or ICON_SIZE)
    section:SetTitle(section.title .. " (" .. #items .. ")")
    local actions = FF:GetToolbarActions()
    if section.expanded then
        for index, id in ipairs(items) do
            local button = section.buttons[index]
            if not button then
                button = self:CreateActionButton(section)
                section.buttons[index] = button
            end
            button.id = id
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", section.Content, "TOPLEFT",
                ((index - 1) % columns) * STEP, -math.floor((index - 1) / columns) * STEP)
            SetIcon(button.Icon, actions[id])
            button.Icon:SetDesaturated(activeDrag and activeDrag.id == id or false)
            button.Highlight:SetShown(button:IsMouseOver())
            button:Show()
        end
    end
    for index = #items + 1, #section.buttons do
        section.buttons[index].id = nil
        section.buttons[index]:Hide()
    end
    return height
end

function Organizer:Refresh()
    local actions, actionOrder = FF:GetToolbarActions()
    local selected, toolbar, available = {}, {}, {}
    local debug = Utils:IsDebugEnabled()
    for _, id in ipairs(FF:GetToolbarOrder()) do
        selected[id] = true
        local action = actions[id]
        if action and (not action.debugOnly or debug) then toolbar[#toolbar + 1] = id end
    end
    for _, id in ipairs(actionOrder) do
        if not selected[id] and (not actions[id].debugOnly or debug) then
            available[#available + 1] = id
        end
    end
    local width = math.max(1, self.Scroll:GetWidth())
    self.Child:SetWidth(width)
    local top = 36
    top = top + self:LayoutSection(self.sections[1], top, width, toolbar)
    top = top + self:LayoutSection(self.sections[2], top, width, available)
    self.Child:SetHeight(math.max(self.Scroll:GetHeight(), top + 8))
    self.Scroll:UpdateScrollChildRect()
end

function Organizer:CreateWindow()
    local frame, toolbar = Panel:Create(UIParent, "Toolbar Organizer", "Interface\\Icons\\INV_Misc_Gear_01")
    frame:SetSize(399, 450)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    WindowPosition:Attach(frame, frame.TitleContainer, "toolbarOrganizer", 16, -116)
    self.Frame = frame

    local reset = CreateFrame("Button", nil, toolbar, "UIPanelButtonTemplate")
    reset:SetSize(76, 22)
    reset:SetPoint("RIGHT", toolbar, "RIGHT")
    reset:SetText("Reset")
    reset:SetScript("OnClick", function()
        if FF:ResetToolbarActions() then self:Refresh() end
    end)

    self.Scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    self.Scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -72)
    self.Scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 8)
    self.Child = CreateFrame("Frame", nil, self.Scroll)
    self.Child:SetSize(1, 1)
    self.Scroll:SetScrollChild(self.Child)

    local note = self.Child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", self.Child, "TOPLEFT", 20, -6)
    note:SetPoint("RIGHT", self.Child, "RIGHT", -20, 0)
    note:SetJustifyH("LEFT")
    note:SetText("Drag actions between Toolbar and Available, or reorder them in the toolbar.")

    self.sections = {}
    for _, definition in ipairs({ { "Toolbar", "toolbar" }, { "Available", "available" } }) do
        local section = CollapsibleSection:Create(self.Child, definition[1], function() self:Refresh() end)
        section.key, section.buttons = definition[2], {}
        self.sections[#self.sections + 1] = section
    end

    self.DropMarker = CreateFrame("Frame", nil, self.Child)
    self.DropMarker:SetSize(ICON_GAP, ICON_SIZE)
    self.DropMarker:SetFrameLevel(self.Child:GetFrameLevel() + 20)
    self.DropMarker.Texture = self.DropMarker:CreateTexture(nil, "ARTWORK")
    self.DropMarker.Texture:SetAtlas("CDM-vertical", true)
    self.DropMarker.Texture:SetPoint("CENTER")
    self.DropMarker.Texture:SetBlendMode("ADD")
    self.DropMarker:Hide()

    self.DragIcon = CreateFrame("Frame", nil, UIParent)
    self.DragIcon:SetFrameStrata("TOOLTIP")
    self.DragIcon:SetSize(ICON_SIZE, ICON_SIZE)
    self.DragIcon.Icon = self.DragIcon:CreateTexture(nil, "ARTWORK")
    self.DragIcon.Icon:SetAllPoints()
    self.DragIcon:Hide()
    self.Scroll:SetScript("OnSizeChanged", function() self:Refresh() end)
    frame:SetScript("OnUpdate", function() if activeDrag then self:UpdateDrag() end end)
    frame:SetScript("OnHide", function()
        if activeDrag then activeDrag.button.Icon:SetDesaturated(false) end
        activeDrag = nil
        self:UpdateDrag()
    end)
end

function Organizer:Open()
    if not self.Frame then self:CreateWindow() end
    self:Refresh()
    self.Frame:Show()
end

function Organizer:RefreshIfOpen()
    if self.Frame and self.Frame:IsShown() then self:Refresh() end
end
