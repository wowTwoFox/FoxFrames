local addonName, addon = ...

local FF = assert(FoxFrames)
local DB, Utils = addon.DB, addon.Utils
local Blizzard = addon.Blizzard
local FormRows, ScrollContent = addon.FormRows, addon.ScrollContent
local CollapsibleSection, PreviewUnitFrame = addon.CollapsibleSection, addon.PreviewUnitFrame
local Editor = {}
addon.PositionEditor = Editor

local PREVIEW_SCALE = 3
local PREVIEW_HEIGHT = 200
local PREVIEW_BORDER_OUTSET = PreviewUnitFrame.BORDER_OUTSET
local PREVIEW_CONTROLS_HEIGHT = 102
local SELECTION_CONTROLS_HEIGHT = 68

local function LayoutPreviewOptions(editor)
    local mock, canvas = editor.MockFrame, editor.Canvas
    local previousScale = math.min(2.9, 320 / mock:GetWidth(), 200 / mock:GetHeight())
    local previousControlsTop = 8 + 230 / 2 + 16 + mock:GetHeight() * previousScale / 2
    local _, _, _, _, canvasTop = canvas:GetPoint(1)
    local previewBottom = -canvasTop + (mock:GetHeight() + 2 * PREVIEW_BORDER_OUTSET) * editor.previewScale
    local headerOffset = CollapsibleSection.HEADER_HEIGHT + CollapsibleSection.VERTICAL_PADDING
    local top = math.max(previousControlsTop - headerOffset, previewBottom + 16)
    local width = math.max(1, canvas:GetWidth())
    local height = editor.PreviewSection:Layout(editor.PositionPage, top, width,
        PREVIEW_CONTROLS_HEIGHT, ScrollContent.CONTENT_PADDING)
    editor.SelectionSection:Layout(editor.PositionPage, top + height, width,
        SELECTION_CONTROLS_HEIGHT, ScrollContent.CONTENT_PADDING)
end

local elements = { name = true, statusText = true, roleIcon = true, healthBar = true, resourceBar = true }
local draggableElements = { name = true, statusText = true }
local insidePoints = {
    TOP = { START = "TOPLEFT", MIDDLE = "TOP", END = "TOPRIGHT" },
    MIDDLE = { START = "LEFT", MIDDLE = "CENTER", END = "RIGHT" },
    BOTTOM = { START = "BOTTOMLEFT", MIDDLE = "BOTTOM", END = "BOTTOMRIGHT" },
}
local choices = {
    mode = { values = { "CUSTOM", "BLIZZARD" }, labels = { CUSTOM = "Custom", BLIZZARD = "Follow Edit Mode" } },
    target = { values = { "FRAME", "HEALTHBAR" },
        labels = { FRAME = "Unit Frame", HEALTHBAR = "Health Bar" } },
    inside = { values = { "TOP", "MIDDLE", "BOTTOM" }, labels = { TOP = "Top", MIDDLE = "Middle", BOTTOM = "Bottom" } },
    insideAlign = { values = { "START", "MIDDLE", "END" }, labels = { START = "Left", MIDDLE = "Center", END = "Right" } },
    color = { values = { "DEFAULT", "CLASS", "CUSTOM" }, labels = { DEFAULT = "Default", CLASS = "Class Color", CUSTOM = "Custom" } },
    element = {
        values = { "name", "statusText", "healthBar", "resourceBar" },
        labels = { [""] = "Select an item", name = "Player Name", statusText = "Status Text",
            roleIcon = "Role Icon", healthBar = "Health Bar", resourceBar = "Resource Bar" },
    },
}

local roleIconSettings = {
    { role = "TANK", key = "showTankRoleIcon", label = "Show Tank Role Icon" },
    { role = "HEALER", key = "showHealerRoleIcon", label = "Show Healer Role Icon" },
    { role = "DAMAGER", key = "showDPSRoleIcon", label = "Show DPS Role Icon" },
}
local texturePath = "profile.partyFrame.healthBar.texture"
local textureModePath = "profile.partyFrame.healthBar.textureMode"
local textureModeChoices = {
    values = { "BLIZZARD", "CLASS", "CUSTOM" },
    labels = { BLIZZARD = "Blizzard", CLASS = "Class Textures", CUSTOM = "Custom" },
}

local function IsClassAvailable(class)
    return not addon.ClientFlavor.isForever or class.availableOnForever
end

local function GetClassTextureOwner(path)
    if type(path) ~= "string" then return nil end
    local filename = path:match("HealthBars\\([^\\]+)$")
    if not filename then return nil end
    for _, class in ipairs(DB.CLASS_TEXTURES) do
        local stem = "class-" .. class.suffix
        if filename == stem .. ".tga" or filename:sub(1, #stem + 1) == stem .. "-" then
            return class
        end
    end
end

local function IsTextureAvailable(texture)
    local class = GetClassTextureOwner(texture.path)
    return not class or IsClassAvailable(class)
end

local function RoleIconPath(setting)
    return "profile.partyFrame.roleIcons." .. setting.key
end

local function ElementChoices(editor)
    local values = { "name", "statusText", "healthBar", "resourceBar" }
    if editor.RoleIcon and editor.RoleIcon:GetChecked() then
        values[#values + 1] = "roleIcon"
    end
    return { values = values, labels = choices.element.labels }
end

local function Path(element, key)
    return "profile.partyFrame." .. element .. (key and "." .. key or "")
end

local function Settings(element)
    return DB.storage:GetValuesTableAtPath(Path(element))
end

local function Write(element, key, value)
    if not DB.storage:SetValue(Path(element, key), value) then
        FF:Print("Could not save text placement settings.")
        return false
    end
    return true
end

local function Nearest(a, b, c, first, middle, last)
    if a <= b and a <= c then return first, a end
    if b <= c then return middle, b end
    return last, c
end

-- Rectangles are in each frame's coordinates; normalize them to the anchor's scale.
function Editor.FindDropSlot(anchor, target, left, top, width, height, copyScale)
    if target ~= "FRAME" and target ~= "HEALTHBAR" then return end
    local x, y, w, h = anchor:GetRect()
    local scale = anchor:GetEffectiveScale()
    if not x or not y or not w or not h or w <= 0 or h <= 0 or not scale or scale <= 0
        or not left or not top or not width or not height or width <= 0 or height <= 0
        or not copyScale or copyScale <= 0 then return end
    local ratio = copyScale / scale
    local l, t = left * ratio, top * ratio
    local r, b = l + width * ratio, t - height * ratio
    local right, upper = x + w, y + h
    if r < x or l > right or t < y or b > upper then return end
    return {
        alignment = Nearest(math.abs(l - x), math.abs((l + r - x - right) / 2),
            math.abs(r - right), "START", "MIDDLE", "END"),
        position = Nearest(math.abs(b - y), math.abs((b + t - y - upper) / 2),
            math.abs(t - upper), "BOTTOM", "MIDDLE", "TOP"),
    }
end

function Editor:ApplySlot(element, target, position, alignment)
    local valid = draggableElements[element] and (target == "FRAME" or target == "HEALTHBAR")
        and insidePoints[position] and insidePoints[position][alignment]
        and (element ~= "statusText" or alignment == "MIDDLE")
    if not valid then FF:Print("Invalid text placement slot."); return false end
    if Settings(element).placementMode ~= "CUSTOM" then
        FF:Print("This text follows Edit Mode and cannot be dragged.")
        return false
    end
    local saved = Write(element, "inside.position", position) and Write(element, "anchorTarget", target)
    if element == "name" then
        saved = saved and Write(element, "inside.align", alignment)
    end
    if not saved then
        FF:UpdateFrames("text position editor")
        self:Refresh()
        return false
    end
    self:Changed()
    return true
end

function Editor:Changed()
    FF:UpdateFrames("text position editor")
    addon.SettingsCommon:RefreshSettingsLayout()
end

local function Row(parent, label, y, labelWidth)
    local row, text, column = FormRows:CreateRow(parent, label, y, 0, labelWidth or 125)
    return row, column, text
end

local function Dropdown(column, options, current, onSelect)
    local available = {}
    local function RefreshChoices()
        local selected = type(options) == "function" and options() or options
        available.values, available.labels, available.scrollHeight = selected.values, selected.labels, selected.scrollHeight
    end
    available.refresh = RefreshChoices
    RefreshChoices()
    local update, dropdown = FormRows:CreateSingleSelectDropdown(column, available,
        function(value) return current() == value end, onSelect)
    return dropdown, function(value)
        RefreshChoices()
        update(value)
    end
end

local function Slider(column, min, max, step, suffix, onChange)
    return FormRows:CreateSlider(column, {
        min = min, max = max, step = step, suffix = suffix,
        formatter = step < 1 and function(value) return string.format("%d", math.floor(value * 100 + 0.5)) end or nil,
    }, onChange)
end

local function Guide(parent, vertical)
    local guide = {}
    for _, key in ipairs({ "core", "start", "finish" }) do guide[key] = parent:CreateTexture(nil, "OVERLAY") end
    guide.core:SetColorTexture(1, 0.15, 0.15, 0.9)
    local transparent, solid = CreateColor(1, 0.15, 0.15, 0), CreateColor(1, 0.15, 0.15, 0.9)
    local orientation = vertical and "VERTICAL" or "HORIZONTAL"
    guide.start:SetColorTexture(1, 1, 1, 1)
    guide.start:SetGradient(orientation, transparent, solid)
    guide.finish:SetColorTexture(1, 1, 1, 1)
    guide.finish:SetGradient(orientation, solid, transparent)
    return guide
end

local function MakeOverlay(parent, editor, element, region, bounds)
    local button = CreateFrame("Button", nil, parent)
    local highlight
    local barSelected = element == "healthBar" or element == "resourceBar"
    if rawget(_G, "EditModeSystemSelectionBaseMixin") then
        highlight = CreateFrame("Frame", nil, button, "EditModeSystemSelectionBaseTemplate")
        highlight:EnableMouse(false)
        highlight:SetToplevel(false)
        highlight:SetFrameStrata("DIALOG")
        for _, script in ipairs({ "OnMouseDown", "OnDragStart", "OnDragStop", "OnEnter", "OnLeave" }) do
            highlight:SetScript(script, nil)
        end
        highlight.UpdateLabelVisibility = function() end
        highlight.CheckShowInstructionalTooltip = function() end
        highlight:ShowSelected()
        if barSelected then
            if highlight.Center then
                highlight.Center:Hide()
            else
                Utils:Log("Bar selection glow has no center; using outline", element)
                highlight:Hide()
                highlight = nil
            end
        end
    end
    if not highlight then
        highlight = CreateFrame("Frame", nil, button)
        if not barSelected then
            local background = highlight:CreateTexture(nil, "BACKGROUND")
            background:SetAllPoints()
            background:SetColorTexture(0.04, 0.25, 0.6, 0.35)
        end
        for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local line = highlight:CreateTexture(nil, "OVERLAY")
            line:SetColorTexture(0.25, 0.65, 1, 0.85)
            if edge == "TOP" or edge == "BOTTOM" then
                line:SetHeight(0.7)
                line:SetPoint(edge .. "LEFT")
                line:SetPoint(edge .. "RIGHT")
            else
                line:SetWidth(0.7)
                line:SetPoint("TOP" .. edge)
                line:SetPoint("BOTTOM" .. edge)
            end
        end
    end
    highlight:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
    highlight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
    highlight:Hide()
    button.Highlight, button.element, button.region = highlight, element, region
    button:SetAllPoints(bounds)
    button:SetScript("OnClick", function() editor:Select(element) end)
    if draggableElements[element] then
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart", function() editor:StartDrag(element, button) end)
        button:SetScript("OnDragStop", function() editor:StopDrag() end)
    end
    return button
end

local function Anchor(editor, target)
    if target == "FRAME" then return editor.MockFrame end
    return editor.MockFrame.healthBar
end

local function Placement(settings, target, position, alignment)
    local layout = settings.inside
    local v = Utils:ClampInteger(layout.verticalPadding, -10, 40, 2)
    local h = Utils:ClampInteger(layout.horizontalPadding, -10, 40, 2)
    local point = insidePoints[position][alignment]
    local x = alignment == "START" and h or alignment == "END" and -h or 0
    local y = position == "TOP" and -v or position == "BOTTOM" and v or 0
    return point, point, x, y
end

function Editor:Select(element)
    if not elements[element] then return end
    if element == "roleIcon" and not (self.RoleIcon and self.RoleIcon:GetChecked()) then return end
    if element == "statusText" and self.selected ~= element then
        self.target = Utils:SanitizeOption(Settings(element).anchorTarget, DB.FRAME_ANCHOR_TARGETS) or "HEALTHBAR"
    end
    self.selected = element
    self:Refresh()
end

function Editor:StartDrag(element, source)
    if not draggableElements[element] or Settings(element).placementMode ~= "CUSTOM" then return end
    if element == "statusText" and self.selected ~= element then self:Select(element) end
    local region = source.region
    local left, top = region:GetLeft(), region:GetTop()
    local width, height, scale = region:GetWidth(), region:GetHeight(), region:GetEffectiveScale()
    local copyScale = self.DragCopy:GetEffectiveScale()
    local anchor = Anchor(self, self.target)
    local x, y, w, h = anchor:GetRect()
    if not left or not top or not width or not height or width <= 0 or height <= 0
        or not scale or scale <= 0 or not copyScale or copyScale <= 0
        or not x or not y or not w or not h or w <= 0 or h <= 0 then
        FF:Print("The preview is not ready to drag.")
        return
    end
    self:Select(element)
    self.dragElement, self.dragTarget, self.dragSource = element, self.target, source
    self.TargetDropdown:SetEnabled(false)
    self.ElementDropdown:SetEnabled(false)
    self.RoleIcon:SetEnabled(false)
    self.PowerBar:SetEnabled(false)
    self.otherOverlay = element == "name" and self.statusOverlay or self.nameOverlay
    self.otherAlpha = self.otherOverlay:GetAlpha()
    self.otherOverlay:SetAlpha(self.otherAlpha * 0.25)
    self.otherRegionAlpha = self.otherOverlay.region:GetAlpha()
    self.otherOverlay.region:SetAlpha(self.otherRegionAlpha * 0.25)
    local ratio = scale / copyScale
    left, top, width, height = left * ratio, top * ratio, width * ratio, height * ratio
    local text = region:GetText()
    local font, fontSize, flags = region:GetFont()
    local r, g, b, a = region:GetTextColor()
    for _, copy in ipairs({ self.DragCopy, self.PlacementGhost }) do
        copy:SetSize(width, height)
        copy.Text:SetFont(font, fontSize, flags)
        copy.Text:SetText(text)
        copy.Text:SetTextColor(r, g, b, a)
        copy.Text:SetAlpha(region:GetAlpha())
        copy.Text:SetJustifyH(region:GetJustifyH())
        copy.Text:SetJustifyV(region:GetJustifyV())
    end
    self.DragCopy:Show()
    local cx, cy = GetCursorPosition()
    self.dragOffsetX, self.dragOffsetY = left - cx / copyScale, top - cy / copyScale
    self:UpdateDrag()
end

function Editor:UpdatePinPreview(slot)
    local preview, ghost = self.PinPreview, self.PlacementGhost
    if not slot then preview:Hide(); ghost:Hide(); return end
    local anchor = Anchor(self, self.dragTarget)
    local point, relativePoint, x, y = Placement(Settings(self.dragElement), self.dragTarget, slot.position, slot.alignment)
    ghost:ClearAllPoints()
    if self.dragElement == "statusText" then
        local prefix = slot.position == "MIDDLE" and "" or slot.position
        local horizontal = FF:GetStatusTextHorizontalPadding(anchor, Settings("statusText").inside.horizontalPadding)
        ghost:SetPoint(prefix .. "LEFT", anchor, prefix .. "LEFT", horizontal, y)
        ghost:SetPoint(prefix .. "RIGHT", anchor, prefix .. "RIGHT", -horizontal, y)
    else
        ghost:SetPoint(point, anchor, relativePoint, x, y)
    end
    ghost:Show()
    preview:ClearAllPoints()
    preview:SetAllPoints(anchor)
    local suffix = relativePoint:find("LEFT") and "LEFT" or relativePoint:find("RIGHT") and "RIGHT" or ""
    local prefix = relativePoint:find("TOP") and "TOP" or relativePoint:find("BOTTOM") and "BOTTOM" or ""
    preview.Vertical.core:ClearAllPoints()
    preview.Vertical.core:SetPoint("TOP", anchor, "TOP" .. suffix)
    preview.Vertical.core:SetPoint("BOTTOM", anchor, "BOTTOM" .. suffix)
    preview.Horizontal.core:ClearAllPoints()
    preview.Horizontal.core:SetPoint("LEFT", anchor, prefix .. "LEFT")
    preview.Horizontal.core:SetPoint("RIGHT", anchor, prefix .. "RIGHT")
    preview:Show()
end

function Editor:UpdateDrag()
    if not self.dragElement then return end
    local copy = self.DragCopy
    local left, bottom = self.MockFrame:GetLeft(), self.MockFrame:GetBottom()
    local scale = copy:GetEffectiveScale()
    if not left or not bottom or not scale or scale <= 0 then self:UpdatePinPreview(nil); return end
    local x, y = GetCursorPosition()
    local copyLeft, copyTop = x / scale + self.dragOffsetX, y / scale + self.dragOffsetY
    copy:ClearAllPoints()
    copy:SetPoint("TOPLEFT", self.MockFrame, "BOTTOMLEFT", copyLeft - left, copyTop - bottom)
    local slot = self.FindDropSlot(Anchor(self, self.dragTarget), self.dragTarget,
        copyLeft, copyTop, copy:GetWidth(), copy:GetHeight(), scale)
    if slot and self.dragElement == "statusText" then slot.alignment = "MIDDLE" end
    self:UpdatePinPreview(slot)
    return slot
end

function Editor:RestoreDrag()
    if self.DragCopy then self.DragCopy:Hide() end
    if self.PlacementGhost then self.PlacementGhost:Hide() end
    if self.PinPreview then self.PinPreview:Hide() end
    if self.otherOverlay then self.otherOverlay:SetAlpha(self.otherAlpha) end
    if self.otherOverlay then self.otherOverlay.region:SetAlpha(self.otherRegionAlpha) end
    if self.TargetDropdown then self.TargetDropdown:SetEnabled(true) end
    if self.ElementDropdown then self.ElementDropdown:SetEnabled(true) end
    if self.RoleIcon then self.RoleIcon:SetEnabled(true) end
    if self.PowerBar then self.PowerBar:SetEnabled(true) end
    self.dragElement, self.dragTarget, self.dragSource, self.otherOverlay = nil, nil, nil, nil
end

function Editor:StopDrag()
    if not self.dragElement then return end
    local element, target = self.dragElement, self.dragTarget
    local slot = self:UpdateDrag()
    self:RestoreDrag()
    if not slot or not self:ApplySlot(element, target, slot.position, slot.alignment) then
        self:Refresh()
    end
end

local function MakeMock(parent)
    local mock = PreviewUnitFrame:Create(parent)
    mock._ffPositionEditorPreview = true
    mock.statusText = mock.healthBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mock.statusText:SetText("100%")
    mock.statusText:SetTextColor(0.6, 0.6, 0.6)
    mock.roleIcon:Hide()
    for _, element in ipairs({ "name", "statusText" }) do
        local region = mock[element]
        region._ffPreviewDefaultFont = { region:GetFont() }
        region._ffPreviewDefaultColor = { region:GetTextColor() }
        region._ffPreviewDefaultAlpha = region:GetAlpha()
        region._ffPreviewDefaultJustifyH = region:GetJustifyH()
        region._ffPreviewDefaultJustifyV = region:GetJustifyV()
    end
    function mock:updateAllSetupFunc()
        local real = addon.Blizzard:GetFrames()[1]
        for _, element in ipairs({ "name", "statusText" }) do
            local region = self[element]
            region:ClearAllPoints()
            local copied = false
            local justify = "CENTER"
            local source = real and real[element]
            if element == "name" and source and Settings(element).placementMode == "BLIZZARD" then
                local ok, err = pcall(function()
                    local sourceJustify = source:GetJustifyH()
                    if not (issecretvalue and issecretvalue(sourceJustify))
                        and (sourceJustify == "LEFT" or sourceJustify == "CENTER" or sourceJustify == "RIGHT") then
                        justify = sourceJustify
                    end
                    for index = 1, source:GetNumPoints() do
                        local point, target, relativePoint, x, y = source:GetPoint(index)
                        if (issecretvalue and (issecretvalue(point) or issecretvalue(target)
                            or issecretvalue(relativePoint) or issecretvalue(x) or issecretvalue(y))) then
                            break
                        end
                        local relative = target == real and self or target == real.healthBar and self.healthBar
                            or target == real.roleIcon and self.roleIcon
                            or target == real.name and self.name
                        if relative then
                            region:SetPoint(point, relative, relativePoint, x, y)
                            copied = true
                        end
                    end
                end)
                if not ok then Utils:Log("Could not copy Edit Mode text placement for preview", err) end
            end
            if not copied then
                if element == "statusText" then
                    local y = self:GetHeight() / 3 - 2
                    region:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 3, y)
                    region:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -3, y)
                else
                    region:SetPoint("TOP", self.healthBar, "TOP", 0, -2)
                end
            end
            region:SetJustifyH(justify)
        end
    end
    mock:updateAllSetupFunc()
    return mock
end

local function MatchTextMetrics(region, source, element, mock)
    local font, size, flags = unpack(region._ffPreviewDefaultFont)
    if element == "statusText" then
        local cached = Settings(element).previewBaseFontSize
        if not (issecretvalue and issecretvalue(cached)) and type(cached) == "number" and cached > 0 then
            size = cached
        end
    end
    local width, height, sourceHidden
    region:SetJustifyH(region._ffPreviewDefaultJustifyH)
    region:SetJustifyV(region._ffPreviewDefaultJustifyV)
    if source then
        local ok, err = pcall(function()
            local sourceFont, sourceSize, sourceFlags = source:GetFont()
            if not (issecretvalue and (issecretvalue(sourceFont) or issecretvalue(sourceSize)
                or issecretvalue(sourceFlags)))
                and type(sourceFont) == "string" and type(sourceSize) == "number" and sourceSize > 0 then
                font, size, flags = sourceFont, sourceSize, sourceFlags
                if not (issecretvalue and (issecretvalue(source._ffLastFontSize)
                    or issecretvalue(source._ffBaseFontSize)))
                    and source._ffLastFontSize == sourceSize and type(source._ffBaseFontSize) == "number"
                    and source._ffBaseFontSize > 0 then
                    size = source._ffBaseFontSize
                end
                if element == "statusText" then DB:RememberStatusTextFontSize(size) end
            end
            if element ~= "statusText" then
                local sourceWidth = source:GetWidth()
                if not (issecretvalue and issecretvalue(sourceWidth))
                    and type(sourceWidth) == "number" and sourceWidth > 0 then width = sourceWidth end
            end
            local sourceHeight = source:GetHeight()
            if not (issecretvalue and issecretvalue(sourceHeight))
                and type(sourceHeight) == "number" and sourceHeight > 0 then height = sourceHeight end
            if element == "statusText" then
                local shown = source:IsShown()
                if not (issecretvalue and issecretvalue(shown)) then sourceHidden = shown == false end
            end
            local horizontal, vertical = source:GetJustifyH(), source:GetJustifyV()
            if not (issecretvalue and issecretvalue(horizontal))
                and (horizontal == "LEFT" or horizontal == "CENTER" or horizontal == "RIGHT") then
                region:SetJustifyH(horizontal)
            end
            if not (issecretvalue and issecretvalue(vertical))
                and (vertical == "TOP" or vertical == "MIDDLE" or vertical == "BOTTOM") then
                region:SetJustifyV(vertical)
            end
        end)
        if not ok then Utils:Log("Could not copy live text metrics for preview", element, err) end
    end
    if region:SetFont(font, size, flags) == false then
        Utils:Log("ERROR: could not set preview text font", element)
    end
    region._ffBaseFontSize, region._ffLastFontSize = nil, nil
    if element == "statusText" then
        local settings = Settings(element)
        local anchor = settings.anchorTarget == "FRAME" and mock or mock.healthBar
        local inset = settings.placementMode == "CUSTOM"
            and (anchor == mock and 0 or 1) + FF:GetStatusTextHorizontalPadding(anchor, settings.inside.horizontalPadding)
            or 3
        width = math.max(1, mock:GetWidth() - inset * 2)
    end
    region:SetWidth(width or 0)
    if element == "statusText" then
        region:SetHeight(0)
        local textHeight = math.max(1, region:GetStringHeight())
        if not height or (sourceHidden and height < textHeight) then height = textHeight end
    end
    region:SetHeight(height or 0)
    return width, height
end

local function MatchDefaultTextColor(region, source, element)
    local r, g, b, a = unpack(region._ffPreviewDefaultColor)
    if source and element ~= "statusText" then
        local ok, sr, sg, sb, sa = pcall(source.GetTextColor, source)
        if not ok then
            Utils:Log("Could not read live text color for preview", element, sr)
        elseif not (issecretvalue and (issecretvalue(sr) or issecretvalue(sg)
            or issecretvalue(sb) or issecretvalue(sa)))
            and type(sr) == "number" and type(sg) == "number" and type(sb) == "number"
            and type(sa) == "number" then
            r, g, b, a = sr, sg, sb, sa
        end
    end
    region:SetTextColor(r, g, b, a)
end

local function CreateTextCopy(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame.Text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.Text:SetAllPoints()
    frame:Hide()
    return frame
end

function Editor:Create()
    local frame = addon.Panel:Create(UIParent, "Fox Frames",
        "Interface\\AddOns\\" .. addonName .. "\\Assets\\foxframes-editor-icon.png",
        "FoxFramesPositionEditorFrame")
    frame:SetSize(399, 609)
    frame:SetPoint("CENTER", UIParent, "CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetClampRectInsets(0, 43, 0, 0)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame.TitleContainer:EnableMouse(true)
    frame.TitleContainer:RegisterForDrag("LeftButton")
    frame.TitleContainer:SetScript("OnDragStart", function()
        frame:StartMoving()
        self.movingWindow = true
    end)
    frame.TitleContainer:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self.movingWindow = nil
    end)
    frame:Hide()
    self.Frame = frame
    local specialFrames = rawget(_G, "UISpecialFrames")
    if type(specialFrames) == "table" then specialFrames[#specialFrames + 1] = "FoxFramesPositionEditorFrame" end

    local positionPage = CreateFrame("Frame", nil, frame.Inset)
    positionPage:SetAllPoints(frame.Inset)
    self.PositionPage = positionPage
    local settingsPage = CreateFrame("Frame", nil, frame.Inset)
    settingsPage:SetAllPoints(frame.Inset)
    self.GeneralSettingsPage = settingsPage
    addon.FramesSettings:Create(settingsPage)
    self.Tabs = {}
    local previous
    for _, info in ipairs({
        { "settings", "Settings", "Interface\\AddOns\\" .. addonName .. "\\Assets\\settings-tab.png" },
        { "positions", "Editor", "Interface\\AddOns\\" .. addonName .. "\\Assets\\positions-tab.png" },
    }) do
        local id, label, texture = info[1], info[2], info[3]
        local tab = CreateFrame("Frame", nil, frame, "LargeSideTabButtonTemplate")
        if previous then
            tab:SetPoint("TOP", previous, "BOTTOM", 0, -3)
        else
            tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -28)
        end
        tab.activeAtlas = "icon_trackedbuffs"
        tab.inactiveAtlas = tab.activeAtlas
        tab.tooltipText = label
        tab.texture = texture
        tab:EnableMouse(true)
        tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
            if button == "LeftButton" and upInside then self:SelectTab(id) end
        end)
        self.Tabs[id] = tab
        previous = tab
    end

    local canvas = CreateFrame("Frame", nil, positionPage)
    local topPadding = ScrollContent.TOP_INSET + ScrollContent.CONTENT_PADDING
    canvas:SetPoint("TOPLEFT", positionPage, "TOPLEFT", ScrollContent.CONTENT_PADDING, -topPadding)
    canvas:SetPoint("TOPRIGHT", positionPage, "TOPRIGHT", -ScrollContent.CONTENT_PADDING, -topPadding)
    canvas:SetHeight(PREVIEW_HEIGHT)
    self.Canvas = canvas
    local mock = MakeMock(canvas)
    mock:SetPoint("TOP", canvas, "TOP", 0, -PREVIEW_BORDER_OUTSET)
    self.MockFrame = mock
    self.NameBounds = CreateFrame("Frame", nil, mock)
    self.StatusBounds = CreateFrame("Frame", nil, mock)
    self.nameOverlay = MakeOverlay(canvas, self, "name", mock.name, self.NameBounds)
    self.statusOverlay = MakeOverlay(canvas, self, "statusText", mock.statusText, self.StatusBounds)
    self.roleIconOverlay = MakeOverlay(canvas, self, "roleIcon", mock.roleIcon.Texture, mock.roleIcon.Texture)
    self.healthBarOverlay = MakeOverlay(canvas, self, "healthBar", mock.healthBar, mock.healthBar)
    self.resourceBarOverlay = MakeOverlay(canvas, self, "resourceBar", mock.powerBar, mock.powerBar)
    self.DragCopy = CreateTextCopy(mock)
    self.PlacementGhost = CreateTextCopy(mock)
    self.PlacementGhost:SetFrameLevel(mock:GetFrameLevel() + 60)
    self.DragCopy:SetFrameLevel(mock:GetFrameLevel() + 61)
    self.PlacementGhost:SetAlpha(0.45)
    local pin = CreateFrame("Frame", nil, canvas)
    pin:SetFrameLevel(mock:GetFrameLevel() + 50)
    pin.Background = pin:CreateTexture(nil, "BACKGROUND")
    pin.Background:SetAllPoints()
    pin.Background:SetColorTexture(1, 0.82, 0, 0.25)
    pin.Vertical, pin.Horizontal = Guide(pin, true), Guide(pin, false)
    pin.Vertical.core:SetWidth(2)
    pin.Vertical.start:SetSize(2, 24)
    pin.Vertical.start:SetPoint("TOP", pin.Vertical.core, "BOTTOM")
    pin.Vertical.finish:SetSize(2, 24)
    pin.Vertical.finish:SetPoint("BOTTOM", pin.Vertical.core, "TOP")
    pin.Horizontal.core:SetHeight(2)
    pin.Horizontal.start:SetSize(24, 2)
    pin.Horizontal.start:SetPoint("RIGHT", pin.Horizontal.core, "LEFT")
    pin.Horizontal.finish:SetSize(24, 2)
    pin.Horizontal.finish:SetPoint("LEFT", pin.Horizontal.core, "RIGHT")
    pin:Hide()
    self.PinPreview = pin

    local section = CollapsibleSection:Create(positionPage, "Preview Options", function()
        LayoutPreviewOptions(self)
    end)
    self.PreviewSection = section
    local controls = CreateFrame("Frame", nil, section.Content)
    controls:SetPoint("TOP", section.Header, "BOTTOM", 0, -CollapsibleSection.VERTICAL_PADDING)
    controls:SetSize(360, PREVIEW_CONTROLS_HEIGHT)
    self.PreviewControls = controls
    local _, column = Row(controls, "Preview role icon", 0, 150)
    local _, role = FormRows:CreateCheckbox(column, function(checked)
        mock.roleIcon:SetShown(checked)
        if not checked and self.selected == "roleIcon" then
            self.selected = "name"
        end
        self:Refresh()
    end)
    role:SetChecked(false)
    self.RoleIcon = role
    _, column = Row(controls, "Preview resource bar", 34, 150)
    local _, power = FormRows:CreateCheckbox(column, function() self:Refresh() end)
    power:SetChecked(true)
    self.PowerBar = power
    local classChoices = { values = {}, labels = {} }
    for _, class in ipairs(DB.CLASS_TEXTURES) do
        if IsClassAvailable(class) then
            classChoices.values[#classChoices.values + 1] = class.token
            classChoices.labels[class.token] = class.name
        end
    end
    self.previewClassToken = Blizzard:GetClassTokenForUnit("player")
    if not classChoices.labels[self.previewClassToken] then
        self.previewClassToken = classChoices.values[1]
    end
    _, column = Row(controls, "Preview class", 68)
    self.PreviewClassDropdown, self.UpdatePreviewClassDropdown = Dropdown(column, classChoices,
        function() return self.previewClassToken end, function(value)
            self.previewClassToken = value
            self:Refresh()
        end)
    local selectionSection = CollapsibleSection:Create(positionPage, "Selection", function()
        LayoutPreviewOptions(self)
    end)
    self.SelectionSection = selectionSection
    local selectionControls = CreateFrame("Frame", nil, selectionSection.Content)
    selectionControls:SetPoint("TOP", selectionSection.Header, "BOTTOM", 0, -CollapsibleSection.VERTICAL_PADDING)
    selectionControls:SetSize(360, SELECTION_CONTROLS_HEIGHT)
    self.SelectionControls = selectionControls
    local elementRow
    elementRow, column = Row(selectionControls, "Selected item", 0)
    self.ElementRow = elementRow
    self.ElementDropdown, self.UpdateElementDropdown = Dropdown(column, function()
        return ElementChoices(self)
    end,
        function() return self.selected end, function(value) self:Select(value) end)
    local targetRow
    targetRow, column = Row(selectionControls, "Drag frame", 34)
    self.TargetRow = targetRow
    self.TargetDropdown, self.UpdateTargetDropdown = Dropdown(column, choices.target,
        function() return self.target end, function(value) self.target = value; self:Refresh() end)

    local panel = addon.Panel:Create(frame, "Element Settings", "Interface\\Icons\\INV_Misc_Gear_01")
    ButtonFrameTemplate_HidePortrait(panel)
    ButtonFrameTemplate_HideAttic(panel)
    panel:SetSize(360, 605)
    panel:SetFrameLevel(frame:GetFrameLevel() + 5)
    panel:SetClampedToScreen(true)
    panel:Hide()
    panel.CloseButton:SetScript("OnClick", function()
        self:RestoreDrag()
        self.selected = nil
        self:Refresh()
    end)
    self.SettingsPanel = panel
    self:CreateSettings(panel.Inset)
    local resourceEvents = CreateFrame("Frame", nil, frame)
    self.ResourceEvents = resourceEvents
    resourceEvents:RegisterEvent("CVAR_UPDATE")
    resourceEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
    resourceEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    resourceEvents:SetScript("OnEvent", function(_, event, name)
        if self.selected ~= "resourceBar" then return end
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            self:Refresh()
        elseif event == "CVAR_UPDATE" and type(name) == "string" then
            name = name:lower()
            if name == "raidframesdisplaypowerbars" or name == "raidframesdisplayonlyhealerpowerbars" then
                self:Refresh()
            end
        end
    end)
    canvas:HookScript("OnSizeChanged", function()
        if frame:IsShown() then self:Refresh() end
    end)
    frame:SetScript("OnShow", function()
        if addon.Quickbar then addon.Quickbar:UpdateActive() end
        self:Refresh()
    end)
    frame:SetScript("OnUpdate", function()
        if self.movingWindow then self:UpdateSettingsPosition() end
        self:UpdateDrag()
    end)
    frame:SetScript("OnHide", function()
        if addon.Quickbar then addon.Quickbar:UpdateActive() end
        if self.movingWindow then
            frame:StopMovingOrSizing()
            self.movingWindow = nil
        end
        self:RestoreDrag()
        panel:Hide()
    end)
end

function Editor:UpdateSettingsPosition()
    local left, right = self.Frame:GetLeft(), self.Frame:GetRight()
    if not left or not right then return end
    local rightSpace = UIParent:GetWidth() - right
    self.SettingsPanel:ClearAllPoints()
    if rightSpace >= 43 + 18 + 360 then
        self.SettingsPanel:SetPoint("TOPLEFT", self.Frame, "TOPRIGHT", 43 + 18, -4)
    else
        self.SettingsPanel:SetPoint("TOPRIGHT", self.Frame, "TOPLEFT", -18, -4)
    end
end

function Editor:SelectTab(tab)
    if tab ~= "settings" and tab ~= "positions" then return end
    if tab ~= self.activeTab then self:RestoreDrag() end
    self.activeTab = tab
    if addon.Quickbar then addon.Quickbar:UpdateActive() end
    if tab ~= "positions" then self.SettingsPanel:Hide() end
    self.GeneralSettingsPage:SetShown(tab == "settings")
    self.PositionPage:SetShown(tab == "positions")
    for id, button in pairs(self.Tabs) do
        button:SetChecked(id == tab)
        button.Icon:SetTexture(button.texture)
        button.Icon:SetSize(40, 40)
    end
    self:Refresh()
end

function Editor:CreateSettings(panel)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "ScrollFrameTemplate")
    ScrollContent:Layout(scroll, panel, true)
    local content = ScrollContent:Create(scroll, 300, 1)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(frame, delta)
        frame:SetVerticalScroll(math.max(0, math.min(frame:GetVerticalScrollRange(),
            frame:GetVerticalScroll() - delta * 40)))
    end)
    self.SettingsScroll, self.SettingsContent = scroll, content
    self.placementSection = CollapsibleSection:Create(content, "Placement", function() self:LayoutSettings() end)
    self.textSection = CollapsibleSection:Create(content, "Text", function() self:LayoutSettings() end)
    self.roleIconsSection = CollapsibleSection:Create(content, "Role Icon Visibility",
        function() self:LayoutSettings() end)
    self.healthBarSection = CollapsibleSection:Create(content, "Health Bar",
        function() self:LayoutSettings() end)
    self.classTextureSection = CollapsibleSection:Create(content, "Class Textures",
        function() self:LayoutSettings() end)
    self.resourceBarSection = CollapsibleSection:Create(content, "Resource Bar",
        function() self:LayoutSettings() end)
    self.placementHeader, self.textHeader = self.placementSection.Header, self.textSection.Header
    self.roleIcons = {}
    for index, setting in ipairs(roleIconSettings) do
        local roleSetting = setting
        local row, _, column = FormRows:CreateSettingsRow(self.roleIconsSection.Content, roleSetting.label,
            (index - 1) * 34, -12)
        local update, checkbox = FormRows:CreateCheckbox(column, function(checked)
            if not DB.storage:SetValue(RoleIconPath(roleSetting), checked) then
                FF:Print("Could not save role icon settings.")
                self:Refresh()
                return
            end
            FF:UpdateFrames("position editor role icon settings")
        end)
        self.roleIcons[roleSetting.role] = { row = row, update = update, checkbox = checkbox }
    end
    local healthRows = {}
    self.healthRows = healthRows
    local function HealthCheckbox(label, description, onToggle)
        local row, _, column = FormRows:CreateSettingsRow(self.healthBarSection.Content, label, 0, -12, 160, description)
        local update, checkbox = FormRows:CreateCheckbox(column, onToggle)
        healthRows[#healthRows + 1] = row
        return update, checkbox
    end
    self.UpdateClassColors, self.ClassColors = HealthCheckbox("Use Class Colors",
        "Change Blizzard's class color setting for raids and raid-style parties.", function(checked)
            BlizzardSettings:SetClassColorSetting(checked)
            self:Refresh()
        end)
    local textures = addon.SettingsCommon:GetTextures()
    local textureModeRow, _, textureModeColumn = FormRows:CreateSettingsRow(self.healthBarSection.Content,
        "Health Bar Texture", 0, -12, 160, "Choose Blizzard's texture, a texture matched to each unit's class, or a custom texture.")
    healthRows[#healthRows + 1] = textureModeRow
    self.TextureModeDropdown, self.UpdateTextureModeDropdown = Dropdown(textureModeColumn, textureModeChoices,
        function() return DB:GetHealthBarTextureMode() end, function(mode)
            if mode == "CUSTOM" then
                local path = DB.storage:GetValueAtPath(texturePath)
                if type(path) ~= "string" or path == "" then
                    if not DB.storage:SetValue(texturePath, textures[1].path) then
                        FF:Print("Could not save " .. texturePath .. ".")
                        self:Refresh()
                        return
                    end
                end
            end
            if not DB.storage:SetValue(textureModePath, mode) then
                FF:Print("Could not save " .. textureModePath .. ".")
                self:Refresh()
                return
            end
            FF:UpdateFrames("editor health bar settings")
        end)
    local textureChoices = { values = {}, labels = {}, scrollHeight = 320 }
    for _, texture in ipairs(textures) do
        if IsTextureAvailable(texture) then
            textureChoices.values[#textureChoices.values + 1] = texture.path
            textureChoices.labels[texture.path] = texture.name
        end
    end
    self.TextureChoices = textureChoices
    local textureRow, _, textureColumn = FormRows:CreateSettingsRow(self.healthBarSection.Content,
        "Custom Texture", 0, -12, 160)
    healthRows[#healthRows + 1] = textureRow
    self.TextureRow = textureRow
    self.TextureDropdown, self.UpdateTextureDropdown = Dropdown(textureColumn, textureChoices,
        function() return DB.storage:GetValueAtPath(texturePath) end, function(value)
            if not DB.storage:SetValue(texturePath, value) then
                FF:Print("Could not save " .. texturePath .. ".")
                self:Refresh()
                return
            end
            FF:UpdateFrames("editor health bar settings")
        end)
    self.classTextureSettings = {}
    for _, class in ipairs(DB.CLASS_TEXTURES) do
        if IsClassAvailable(class) then
            local classTextureChoices = { values = {}, labels = {} }
            for _, texture in ipairs(textures) do
                local owner = GetClassTextureOwner(texture.path)
                if owner and owner.token == class.token then
                    classTextureChoices.values[#classTextureChoices.values + 1] = texture.path
                    classTextureChoices.labels[texture.path] = texture.name
                end
            end

            local setting = {
                class = class,
                path = "profile.partyFrame.healthBar.classTextures." .. class.token,
            }
            local row, _, column = FormRows:CreateSettingsRow(self.classTextureSection.Content,
                class.name, 0, -12, 160)
            setting.row = row
            setting.dropdown, setting.update = Dropdown(column, classTextureChoices,
                function() return DB.storage:GetStringAtPath(setting.path) end, function(value)
                    if not DB.storage:SetValue(setting.path, value) then
                        FF:Print("Could not save " .. setting.path .. ".")
                        self:Refresh()
                        return
                    end
                    self.previewClassToken = class.token
                    FF:UpdateFrames("editor class texture settings")
                end)
            self.classTextureSettings[#self.classTextureSettings + 1] = setting
        end
    end
    self.defaultTexture = textures[1].path
    self.resourceRows = {}
    for _, setting in ipairs({
        { key = "all", healersOnly = false, label = "Show Resource Bars",
            description = "Change Blizzard's resource bar visibility for raids and raid-style parties." },
        { key = "healers", healersOnly = true, label = "Healers Only",
            description = "Show resource bars only for healers when resource bars are enabled." },
    }) do
        local option = setting
        local row, _, column = FormRows:CreateSettingsRow(self.resourceBarSection.Content,
            option.label, 0, option.healersOnly and 4 or -12, 160, option.description)
        local update, checkbox = FormRows:CreateCheckbox(column, function(checked)
            if InCombatLockdown and InCombatLockdown() then
                FF:Print("Leave combat before changing resource bar settings.")
            elseif not BlizzardSettings:SetResourceBarSetting(option.healersOnly, checked) then
                FF:Print("Could not change Blizzard's resource bar setting.")
            end
            self:Refresh()
        end)
        self.resourceRows[option.key] = { row = row, update = update, checkbox = checkbox }
    end
    self.resourceUnavailableRow = FormRows:CreateSettingsRow(self.resourceBarSection.Content,
        "Blizzard setting unavailable", 0, -12, 220)
    self.resourceCombatRow = FormRows:CreateSettingsRow(self.resourceBarSection.Content,
        "Leave combat to change settings", 0, -12, 220)
    local section = self.placementSection
    local function Current(key)
        return DB.storage:GetValueAtPath(Path(self.selected, key))
    end
    local function Set(key, value)
        if Write(self.selected, key, value) then self:Changed() end
    end
    local function AddDropdown(label, y, options, current, onSelect)
        local row, text, column = FormRows:CreateSettingsRow(section.Content, label, y, -12)
        local button, update = Dropdown(column, options, current, onSelect)
        return { row = row, text = text, button = button, update = update, current = current }
    end
    self.modeRow = AddDropdown("Mode", 32, choices.mode, function() return Current("placementMode") end,
        function(value) Set("placementMode", value) end)
    self.anchorRow = AddDropdown("Anchor to", 64, choices.target,
        function() return Current("anchorTarget") end, function(value) Set("anchorTarget", value) end)
    local function LayoutKey(key)
        return "inside." .. key
    end
    self.positionRow = AddDropdown("Position", 96, choices.inside, function() return Current(LayoutKey("position")) end,
        function(value) Set(LayoutKey("position"), value) end)
    self.alignRow = AddDropdown("Align", 128, choices.insideAlign, function() return Current(LayoutKey("align")) end,
        function(value) Set(LayoutKey("align"), value) end)
    local function AddSlider(label, y, min, max, step, suffix, current, onChange)
        local row, _, column = FormRows:CreateSettingsRow(section.Content, label, y, -12)
        local update, slider = Slider(column, min, max, step, suffix, onChange)
        return { row = row, update = update, slider = slider, current = current }
    end
    self.verticalRow = AddSlider("Vertical Padding", 160, -10, 40, 1, "px",
        function() return Current(LayoutKey("verticalPadding")) end,
        function(value) Set(LayoutKey("verticalPadding"), Utils:ClampInteger(value, -10, 40, 2)) end)
    self.horizontalRow = AddSlider("Horizontal Padding", 192, -10, 40, 1, "px",
        function() return Current(LayoutKey("horizontalPadding")) end,
        function(value) Set(LayoutKey("horizontalPadding"), Utils:ClampInteger(value, -10, 40, 2)) end)
    section = self.textSection
    self.scaleRow = AddSlider("Font Scale", 264, 0.5, 2, 0.05, "%",
        function() return Current("fontScale") end,
        function(value) Set("fontScale", Utils:RoundToDecimals(value, 2, 1)) end)
    self.opacityRow = AddSlider("Opacity", 296, 0, 1, 0.01, "%",
        function() return Current("opacity") end, function(value) Set("opacity", Utils:SanitizeOpacity(value, 1)) end)
    self.colorRow = AddDropdown("Color", 328, choices.color, function() return Current("colorMode") end,
        function(value) Set("colorMode", value) end)
    local colorRow, _, colorColumn = FormRows:CreateSettingsRow(section.Content, "Custom Color", 0, -12)
    self.UpdateColorSwatch = FormRows:CreateColorSwatch(colorColumn, function()
        local element = self.selected
        local original = Utils:SanitizeColor(Settings(element).color, { r = 1, g = 1, b = 1 })
        local function Apply(r, g, b)
            if Write(element, "color", Utils:SanitizeColor({ r = r, g = g, b = b }, original)) then self:Changed() end
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = original.r, g = original.g, b = original.b, hasOpacity = false,
            swatchFunc = function() Apply(ColorPickerFrame:GetColorRGB()) end,
            cancelFunc = function(previous) Apply(previous.r, previous.g, previous.b) end,
        })
    end)
    self.colorSwatchRow = colorRow
    local lastWidth = content:GetWidth()
    content:HookScript("OnSizeChanged", function(_, width)
        if width ~= lastWidth then
            lastWidth = width
            self:LayoutSettings()
        end
    end)
    self:LayoutSettings()
end

function Editor:LayoutSettings()
    local content, scroll = self.SettingsContent, self.SettingsScroll
    if not self.selected then return end
    local padding = ScrollContent:GetContentPadding()
    local width = ScrollContent:GetContentWidth(content:GetWidth())
    local y = padding
    local roleIconSelected = self.selected == "roleIcon"
    local healthBarSelected = self.selected == "healthBar"
    local classTextureMode = healthBarSelected and DB:GetHealthBarTextureMode() == "CLASS"
    local resourceBarSelected = self.selected == "resourceBar"
    self.placementSection.Frame:SetShown(not roleIconSelected and not healthBarSelected and not resourceBarSelected)
    self.textSection.Frame:SetShown(not roleIconSelected and not healthBarSelected and not resourceBarSelected)
    self.roleIconsSection.Frame:SetShown(roleIconSelected)
    self.healthBarSection.Frame:SetShown(healthBarSelected)
    self.classTextureSection.Frame:SetShown(classTextureMode)
    self.resourceBarSection.Frame:SetShown(resourceBarSelected)
    if roleIconSelected then
        local sectionY = 0
        for _, setting in ipairs(roleIconSettings) do
            local row = self.roleIcons[setting.role].row
            row:SetShown(true)
            row:SetRowOffset(sectionY)
            sectionY = sectionY + 34
        end
        y = y + self.roleIconsSection:Layout(content, y, width, sectionY, padding)
    elseif healthBarSelected then
        local sectionY = 0
        local mode = DB:GetHealthBarTextureMode()
        for _, row in ipairs(self.healthRows) do
            local shown = row ~= self.TextureRow or mode == "CUSTOM"
            row:SetShown(shown)
            if shown then
                row:SetRowOffset(sectionY)
                sectionY = sectionY + 34
            end
        end
        y = y + self.healthBarSection:Layout(content, y, width, sectionY, padding)
        if classTextureMode then
            local classSectionY = 0
            for _, setting in ipairs(self.classTextureSettings) do
                setting.row:SetShown(true)
                setting.row:SetRowOffset(classSectionY)
                classSectionY = classSectionY + 34
            end
            y = y + self.classTextureSection:Layout(content, y, width, classSectionY, padding)
        end
    elseif resourceBarSelected then
        local sectionY = 0
        for _, key in ipairs({ "all", "healers" }) do
            local row = self.resourceRows[key].row
            row:SetShown(true)
            row:SetRowOffset(sectionY)
            sectionY = sectionY + 34
        end
        local unavailable = not BlizzardSettings:CanSetResourceBarSetting(false)
            or not BlizzardSettings:CanSetResourceBarSetting(true)
        self.resourceUnavailableRow:SetShown(unavailable)
        if unavailable then
            self.resourceUnavailableRow:SetRowOffset(sectionY)
            sectionY = sectionY + 34
        end
        local inCombat = InCombatLockdown and InCombatLockdown()
        self.resourceCombatRow:SetShown(inCombat and true or false)
        if inCombat then
            self.resourceCombatRow:SetRowOffset(sectionY)
            sectionY = sectionY + 34
        end
        y = y + self.resourceBarSection:Layout(content, y, width, sectionY, padding)
    else
        for _, group in ipairs({
            { self.placementSection, { self.modeRow, self.anchorRow, self.positionRow, self.alignRow,
                self.verticalRow, self.horizontalRow } },
            { self.textSection, { self.scaleRow, self.opacityRow, self.colorRow, { row = self.colorSwatchRow } } },
        }) do
            local section, rows = group[1], group[2]
            local sectionY = 0
            for _, item in ipairs(rows) do
                local shown = item.row ~= self.colorSwatchRow or Settings(self.selected).colorMode == "CUSTOM"
                if self.selected == "statusText" and item == self.alignRow then
                    shown = false
                end
                item.row:SetShown(shown)
                if shown then
                    item.row:SetRowOffset(sectionY)
                    sectionY = sectionY + 34
                end
            end
            y = y + section:Layout(content, y, width, sectionY, padding)
        end
    end
    content:SetHeight(y + padding)
    scroll:UpdateScrollChildRect()
    if scroll:GetVerticalScroll() > scroll:GetVerticalScrollRange() then
        scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    end
end

function Editor:Refresh()
    if not self.Frame or not self.Frame:IsShown() then return end
    if self.activeTab == "settings" then
        addon.FramesSettings:Refresh()
        return
    end
    if self.dragElement then return end
    if self.selected == "roleIcon" and not self.RoleIcon:GetChecked() then
        self.selected = "name"
    end
    local mock = self.MockFrame
    PreviewUnitFrame:MatchRealFrame(mock, self.PowerBar:GetChecked() and true or false)
    local classToken = self.previewClassToken
    local texture = DB:GetHealthBarTexture(classToken)
    if texture then FF:ApplyHealthBarTexture(mock.healthBar, texture) end
    if BlizzardSettings:GetClassColorSetting() then
        local r, g, b = Blizzard:GetClassColorForClassToken(classToken)
        if r and g and b then mock.healthBar:SetStatusBarColor(r, g, b) end
    else
        mock.healthBar:SetStatusBarColor(0, 1, 0)
    end
    local scale = math.min(PREVIEW_SCALE, math.max(1, self.Canvas:GetWidth())
        / (mock:GetWidth() + 2 * PREVIEW_BORDER_OUTSET),
        PREVIEW_HEIGHT / (mock:GetHeight() + 2 * PREVIEW_BORDER_OUTSET))
    mock:SetScale(scale)
    self.previewScale = scale
    LayoutPreviewOptions(self)
    mock:updateAllSetupFunc()
    for _, element in ipairs({ "name", "statusText" }) do
        local region = mock[element]
        local real = mock.layoutSource
        if element == "statusText" then region:SetText("100%") end
        local width, height = MatchTextMetrics(region, real and real[element], element, mock)
        if Settings(element).placementMode ~= "CUSTOM" then region._ffPointCustomized = false end
        FF:UpdateTextElement(mock, element, Path(element))
        if element == "statusText" and Settings(element).placementMode ~= "CUSTOM" then
            region:SetJustifyH("CENTER")
            region:SetJustifyV("MIDDLE")
        end
        if Settings(element).colorMode == "DEFAULT" then
            MatchDefaultTextColor(region, real and real[element], element)
        end
        local opacity = Utils:SanitizeOpacity(Settings(element).opacity, 1)
        region:SetAlpha(opacity == 1 and region._ffPreviewDefaultAlpha or opacity)
        if element == "name" then
            local textWidth = region:GetUnboundedStringWidth()
            if region:GetWidth() < textWidth and region:GetNumPoints() > 1 then
                -- Preserve the live layout's alignment without constraining the sample text.
                local anchor = mock.nameLayoutAnchor or CreateFrame("Frame", nil, mock)
                mock.nameLayoutAnchor = anchor
                anchor:ClearAllPoints()
                anchor:SetSize(region:GetWidth(), region:GetHeight())
                for index = 1, region:GetNumPoints() do
                    anchor:SetPoint(region:GetPoint(index))
                end
                local justify = region:GetJustifyH()
                local point = justify == "LEFT" and "LEFT" or justify == "RIGHT" and "RIGHT" or "CENTER"
                region:ClearAllPoints()
                region:SetPoint(point, anchor, point)
            end
            region:SetWidth(math.max(width or 0, textWidth, 1))
        elseif not width then
            region:SetWidth(math.max(1, region:GetStringWidth()))
        end
        if not height then region:SetHeight(math.max(1, region:GetStringHeight())) end
        local bounds = element == "name" and self.NameBounds or self.StatusBounds
        bounds:ClearAllPoints()
        if element == "statusText" then
            bounds:SetAllPoints(region)
        else
            local textWidth = math.max(1, region:GetStringWidth())
            local regionWidth = region:GetWidth()
            if regionWidth and regionWidth > 0 then textWidth = math.min(textWidth, regionWidth) end
            bounds:SetSize(textWidth, math.max(1, region:GetStringHeight()))
            local justify, vertical = region:GetJustifyH(), region:GetJustifyV()
            local horizontalPoint = justify == "LEFT" and "LEFT" or justify == "RIGHT" and "RIGHT" or ""
            local verticalPoint = vertical == "TOP" and "TOP" or vertical == "BOTTOM" and "BOTTOM" or ""
            local point = verticalPoint .. horizontalPoint
            if point == "" then point = "CENTER" end
            bounds:SetPoint(point, region, point)
        end
    end
    self.UpdatePreviewClassDropdown(self.previewClassToken)
    self.UpdateElementDropdown(self.selected or "")
    self.UpdateTargetDropdown(self.target)
    self.nameOverlay.Highlight:SetShown(self.selected == "name")
    self.statusOverlay.Highlight:SetShown(self.selected == "statusText")
    local roleIconShown = self.RoleIcon:GetChecked() and true or false
    self.roleIconOverlay:SetShown(roleIconShown)
    self.roleIconOverlay.Highlight:SetShown(roleIconShown and self.selected == "roleIcon")
    self.healthBarOverlay.Highlight:SetShown(self.selected == "healthBar")
    local resourceBarShown = mock.powerBar:IsShown()
    self.resourceBarOverlay:SetShown(resourceBarShown)
    self.resourceBarOverlay.Highlight:SetShown(resourceBarShown and self.selected == "resourceBar")
    self.TargetRow:SetShown(self.selected == "name" or self.selected == "statusText")
    local targetEnabled = self.selected ~= "statusText" or Settings("statusText").placementMode == "CUSTOM"
    self.TargetDropdown:SetEnabled(targetEnabled)
    self.TargetRow:SetAlpha(targetEnabled and 1 or 0.4)
    local level = mock:GetFrameLevel()
    self.nameOverlay:SetFrameLevel(level + (self.selected == "name" and 30 or 10))
    self.statusOverlay:SetFrameLevel(level + (self.selected == "statusText" and 30 or 10))
    self.roleIconOverlay:SetFrameLevel(level + (self.selected == "roleIcon" and 30 or 10))
    self.healthBarOverlay:SetFrameLevel(level + 5)
    self.resourceBarOverlay:SetFrameLevel(level + 5)
    self.nameOverlay.Highlight:SetFrameLevel(self.nameOverlay:GetFrameLevel() + 1)
    self.statusOverlay.Highlight:SetFrameLevel(self.statusOverlay:GetFrameLevel() + 1)
    self.roleIconOverlay.Highlight:SetFrameLevel(self.roleIconOverlay:GetFrameLevel() + 1)
    self.healthBarOverlay.Highlight:SetFrameLevel(self.healthBarOverlay:GetFrameLevel() + 1)
    self.resourceBarOverlay.Highlight:SetFrameLevel(self.resourceBarOverlay:GetFrameLevel() + 1)
    if not self.selected then
        self.SettingsPanel:Hide()
        return
    end
    self.SettingsPanel:SetTitle(choices.element.labels[self.selected] .. " Settings")
    self:UpdateSettingsPosition()
    self.SettingsPanel:Show()
    if self.selected == "roleIcon" then
        for _, setting in ipairs(roleIconSettings) do
            self.roleIcons[setting.role].update(DB:GetShowRoleIcon(setting.role))
        end
        self:LayoutSettings()
        return
    end
    if self.selected == "healthBar" then
        self.UpdateClassColors(BlizzardSettings:GetClassColorSetting())
        local mode = DB:GetHealthBarTextureMode()
        self.UpdateTextureModeDropdown(mode)
        local path = DB.storage:GetValueAtPath(texturePath)
        local textureOwner = GetClassTextureOwner(path)
        if textureOwner and not IsClassAvailable(textureOwner) then
            self.TextureChoices.labels[path] = textureOwner.name .. " texture (not available on this client)"
        end
        self.UpdateTextureDropdown(type(path) == "string" and path ~= "" and path or self.defaultTexture)
        for _, setting in ipairs(self.classTextureSettings) do
            setting.update(DB.storage:GetStringAtPath(setting.path))
        end
        self.TextureDropdown:SetEnabled(mode == "CUSTOM")
        self.TextureRow:SetAlpha(1)
        self:LayoutSettings()
        return
    end
    if self.selected == "resourceBar" then
        local shown = BlizzardSettings:GetResourceBarSetting(false)
        for _, option in ipairs({
            { key = "all", healersOnly = false }, { key = "healers", healersOnly = true },
        }) do
            local item = self.resourceRows[option.key]
            local enabled = BlizzardSettings:CanSetResourceBarSetting(option.healersOnly)
                and not (InCombatLockdown and InCombatLockdown())
                and (not option.healersOnly or shown == true)
            item.update(BlizzardSettings:GetResourceBarSetting(option.healersOnly))
            item.checkbox:SetEnabled(enabled)
            item.row:SetAlpha(enabled and 1 or 0.4)
        end
        self:LayoutSettings()
        return
    end
    local dropdowns = { self.modeRow, self.anchorRow, self.positionRow, self.colorRow }
    if self.selected == "name" then dropdowns[#dropdowns + 1] = self.alignRow end
    for _, row in ipairs(dropdowns) do
        row.update(row.current())
    end
    local custom = Settings(self.selected).placementMode == "CUSTOM"
    for _, row in ipairs({ self.anchorRow, self.positionRow, self.alignRow, self.verticalRow, self.horizontalRow }) do
        local enabled = custom and not (self.selected == "statusText" and row == self.verticalRow
            and Settings("statusText").inside.position == "MIDDLE")
        row.row:SetAlpha(enabled and 1 or 0.4)
        if row.button then row.button:SetEnabled(enabled) end
        if row.slider then row.slider:SetEnabled(enabled) end
    end
    for _, row in ipairs({ self.verticalRow, self.horizontalRow, self.scaleRow, self.opacityRow }) do
        row.update(row.current())
    end
    local color = Utils:SanitizeColor(Settings(self.selected).color, { r = 1, g = 1, b = 1 })
    self.UpdateColorSwatch(color.r, color.g, color.b)
    self:LayoutSettings()
end

function Editor:OpenTab(tab, element)
    if not self.Frame then
        self.selected = "name"
        self.target = self.selected == "statusText"
            and (Utils:SanitizeOption(Settings("statusText").anchorTarget, DB.FRAME_ANCHOR_TARGETS) or "HEALTHBAR")
            or "HEALTHBAR"
        self:Create()
    end
    self.selected = elements[element] and element or "name"
    if self.selected == "roleIcon" and not self.RoleIcon:GetChecked() then
        self.selected = "name"
    end
    self.target = "HEALTHBAR"
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    self:SelectTab(tab)
    self.Frame:Show()
    self.Frame:Raise()
    self:Refresh()
end

function Editor:Open(element)
    self:OpenTab("positions", element)
end

function Editor:OpenSettings()
    self:OpenTab("settings")
end
