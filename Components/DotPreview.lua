local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Blizzard = assert(addon.Blizzard, "FoxFrames: Blizzard missing (load order issue)")

-- A mock raid frame that shows the dots with made-up buffs. It draws through the same FF:UpdateDots as the
-- real frames, but hands it a container that stands in for Blizzard's AuraContainer: it implements only the
-- methods Dots.lua calls. Every configured buff counts as active; countdown and debug pulse are samples.
local DotPreview = {}
addon.DotPreview = DotPreview
LibStub("AceEvent-3.0"):Embed(DotPreview)

local PREVIEW_WIDTH = 220
local PREVIEW_HEIGHT = 96
local MOCK_WIDTH = 110
local MOCK_HEIGHT = 46
local MAX_MOCK_WIDTH = 220
local MAX_MOCK_HEIGHT = 72
-- The real container leaves about 2px more between dots than the spacing it is given.
local EXTRA_SPACING = 2
local DEFAULT_BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

local function IsUsableSize(value)
    return type(value) == "number" and value > 0 and not (issecretvalue and issecretvalue(value))
end

local FakeContainer = {}

function FakeContainer:AddAuraGroup(_, _, options)
    self.groups[#self.groups + 1] = {
        spellID = next(options.candidateFilters.includeSpellIDs),
        initializeFrame = options.initializeFrame,
        layout = options.layout,
    }
    return true
end

function FakeContainer:SetFlowLayoutAxis(axis)
    self.vertical = AnchorUtil.FlowLayoutAxis and axis == AnchorUtil.FlowLayoutAxis.Vertical
end

function FakeContainer:SetFlowLayoutAnchorPoint(point)
    self.corner = point
end

function FakeContainer:SetFlowLayoutGrowthDirection(x, y)
    self.growX, self.growY = x, y
end

local ButtonMethods = {}

function ButtonMethods:SetIcon(texture)
    texture:SetTexture(C_Spell.GetSpellTexture(self.spellID))
end

function ButtonMethods:AddPandemicActiveAnimation() end

local function CreateButton(container, group)
    local button = Mixin(CreateFrame("Frame", nil, container), ButtonMethods)
    button._ffDotPreview = true
    button.spellID = group.spellID
    button:EnableMouse(true)
    button:SetPropagateMouseClicks(true)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(button.spellID)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    pcall(group.initializeFrame, button)
    return button
end

-- Buttons run in the order the groups ask for, from the flow corner in the growth direction.
function FakeContainer:Layout()
    local first = self.buttons[1]
    if not first then
        return
    end
    local layout = self.groups[1].layout
    local size, spacing = layout.elementWidth, layout.elementSpacing + EXTRA_SPACING
    local length = #self.buttons * size + (#self.buttons - 1) * spacing
    if self.vertical then
        self:SetSize(size, length)
    else
        self:SetSize(length, size)
    end

    local corner = self.corner or "TOPLEFT"
    for index, button in ipairs(self.buttons) do
        local step = (index - 1) * (size + spacing)
        button:ClearAllPoints()
        button:SetPoint(corner, self, corner, self.vertical and 0 or (self.growX or 1) * step,
            self.vertical and (self.growY or -1) * step or 0)
    end
end

function FakeContainer:SetUnit(unit)
    self.unit = unit
    if not unit then
        for _, button in ipairs(self.buttons) do
            button:Hide()
        end
        return
    end
    if #self.buttons == 0 then
        table.sort(self.groups, function(a, b)
            return a.layout.layoutIndex < b.layout.layoutIndex
        end)
        for _, group in ipairs(self.groups) do
            self.buttons[#self.buttons + 1] = CreateButton(self, group)
        end
    end
    self:Layout()
end

function FakeContainer:SetEnabled(enabled)
    self:SetShown(enabled)
end

function DotPreview.NewContainer(parent)
    local container = Mixin(CreateFrame("Frame", nil, parent), FakeContainer)
    container.groups = {}
    container.buttons = {}
    return container
end

-- Shows or hides the preview dots on the real frames.
function DotPreview:SetOnFrames(enabled)
    FF:SetDotsPreviewFactory(enabled and DotPreview.NewContainer or nil)
end

-- The mock takes the size and bar texture of the first real frame, so the dots land where they would on it.
-- Anything unreadable falls back to the defaults.
local function MatchRealFrame(mock)
    local width, height, texture = MOCK_WIDTH, MOCK_HEIGHT, DEFAULT_BAR_TEXTURE
    local real = Blizzard:GetFrames()[1]
    if real then
        local ok, realWidth, realHeight = pcall(function()
            return real:GetWidth(), real:GetHeight()
        end)
        if ok and IsUsableSize(realWidth) and IsUsableSize(realHeight) then
            width = math.min(realWidth, MAX_MOCK_WIDTH)
            height = math.min(realHeight, MAX_MOCK_HEIGHT)
        end
        local barOk, barTexture = pcall(function()
            return real.healthBar:GetStatusBarTexture():GetTexture()
        end)
        if barOk and barTexture and not (issecretvalue and issecretvalue(barTexture)) then
            texture = barTexture
        end
    end
    mock:SetSize(width, height)
    mock.healthBar:SetStatusBarTexture(texture)
end

function DotPreview:Redraw()
    MatchRealFrame(self.MockFrame)
    FF:ClearDots(self.MockFrame)
    FF:UpdateDots(self.MockFrame, DotPreview.NewContainer)
end

-- Returns the preview panel. The caller places it.
function DotPreview:Create(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(PREVIEW_WIDTH, PREVIEW_HEIGHT)

    panel.Background = panel:CreateTexture(nil, "BACKGROUND")
    panel.Background:SetAllPoints()
    panel.Background:SetColorTexture(0, 0, 0, 0.5)

    panel.Title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.Title:SetPoint("TOP", 0, -6)
    panel.Title:SetText("Preview")

    local mock = CreateFrame("Frame", nil, panel)
    mock:SetSize(MOCK_WIDTH, MOCK_HEIGHT)
    mock:SetPoint("CENTER", 0, -6)
    mock.unit = "preview"

    mock.healthBar = CreateFrame("StatusBar", nil, mock)
    mock.healthBar:SetPoint("TOPLEFT", 1, -1)
    mock.healthBar:SetPoint("BOTTOMRIGHT", -1, 1)
    mock.healthBar:SetStatusBarTexture(DEFAULT_BAR_TEXTURE)
    mock.healthBar:SetStatusBarColor(0.2, 0.7, 0.3)
    mock.healthBar:SetMinMaxValues(0, 1)
    mock.healthBar:SetValue(1)

    mock.name = mock.healthBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mock.name:SetPoint("CENTER")
    mock.name:SetText("Fox")

    self.MockFrame = mock
    panel:SetScript("OnShow", function()
        self:Redraw()
    end)
    self:RegisterMessage("DOTS_REBUILT", function()
        if panel:IsVisible() then
            self:Redraw()
        end
    end)
    -- The organizer is already shown when it is built, so OnShow won't fire for the first draw.
    self:Redraw()
    return panel
end
