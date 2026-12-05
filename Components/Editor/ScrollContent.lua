local _, addon = ...

local ScrollContent = {
    CONTENT_PADDING = 12,
    TOP_INSET = 4,
}
addon.ScrollContent = ScrollContent

local CONTENT_PADDING = ScrollContent.CONTENT_PADDING
local CONTENT_RIGHT_PADDING = 8
local SCROLLBAR_TOP_PADDING = 10
local SCROLLBAR_BOTTOM_PADDING = 6
local RIGHT_INSET = 28
local TOP_INSET = ScrollContent.TOP_INSET

function ScrollContent:GetContentPadding()
    return CONTENT_PADDING
end

function ScrollContent:GetContentWidth(width)
    return math.max(1, width - CONTENT_PADDING - CONTENT_RIGHT_PADDING)
end

function ScrollContent:Layout(scroll, inset, alignLeftWithTop)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", inset, "TOPLEFT", alignLeftWithTop and TOP_INSET or 0, -TOP_INSET)
    scroll:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -RIGHT_INSET, 4)
end

local function InsetScrollbar(scroll, padding)
    local scrollbar = scroll.ScrollBar
    if not scrollbar or not scrollbar.GetNumPoints or not scrollbar.GetPoint
        or not scrollbar.ClearAllPoints or not scrollbar.SetPoint then
        return
    end

    local points = {}
    for index = 1, scrollbar:GetNumPoints() do
        local point, relative, relativePoint, x, y = scrollbar:GetPoint(index)
        if point then
            local anchor = point .. tostring(relativePoint or "")
            if anchor:find("TOP", 1, true) then
                y = y - SCROLLBAR_TOP_PADDING
            elseif anchor:find("BOTTOM", 1, true) then
                y = y + SCROLLBAR_BOTTOM_PADDING
            end
            points[#points + 1] = { point, relative, relativePoint, x, y }
        end
    end
    scrollbar:ClearAllPoints()
    for _, point in ipairs(points) do
        scrollbar:SetPoint(unpack(point))
    end
end

function ScrollContent:Create(scroll, width, height, padding)
    padding = padding == nil and CONTENT_PADDING or padding
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width or 1, height or 1)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnSizeChanged", function(_, newWidth)
        content:SetWidth(math.max(1, newWidth))
    end)
    InsetScrollbar(scroll, padding)
    return content
end
