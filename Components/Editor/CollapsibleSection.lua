local _, addon = ...

-- A collapsible area with a Blizzard list header, like the sections in Cooldown Manager's settings.
-- The section owns its header, padding and collapse state; callers fill `Content` and report its height.
local CollapsibleSection = { HEADER_HEIGHT = 26, VERTICAL_PADDING = 6 }
CollapsibleSection.__index = CollapsibleSection

local HEADER_HEIGHT = CollapsibleSection.HEADER_HEIGHT
local PADDING = 12
local VERTICAL_PADDING = CollapsibleSection.VERTICAL_PADDING
local HEADER_INSET = 0
local CONTENT_RIGHT_INSET = 8

function CollapsibleSection.GetContentInset()
    return PADDING
end

-- Width available to content inside a section of the given width.
function CollapsibleSection.GetContentWidth(width)
    return width - CollapsibleSection.GetContentInset() - CONTENT_RIGHT_INSET
end

-- onToggle runs after the header is clicked and the collapsed state has changed.
function CollapsibleSection:Create(parent, title, onToggle)
    local section = setmetatable({ title = title, expanded = true }, CollapsibleSection)

    section.Frame = CreateFrame("Frame", nil, parent)

    section.Header = CreateFrame("Button", nil, section.Frame, "ListHeaderThreeSliceTemplate")
    section.Header:SetPoint("TOPLEFT", section.Frame, "TOPLEFT", HEADER_INSET, 0)
    section.Header:SetPoint("TOPRIGHT", section.Frame, "TOPRIGHT", -HEADER_INSET, 0)
    section.Header:SetHeight(HEADER_HEIGHT)
    section.Header:SetScript("OnClick", function()
        section.expanded = not section.expanded
        section.Header:UpdateCollapsedState(not section.expanded)
        if onToggle then
            onToggle(section)
        end
    end)

    section.Content = CreateFrame("Frame", nil, section.Frame)
    section:SetTitle(title)
    return section
end

function CollapsibleSection:SetTitle(text)
    self.Header:SetHeaderText(text)
    self.Header:UpdateCollapsedState(not self.expanded)
end

-- The scroll container owns outer padding. Expanded section content adds 12px left and 8px right.
-- Returns the section's total height. contentHeight is ignored while collapsed.
function CollapsibleSection:Layout(parent, topOffset, width, contentHeight, horizontalOffset)
    if not self.expanded then
        contentHeight = 0
    end
    local height = HEADER_HEIGHT + VERTICAL_PADDING
    if self.expanded then
        height = height + contentHeight + VERTICAL_PADDING
    end

    self.Frame:ClearAllPoints()
    self.Frame:SetPoint("TOPLEFT", parent, "TOPLEFT", horizontalOffset or 0, -topOffset)
    self.Frame:SetSize(width, height)
    self.Content:ClearAllPoints()
    self.Content:SetPoint("TOPLEFT", self.Frame, "TOPLEFT",
        CollapsibleSection.GetContentInset(), -(HEADER_HEIGHT + VERTICAL_PADDING))
    self.Content:SetPoint("TOPRIGHT", self.Frame, "TOPRIGHT",
        -CONTENT_RIGHT_INSET, -(HEADER_HEIGHT + VERTICAL_PADDING))
    self.Content:SetSize(CollapsibleSection.GetContentWidth(width), contentHeight)
    self.Content:SetShown(self.expanded)
    return height
end

addon.CollapsibleSection = CollapsibleSection
