rawset(_G, "unpack", unpack or rawget(table, "unpack"))
FoxFrames = {}
rawset(_G, "LibStub", function() return { NewAddon = function() return FoxFrames end } end)
rawset(_G, "UIParent", { GetWidth = function() return 1600 end })
rawset(_G, "UISpecialFrames", {})
rawset(_G, "UnitName", function() return "PreviewMage" end)
rawset(_G, "UnitClass", function() return "Mage", "MAGE" end)
rawset(_G, "RAID_CLASS_COLORS", { MAGE = { r = 0.2, g = 0.4, b = 0.8 } })
rawset(_G, "GetMicroIconForRole", function() return "roleicon-tiny-healer" end)
rawset(_G, "CreateColor", function(...) return { ... } end)
local inCombat = false
rawset(_G, "InCombatLockdown", function() return inCombat end)
rawset(_G, "ButtonFrameTemplate_HideButtonBar", function() end)
rawset(_G, "ButtonFrameTemplate_HidePortrait", function(frame) frame.portraitHidden = true end)
rawset(_G, "ButtonFrameTemplate_HideAttic", function(frame) frame.atticHidden = true end)
rawset(_G, "MinimalSliderWithSteppersMixin", { Label = { Right = "right" }, Event = { OnValueChanged = "changed" } })
rawset(_G, "CreateMinimalSliderFormatter", function(_, formatter) return formatter end)
local cursorX, cursorY = 0, 0
local missingSelectionCenter = false
rawset(_G, "GetCursorPosition", function() return cursorX, cursorY end)

local function Widget(parent)
    local w = {
        parent = parent, children = {}, points = {}, scripts = {}, shown = true, scale = 1,
        width = 20, height = 10, alpha = 1, color = { 1, 1, 1, 1 }, size = 10,
    }
    if parent and parent.children then table.insert(parent.children, w) end
    function w:SetSize(width, height) self.width, self.height = width, height end
    function w:SetWidth(width) self.width = width end
    function w:SetHeight(height) self.height = height end
    function w:GetWidth()
        if self.allPoints then return self.allPoints:GetWidth() * self.allPoints:GetEffectiveScale() / self:GetEffectiveScale() end
        if #self.points == 2 and self.points[1][1] == "TOPLEFT" and self.points[2][1] == "TOPRIGHT"
            and self.points[1][2] == self.parent and self.points[2][2] == self.parent then
            return self.parent:GetWidth() + self.points[2][4] - self.points[1][4]
        end
        if self.statusBar and self.parent then return self.parent:GetWidth() - 2 end
        return self.width
    end
    function w:GetHeight()
        if self.allPoints then return self.allPoints:GetHeight() * self.allPoints:GetEffectiveScale() / self:GetEffectiveScale() end
        return self.height
    end
    function w:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function w:ClearAllPoints() self.points = {} end
    function w:GetNumPoints() return #self.points end
    function w:GetPoint(i) return unpack(self.points[i]) end
    function w:SetAllPoints(target) self.allPoints = target or self.parent end
    function w:GetRect()
        if self.rect then return unpack(self.rect) end
        if self.allPoints and self.allPoints.GetRect then
            local left, bottom, width, height = self.allPoints:GetRect()
            local ratio = self.allPoints:GetEffectiveScale() / self:GetEffectiveScale()
            return left * ratio, bottom * ratio, width * ratio, height * ratio
        end
        return 100, 100, self.width, self.height
    end
    function w:GetLeft() local left = self:GetRect(); return left end
    function w:GetRight() local left, _, width = self:GetRect(); return left + width end
    function w:GetBottom() local _, bottom = self:GetRect(); return bottom end
    function w:GetTop() local _, bottom, _, height = self:GetRect(); return bottom + height end
    function w:SetScale(value) self.scale = value end
    function w:GetEffectiveScale()
        return self.scale * (self.parent and self.parent.GetEffectiveScale and self.parent:GetEffectiveScale() or 1)
    end
    function w:SetFrameLevel(level) self.level = level end
    function w:GetFrameLevel() return self.level or 1 end
    function w:SetFrameStrata() end
    function w:SetToplevel() end
    function w:SetClampedToScreen() end
    function w:SetClampRectInsets(...) self.clampInsets = { ... } end
    function w:EnableMouse(enabled) self.mouseEnabled = enabled end
    function w:SetMovable(enabled) self.movable = enabled end
    function w:StartMoving() self.moving = true end
    function w:StopMovingOrSizing() self.moving = false end
    function w:SetTitle(text) self.title = text end
    function w:SetPortraitToAsset(asset) self.portrait = asset end
    function w:SetHeaderText(text) self.title = text end
    function w:UpdateCollapsedState(value) self.collapsed = value end
    function w:ShowSelected()
        if self.template == "EditModeSystemSelectionBaseTemplate" then
            self.TopEdge = self:CreateTexture()
            if not missingSelectionCenter then self.Center = self:CreateTexture() end
        end
    end
    function w:SetText(value) self.text = value end
    function w:SetWordWrap() end
    function w:GetText() return self.text end
    function w:SetJustifyH(value) self.justify = value end
    function w:GetJustifyH() return self.justify or "CENTER" end
    function w:SetJustifyV(value) self.justifyV = value end
    function w:GetJustifyV() return self.justifyV or "MIDDLE" end
    function w:GetStringWidth() return #(self.text or "") * self.size * 0.5 end
    function w:GetUnboundedStringWidth() return #(self.text or "") * self.size * 0.5 end
    function w:GetStringHeight() return self.size end
    function w:GetFont() return self.font or "font", self.size, self.flags or "" end
    function w:SetFont(font, size, flags) self.font, self.size, self.flags = font, size, flags; return true end
    function w:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
    function w:GetTextColor() return unpack(self.color) end
    function w:SetColorTexture(...) self.color = { ... } end
    function w:SetGradient() end
    function w:SetAtlas() end
    function w:SetTexture(value) self.texture = value end
    function w:SetStatusBarTexture(value) self.texture = value end
    function w:GetStatusBarTexture()
        if not self.barTexture then
            self.barTexture = {
                GetTexture = function() return self.texture end,
                GetHorizTile = function() return false end,
                GetVertTile = function() return false end,
                SetTexture = function() end,
                SetHorizTile = function() end,
                SetVertTile = function() end,
                SetTexCoord = function() end,
            }
        end
        return self.barTexture
    end
    function w:SetStatusBarColor(...) self.barColor = { ... } end
    function w:SetMinMaxValues() end
    function w:SetValue(value) self.value = value end
    function w:SetAlpha(alpha) self.alpha = alpha end
    function w:GetAlpha() return self.alpha end
    function w:RegisterForDrag(button) self.dragButton = button end
    function w:RegisterEvent(event)
        self.registeredEvents = self.registeredEvents or {}
        self.registeredEvents[event] = true
    end
    function w:SetScript(name, callback) self.scripts[name] = callback end
    function w:SetCustomOnMouseUpHandler(callback) self.mouseUp = callback end
    function w:HookScript(name, callback) self.scripts[name] = callback end
    function w:SetScrollChild(child) self.scrollChild = child end
    function w:EnableMouseWheel() end
    function w:UpdateScrollChildRect() end
    function w:GetVerticalScroll() return self.scroll or 0 end
    function w:GetVerticalScrollRange() return 100 end
    function w:SetVerticalScroll(value) self.scroll = value end
    function w:SetDefaultText() end
    function w:SetupMenu(callback) self.menu = callback end
    function w:OverrideText(value) self.label = value end
    function w:Init() end
    function w:RegisterCallback(name, callback) self.callback = callback end
    function w:SetChecked(value) self.checked = value end
    function w:GetChecked() return self.checked end
    function w:SetEnabled(value) self.enabled = value end
    function w:Show()
        local wasShown = self.shown
        self.shown = true
        if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function w:Hide()
        local wasShown = self.shown
        self.shown = false
        if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function w:IsShown() return self.shown end
    function w:SetShown(value) if value then self:Show() else self:Hide() end end
    function w:Raise() self.raised = true end
    function w:CreateFontString() return Widget(self) end
    function w:CreateTexture() return Widget(self) end
    w.Text = { Hide = function() end }
    return w
end
rawset(_G, "CreateFrame", function(frameType, _, parent, template)
    local w = Widget(parent)
    w.statusBar = frameType == "StatusBar"
    w.template = template
    if template == "ButtonFrameTemplate" then
        w.Inset = Widget(w)
        w.Inset:SetWidth(380)
        w.TitleContainer = Widget(w)
        w.CloseButton = Widget(w)
    end
    if template == "LargeSideTabButtonTemplate" then w.Icon = Widget(w) end
    if template == "MinimalSliderWithSteppersTemplate" then
        w.Slider = { SetValue = function(_, value)
            w.sliderValue = value
            if w.callback then w.callback(w, value) end
        end }
    end
    return w
end)

local addon = { Constants = {}, ClientFlavor = { isForever = false }, Blizzard = {
    GetFrames = function() return {} end,
    GetClassTokenForUnit = function(_, unit) return unit == "player" and "MAGE" end,
    GetClassColorForUnit = function() return 0.2, 0.4, 0.8 end,
    GetClassColorForClassToken = function(_, classToken)
        if classToken == "DRUID" then return 0.1, 0.5, 0.1 end
        if classToken == "MAGE" then return 0.2, 0.4, 0.8 end
    end,
} }
assert(loadfile("Modules/Utils.lua"))("FoxFrames", addon)
local logs = {}
addon.Utils.Log = function(_, ...) logs[#logs + 1] = { ... } end
assert(loadfile("Modules/UtilsReverting.lua"))("FoxFrames", addon)
assert(loadfile("Modules/Storage.lua"))("FoxFrames", addon)
assert(loadfile("Modules/DB.lua"))("FoxFrames", addon)
local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = Copy(v) end
    return copy
end
local values = { profile = Copy(addon.DB.DEFAULT_SETTINGS) }
local savedProfile = Copy(addon.DB.DEFAULT_SETTINGS)
addon.DB.storage = setmetatable({
    db = { profile = savedProfile, defaults = { profile = addon.DB.DEFAULT_SETTINGS } },
    normalizedPathCache = {},
}, { __index = addon.Storage })
addon.DB:RememberStatusTextFontSize(12)
assert(savedProfile.partyFrame.statusText.previewBaseFontSize == 12,
    "the unscaled status font size must be saved through profile storage")
local function Parent(path)
    local current = values
    local parent, key = path:match("^(.*)%.([^%.]+)$")
    for part in parent:gmatch("[^.]+") do current = assert(current[part], path) end
    return current, key
end
addon.DB.storage = {
    GetValueAtPath = function(_, path) local parent, key = Parent(path); return parent[key] end,
    GetBooleanAtPath = function(_, path) local parent, key = Parent(path); return parent[key] == true end,
    GetStringAtPath = function(_, path) local parent, key = Parent(path); return parent[key] end,
    GetValuesTableAtPath = function(_, path) local parent, key = Parent(path); return parent[key] end,
    SetValue = function(_, path, value) local parent, key = Parent(path); parent[key] = value; return true end,
}
local refreshes = 0
assert(loadfile("Settings/SettingsCommon.lua"))("FoxFrames", addon)
addon.SettingsCommon.RefreshSettingsLayout = function() refreshes = refreshes + 1 end
local classColors = false
local resourceSettings = { [false] = true, [true] = false }
local resourceAvailable, resourceWriteFails = true, false
rawset(_G, "BlizzardSettings", {
    GetClassColorSetting = function() return classColors end,
    SetClassColorSetting = function(_, value) classColors = value end,
    GetUseRaidStylePartyFrames = function() return true end,
    GetResourceBarSetting = function(_, healer) if resourceAvailable then return resourceSettings[healer] end end,
    CanSetResourceBarSetting = function() return resourceAvailable end,
    SetResourceBarSetting = function(_, healer, value)
        if not resourceAvailable or resourceWriteFails then return false end
        resourceSettings[healer] = value
        return true
    end,
})
addon.FramesSettings = {
    Create = function(self, parent) self.parent = parent end,
    Refresh = function(self) self.refreshes = (self.refreshes or 0) + 1 end,
}
assert(loadfile("Modules/FoxFrames.lua"))("FoxFrames", addon)
assert(loadfile("Components/Editor/FormRows.lua"))("FoxFrames", addon)
assert(loadfile("Components/Editor/Panel.lua"))("FoxFrames", addon)
assert(loadfile("Components/Editor/CollapsibleSection.lua"))("FoxFrames", addon)
assert(loadfile("Components/Editor/ScrollContent.lua"))("FoxFrames", addon)
assert(loadfile("Components/Editor/PreviewUnitFrame.lua"))("FoxFrames", addon)
assert(loadfile("Settings/PositionEditor.lua"))("FoxFrames", addon)
local editor = addon.PositionEditor
local activeUpdates = {}
addon.Quickbar = {
    UpdateActive = function()
        activeUpdates[#activeUpdates + 1] = editor.Frame:IsShown() and editor.activeTab == "positions"
    end,
}
local messages = {}
FoxFrames.Print = function(_, message) messages[#messages + 1] = message end

local anchor = Widget()
anchor.rect = { 100, 100, 110, 46 }
local function Slot(target, left, top, width, height)
    return editor.FindDropSlot(anchor, target, left, top, width, height, 1,
        { verticalPadding = 2, horizontalPadding = 2 })
end
local slot = assert(Slot("FRAME", 100, 146, 10, 10))
assert(slot.position == "TOP" and slot.alignment == "START")
slot = assert(Slot("FRAME", 150, 128, 10, 10))
assert(slot.position == "MIDDLE" and slot.alignment == "MIDDLE")
assert(not Slot("FRAME", 300, 300, 10, 10), "outside drops must not snap")
assert(not editor.FindDropSlot(anchor, "FRAME", 100, 100, 0, 10, 1, {}),
    "invalid drag dimensions must be rejected")

local settingsPanel = Widget()
rawset(_G, "SettingsPanel", settingsPanel)
local settingsCloses = 0
rawset(_G, "HideUIPanel", function(panel)
    assert(panel == settingsPanel)
    if settingsCloses == 0 then
        assert(not editor.Frame or not editor.Frame:IsShown(), "close settings before showing the editor")
    end
    settingsCloses = settingsCloses + 1
    panel:Hide()
end)
editor:Open("name")
assert(editor.Frame:IsShown() and editor.Frame.raised)
assert(activeUpdates[#activeUpdates], "opening the positions tab must notify FoxBar")
editor:SelectTab("settings")
assert(not activeUpdates[#activeUpdates], "switching away from positions must notify FoxBar")
editor:SelectTab("positions")
assert(activeUpdates[#activeUpdates], "switching back to positions must notify FoxBar")
editor.Frame:Hide()
assert(not activeUpdates[#activeUpdates], "hiding the editor must notify FoxBar")
editor:Open("name")
assert(editor.MockFrame.name.text == "Sample Character",
    "the position editor preview uses a fictional character name")
assert(not settingsPanel:IsShown() and settingsCloses == 1, "opening must close Blizzard Settings")
assert(editor.Frame.title == "Fox Frames" and editor.activeTab == "positions")
assert(editor.SettingsPanel.portraitHidden and editor.SettingsPanel.atticHidden
    and not editor.Frame.portraitHidden and not editor.Frame.atticHidden,
    "only the settings sidebar should hide its portrait and attic")
assert(editor.PositionPage:IsShown() and not editor.GeneralSettingsPage:IsShown())
assert(editor.SettingsPanel:IsShown() and editor.SettingsPanel.title == "Player Name Settings"
    and editor.SettingsPanel.points[1][1] == "TOPLEFT"
    and editor.SettingsPanel.points[1][2] == editor.Frame,
    "the selected element's settings open beside the main window")
editor.SettingsPanel.CloseButton.scripts.OnClick()
assert(not editor.SettingsPanel:IsShown() and not editor.selected
    and editor.ElementDropdown.label == "Select an item" and not editor.TargetRow:IsShown(),
    "closing element settings clears the selection")
editor:Select("name")
assert(editor.SettingsPanel:IsShown(), "selecting an element reopens its settings")
editor.Frame.rect = { 1100, 100, 399, 609 }
editor:UpdateSettingsPosition()
assert(editor.SettingsPanel.points[1][1] == "TOPRIGHT" and editor.SettingsPanel.points[1][3] == "TOPLEFT",
    "element settings move left if there is not enough room on the right")
editor.Frame.rect = { 650, 100, 399, 609 }
editor:UpdateSettingsPosition()
assert(editor.SettingsPanel.points[1][1] == "TOPLEFT", "prefer the right when both sides have room")
editor.Frame.rect = nil
editor:UpdateSettingsPosition()
assert(editor.Tabs.settings.template == "LargeSideTabButtonTemplate"
    and editor.Tabs.settings.tooltipText == "Settings" and editor.Tabs.positions.tooltipText == "Editor")
assert(editor.Tabs.settings.Icon.texture == "Interface\\AddOns\\FoxFrames\\Assets\\settings-tab.png"
    and editor.Tabs.positions.Icon.texture == "Interface\\AddOns\\FoxFrames\\Assets\\positions-tab.png")
assert(editor.Frame.clampInsets[2] == 43 and editor.Tabs.positions.points[1][1] == "TOPLEFT"
    and editor.Tabs.positions.points[1][2] == editor.Frame
    and editor.Tabs.settings.points[1][1] == "TOP"
    and editor.Tabs.settings.points[1][2] == editor.Tabs.positions
    and editor.Tabs.settings.points[1][3] == "BOTTOM",
    "Settings must be the last tab, below the Editor")
editor.Tabs.settings.mouseUp(nil, "RightButton", true)
assert(editor.activeTab == "positions")
editor.Tabs.settings.mouseUp(nil, "LeftButton", true)
assert(editor.activeTab == "settings" and editor.GeneralSettingsPage:IsShown() and not editor.PositionPage:IsShown())
assert(not editor.SettingsPanel:IsShown(), "the settings sidebar hides on the general settings tab")
assert(editor.Tabs.settings.checked and not editor.Tabs.positions.checked)
assert(addon.FramesSettings.refreshes > 0)
editor.Tabs.positions.mouseUp(nil, "LeftButton", true)
assert(editor.activeTab == "positions" and editor.PositionPage:IsShown() and not editor.GeneralSettingsPage:IsShown())
assert(editor.SettingsPanel:IsShown(), "returning to positions restores the selected element's settings")
editor:OpenSettings()
assert(editor.activeTab == "settings")
editor:Open("statusText")
assert(editor.activeTab == "positions" and editor.selected == "statusText")
editor:Open("name")
local title = editor.Frame.TitleContainer
assert(editor.Frame.movable and title.mouseEnabled and title.dragButton == "LeftButton")
title.scripts.OnDragStart()
assert(editor.Frame.moving, "dragging the title must move the editor")
title.scripts.OnDragStop()
assert(not editor.Frame.moving, "releasing the title must stop moving the editor")
editor.Frame:ClearAllPoints()
editor.Frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
title.scripts.OnDragStart()
editor.Frame:Hide()
assert(not editor.Frame.moving, "closing while dragging must stop moving the editor")
editor:Open("name")
assert(settingsCloses == 1, "opening without visible settings must not close another panel")
assert(editor.Frame.points[1][1] == "TOPLEFT" and editor.Frame.points[1][4] == 100,
    "reopening the editor must retain its position")
settingsPanel:Show()
editor:Open("name")
assert(settingsCloses == 2 and not settingsPanel:IsShown(), "reopening the visible editor must also close settings")
assert(editor.Frame.template == "ButtonFrameTemplate" and editor.Frame.width == 399 and editor.Frame.height == 609)
assert(editor.Frame.portrait == "Interface\\AddOns\\FoxFrames\\Assets\\foxframes-editor-icon.png",
    "the editor window must use the editor fox icon")
assert(editor.Canvas:GetWidth() == 356 and editor.Canvas.height == 200
    and editor.Canvas.points[1][1] == "TOPLEFT" and editor.Canvas.points[1][4] == 12
    and editor.Canvas.points[1][5] == -16 and editor.Canvas.points[2][1] == "TOPRIGHT"
    and editor.Canvas.points[2][4] == -12 and editor.Canvas.points[2][5] == -16
    and editor.MockFrame.points[1][1] == "TOP" and editor.MockFrame.points[1][5] == -3
    and editor.MockFrame.scale == 3,
    "the preview border must be centered and align with the top of the section headers")
local previewSection = editor.PreviewSection
local selectionSection = editor.SelectionSection
assert(previewSection.Frame.parent == editor.PositionPage and previewSection.Header.title == "Preview Options"
    and previewSection.Header.template == "ListHeaderThreeSliceTemplate"
    and editor.PreviewControls.parent == previewSection.Content
    and editor.PreviewControls.points[1][2] == previewSection.Header
    and previewSection.Frame.points[1][4] == 12 and previewSection.Frame.points[1][5] == -188
    and previewSection.Content:IsShown(), "preview options must have an expandable header below the preview")
assert(selectionSection.Frame.parent == editor.PositionPage and selectionSection.Header.title == "Selection"
    and selectionSection.Header.template == "ListHeaderThreeSliceTemplate"
    and editor.SelectionControls.parent == selectionSection.Content
    and editor.ElementRow.parent == editor.SelectionControls and editor.TargetRow.parent == editor.SelectionControls
    and editor.ElementRow.points[1][5] == 0 and editor.TargetRow.points[1][5] == -34
    and selectionSection.Frame.points[1][5] == -328 and selectionSection.Content:IsShown(),
    "selection controls must have their own section below preview options")
previewSection.Header.scripts.OnClick()
assert(not previewSection.expanded and not previewSection.Content:IsShown()
    and selectionSection.Content:IsShown() and selectionSection.Frame.points[1][5] == -220,
    "collapsing preview options must move the selection section up")
previewSection.Header.scripts.OnClick()
assert(previewSection.expanded and previewSection.Content:IsShown()
    and selectionSection.Frame.points[1][5] == -328, "expanding restores the section layout")
selectionSection.Header.scripts.OnClick()
assert(not selectionSection.Content:IsShown() and previewSection.Content:IsShown(),
    "selection must collapse independently of preview options")
selectionSection.Header.scripts.OnClick()
assert(selectionSection.Content:IsShown(), "expanding selection restores its controls")
assert(editor.RoleIcon.parent.parent.children[1].text == "Preview role icon"
    and editor.PowerBar.parent.parent.children[1].text == "Preview resource bar",
    "preview controls must use concise labels")
editor.Frame.Inset:SetWidth(400)
editor.Canvas.scripts.OnSizeChanged(editor.Canvas)
assert(editor.MockFrame.scale == 3, "the preview scale must not exceed 3x")
assert(previewSection.Frame.points[1][5] == -188, "resizing within the scale cap must not move the section")
editor.Frame.Inset:SetWidth(340)
editor.Canvas.scripts.OnSizeChanged(editor.Canvas)
assert(math.abs(editor.MockFrame.scale - 316 / 116) < 0.000001,
    "the preview must scale down when it cannot fit at 3x")
editor.Frame.Inset:SetWidth(380)
editor.Canvas.scripts.OnSizeChanged(editor.Canvas)
assert(editor.MockFrame.healthBar.value == 1 and editor.MockFrame.powerBar.value == 1,
    "preview health and resource bars must be full")
for _, bar in ipairs({ editor.MockFrame.healthBar, editor.MockFrame.powerBar }) do
    local color = bar.Background.color
    assert(color[1] > 0 and color[1] < 0.25 and color[1] == color[2] and color[2] == color[3]
        and color[4] == 1, "preview bars must have opaque dark grey backgrounds")
end
assert(editor.MockFrame.powerBar.texture == "Interface\\Buttons\\WHITE8X8",
    "the preview power bar must use a flat color")
assert(editor.MockFrame.powerBarUsedHeight == 6, "the preview must use the default before discovering a live height")
assert(editor.MockFrame.statusText.color[1] == 0.6 and editor.MockFrame.statusText.color[2] == 0.6
    and editor.MockFrame.statusText.color[3] == 0.6 and editor.MockFrame.name.color[1] == 1,
    "default preview status text must be grey without changing the player name")
assert(editor.SettingsScroll.points[1][4] == 4 and editor.SettingsScroll.points[1][5] == -4
    and editor.SettingsScroll.points[2][4] == -28,
    "settings viewport must have equal top and left insets")
assert(editor.placementSection.Frame.points[1][4] == 12 and editor.placementSection.Frame.points[1][5] == -12)
assert(editor.placementSection.Content.points[1][4] == 12 and editor.placementSection.Content.points[1][5] == -32)
assert(editor.modeRow.row.points[1][4] == 0 and editor.modeRow.row.points[1][5] == 0
    and editor.anchorRow.row.points[1][5] == -34 and editor.modeRow.text.width == 130,
    "settings rows must use FoxAuras section padding and row spacing")
assert(editor.textSection.Frame.points[1][5] == -254, "section spacing must match FoxAuras")
editor.SettingsContent:SetWidth(360)
editor.SettingsContent.scripts.OnSizeChanged(editor.SettingsContent, 360)
assert(editor.placementSection.Frame.width == 340, "sections must track scroll viewport resizing")
local layoutCalls, layoutSettings = 0, editor.LayoutSettings
editor.LayoutSettings = function(self) layoutCalls = layoutCalls + 1; return layoutSettings(self) end
editor.SettingsContent.scripts.OnSizeChanged(editor.SettingsContent, 360)
assert(layoutCalls == 0, "height-only changes must not trigger another layout")
editor.LayoutSettings = layoutSettings
editor.SettingsScroll.scripts.OnMouseWheel(editor.SettingsScroll, -1)
assert(editor.SettingsScroll:GetVerticalScroll() == 40, "sidebar must scroll with the mouse wheel")
editor.SettingsScroll.scripts.OnMouseWheel(editor.SettingsScroll, 10)
assert(editor.SettingsScroll:GetVerticalScroll() == 0, "sidebar scrolling must clamp to its range")
assert(editor.modeRow.button.label == "Follow Edit Mode")
assert(editor.anchorRow.button.enabled == false and editor.verticalRow.slider.enabled == false)
assert(editor.nameOverlay.Highlight:IsShown() and not editor.statusOverlay.Highlight:IsShown())
assert(not editor:ApplySlot("name", "HEALTHBAR", "TOP", "START"), "Follow Edit Mode must be locked")
assert(not editor:ApplySlot("name", "NAME", "TOP", "START"), "name cannot anchor to itself")

local name = values.profile.partyFrame.name
local function Choose(dropdown, label)
    local options = {}
    dropdown.scrollHeight = nil
    dropdown.menu(dropdown, {
        SetScrollMode = function(_, height) dropdown.scrollHeight = height end,
        CreateRadio = function(_, text, selected, select)
            options[text] = { selected = selected, select = select }
        end,
    })
    assert(options[label], "missing dropdown option " .. label).select()
    return options
end
editor.healthBarOverlay.scripts.OnClick()
assert(editor.selected == "healthBar" and editor.healthBarOverlay.Highlight:IsShown()
    and editor.SettingsPanel.title == "Health Bar Settings" and editor.healthBarSection.Frame:IsShown()
    and not editor.placementSection.Frame:IsShown() and not editor.TargetRow:IsShown(),
    "clicking the health bar must select its settings")
assert(#editor.healthBarOverlay.Highlight.children == 4 and #editor.nameOverlay.Highlight.children == 5,
    "health bar selection must have an outline without the text highlight's background fill")
assert(not editor.healthBarOverlay.dragButton and not editor.healthBarOverlay.scripts.OnDragStart
    and editor.healthBarOverlay:GetFrameLevel() < editor.nameOverlay:GetFrameLevel(),
    "the health bar must not drag or cover selectable text")
local healthOptions = Choose(editor.ElementDropdown, "Health Bar")
assert(healthOptions["Health Bar"] and not editor.ElementDropdown.scrollHeight,
    "the health bar must be selectable without changing the short dropdown")
assert(not editor.TextureDropdown.enabled and not editor.TextureRow:IsShown())
editor.ClassColors:SetChecked(true)
editor.ClassColors.scripts.OnClick(editor.ClassColors)
assert(classColors and editor.MockFrame.healthBar.barColor[1] == 0.2
    and editor.MockFrame.healthBar.barColor[2] == 0.4, "class colors must change Blizzard and the preview")
editor.ClassColors:SetChecked(false)
editor.ClassColors.scripts.OnClick(editor.ClassColors)
assert(not classColors and editor.MockFrame.healthBar.barColor[2] == 1,
    "turning class colors off must update the preview")
local textures = addon.SettingsCommon:GetTextures()
Choose(editor.TextureModeDropdown, "Class Textures")
assert(values.profile.partyFrame.healthBar.textureMode == "CLASS"
    and not editor.TextureRow:IsShown()
    and editor.classTextureSection.Frame:IsShown()
    and editor.MockFrame.healthBar.texture
        == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage.tga",
    "class mode must preview the player's class texture without live frames")
assert(#editor.classTextureSettings == #addon.DB.CLASS_TEXTURES,
    "class mode must provide one texture picker for every class")
for _, setting in ipairs(editor.classTextureSettings) do
    assert(setting.row:IsShown(), setting.class.name .. " texture picker must be visible in class mode")
end
local mageSetting
for _, setting in ipairs(editor.classTextureSettings) do
    if setting.class.token == "MAGE" then mageSetting = setting end
end
editor.ClassColors:SetChecked(true)
editor.ClassColors.scripts.OnClick(editor.ClassColors)
Choose(editor.PreviewClassDropdown, "Druid")
assert(editor.MockFrame.healthBar.texture
    == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-druid.tga"
    and editor.MockFrame.healthBar.barColor[1] == 0.1
    and editor.MockFrame.healthBar.barColor[2] == 0.5,
    "the preview class dropdown must update both the class texture and class color")
local mageOptions = Choose(mageSetting.dropdown, "Fox Class Mage Frost")
assert(mageOptions["Fox Class Mage"] and mageOptions["Fox Class Mage Frost"]
    and mageOptions["Fox Class Mage Crystal Staff"] and not mageOptions["Fox Class Druid"],
    "each class picker must offer only textures for that class")
assert(values.profile.partyFrame.healthBar.classTextures.MAGE
    == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage-portrait.tga"
    and editor.PreviewClassDropdown.label == "Mage"
    and editor.MockFrame.healthBar.texture
        == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage-portrait.tga"
    and editor.MockFrame.healthBar.barColor[1] == 0.2,
    "choosing a class texture must save it and switch the preview to that class")
Choose(editor.PreviewClassDropdown, "Druid")
assert(editor.MockFrame.healthBar.texture
    == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-druid.tga"
    and editor.MockFrame.healthBar.barColor[1] == 0.1
    and editor.MockFrame.healthBar.barColor[2] == 0.5,
    "the preview class dropdown must update both the class texture and class color")
Choose(editor.PreviewClassDropdown, "Mage")
assert(editor.MockFrame.healthBar.texture
    == "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage-portrait.tga",
    "the preview class dropdown must use the selected texture for that class")
editor.ClassColors:SetChecked(false)
editor.ClassColors.scripts.OnClick(editor.ClassColors)
Choose(editor.TextureModeDropdown, "Custom")
assert(values.profile.partyFrame.healthBar.texture == textures[1].path
    and values.profile.partyFrame.healthBar.textureMode == "CUSTOM"
    and editor.TextureDropdown.enabled and editor.TextureRow:IsShown()
    and not editor.classTextureSection.Frame:IsShown()
    and editor.MockFrame.healthBar.texture == textures[1].path,
    "custom mode must select and preview the default texture")
for _, texture in ipairs(textures) do
    Choose(editor.TextureDropdown, texture.name)
    assert(editor.TextureDropdown.scrollHeight and editor.TextureDropdown.scrollHeight > 0
        and editor.TextureDropdown.scrollHeight <= 400
        and values.profile.partyFrame.healthBar.texture == texture.path
        and editor.MockFrame.healthBar.texture == texture.path
        and editor.MockFrame.powerBar.texture == "Interface\\Buttons\\WHITE8X8",
        "the scrollable texture picker must select health textures without affecting the flat power bar")
end
local originalSet = addon.DB.storage.SetValue
addon.DB.storage.SetValue = function(_, path, value)
    if path == "profile.partyFrame.healthBar.textureMode" then return false end
    return originalSet(addon.DB.storage, path, value)
end
Choose(editor.TextureModeDropdown, "Blizzard")
assert(values.profile.partyFrame.healthBar.textureMode == "CUSTOM"
    and editor.TextureRow:IsShown()
    and messages[#messages]:find("Could not save", 1, true), "failed writes must be reported and reverted in the UI")
addon.DB.storage.SetValue = originalSet
Choose(editor.TextureModeDropdown, "Blizzard")
assert(values.profile.partyFrame.healthBar.textureMode == "BLIZZARD"
    and not editor.TextureDropdown.enabled and not editor.TextureRow:IsShown()
    and editor.MockFrame.healthBar.texture == "Interface\\TargetingFrame\\UI-StatusBar",
    "Blizzard mode must restore the native preview texture")
editor.resourceBarOverlay.scripts.OnClick()
assert(editor.ResourceEvents.registeredEvents.CVAR_UPDATE
    and editor.ResourceEvents.registeredEvents.PLAYER_REGEN_DISABLED
    and editor.ResourceEvents.registeredEvents.PLAYER_REGEN_ENABLED,
    "resource controls must listen for CVar and combat changes")
assert(editor.selected == "resourceBar" and editor.resourceBarOverlay.Highlight:IsShown()
    and editor.SettingsPanel.title == "Resource Bar Settings" and editor.resourceBarSection.Frame:IsShown()
    and not editor.placementSection.Frame:IsShown() and not editor.TargetRow:IsShown()
    and not editor.resourceBarOverlay.dragButton, "the preview resource bar must select its own settings")
local allResources = editor.resourceRows.all.checkbox
local healersOnly = editor.resourceRows.healers.checkbox
assert(editor.resourceRows.healers.row.points[1][4] > editor.resourceRows.all.row.points[1][4]
    and editor.resourceRows.healers.row.points[2][4] == editor.resourceRows.all.row.points[2][4],
    "the healer-only label must be indented while the checkboxes remain aligned")
assert(allResources:GetChecked() and healersOnly.enabled and not healersOnly:GetChecked())
healersOnly:SetChecked(true)
healersOnly.scripts.OnClick(healersOnly)
assert(resourceSettings[true] and healersOnly:GetChecked(), "healer visibility must change Blizzard's setting")
allResources:SetChecked(false)
allResources.scripts.OnClick(allResources)
assert(not resourceSettings[false] and resourceSettings[true] and not healersOnly.enabled
    and healersOnly:GetChecked() and editor.MockFrame.powerBar:IsShown(),
    "disabling live resource bars must preserve the healer setting and leave the preview visible")
allResources:SetChecked(true)
allResources.scripts.OnClick(allResources)
assert(resourceSettings[false] and healersOnly.enabled and healersOnly:GetChecked())
resourceWriteFails = true
allResources:SetChecked(false)
allResources.scripts.OnClick(allResources)
assert(resourceSettings[false] and allResources:GetChecked()
    and messages[#messages]:find("Could not change", 1, true), "failed writes must be reported and restored")
resourceWriteFails = false
resourceSettings[false] = false
editor.ResourceEvents.scripts.OnEvent(editor.ResourceEvents, "CVAR_UPDATE", "RAIDFRAMESDISPLAYPOWERBARS")
assert(not allResources:GetChecked() and not healersOnly.enabled, "external CVar changes must refresh controls")
resourceSettings[false] = true
resourceAvailable = false
editor:Refresh()
assert(not allResources.enabled and not healersOnly.enabled and editor.resourceUnavailableRow:IsShown(),
    "unavailable Blizzard settings must be disabled and explained")
resourceAvailable = true
inCombat = true
editor.ResourceEvents.scripts.OnEvent(editor.ResourceEvents, "PLAYER_REGEN_DISABLED")
assert(not allResources.enabled and not healersOnly.enabled and editor.resourceCombatRow:IsShown(),
    "resource controls must be disabled and explained during combat")
allResources:SetChecked(false)
allResources.scripts.OnClick(allResources)
assert(resourceSettings[false] and allResources:GetChecked()
    and messages[#messages]:find("Leave combat", 1, true), "combat must block resource setting changes")
inCombat = false
editor.ResourceEvents.scripts.OnEvent(editor.ResourceEvents, "PLAYER_REGEN_ENABLED")
assert(allResources.enabled and healersOnly.enabled and not editor.resourceCombatRow:IsShown(),
    "resource controls must recover after combat")
editor.PowerBar:SetChecked(false)
editor.PowerBar.scripts.OnClick(editor.PowerBar)
assert(not editor.resourceBarOverlay:IsShown() and editor.selected == "resourceBar"
    and editor.SettingsPanel:IsShown(), "hiding the preview must not close live resource settings")
local resourceOptions = Choose(editor.ElementDropdown, "Resource Bar")
assert(resourceOptions["Resource Bar"] and editor.selected == "resourceBar",
    "resource settings must remain selectable while the preview bar is hidden")
editor.PowerBar:SetChecked(true)
editor.PowerBar.scripts.OnClick(editor.PowerBar)
assert(editor.resourceBarOverlay:IsShown() and editor.resourceBarOverlay.Highlight:IsShown())
editor:Select("name")
Choose(editor.modeRow.button, "Custom")
assert(name.placementMode == "CUSTOM", "mode dropdown must write to the existing profile")
assert(editor.anchorRow.button.enabled and editor.verticalRow.slider.enabled)
editor.scaleRow.slider.callback(nil, 1.5)
assert(name.fontScale == 1.5 and editor.MockFrame.name.size == 15)
editor:Refresh()
assert(editor.MockFrame.name.size == 15, "preview font scale must not compound")
editor.opacityRow.slider.callback(nil, 0)
assert(name.opacity == 0 and editor.MockFrame.name.alpha == 0, "zero opacity must be preserved")
editor.opacityRow.slider.callback(nil, 1)
Choose(editor.colorRow.button, "Custom")
local picker
rawset(_G, "ColorPickerFrame", {
    SetupColorPickerAndShow = function(_, options) picker = options end,
    GetColorRGB = function() return 0.1, 0.2, 0.3 end,
})
local swatch
for _, child in ipairs(editor.colorSwatchRow.children[2].children) do
    if child.scripts.OnClick then swatch = child end
end
assert(swatch, "custom color swatch must be clickable")
swatch.scripts.OnClick()
picker.swatchFunc()
assert(name.color.r == 0.1 and name.color.g == 0.2 and name.color.b == 0.3)
picker.cancelFunc({ r = 1, g = 1, b = 1 })
assert(name.color.r == 1 and name.color.g == 1 and name.color.b == 1, "cancel must restore the previous color")
local actualNameUpdates = 0
rawset(_G, "CompactUnitFrame_UpdateName", function() actualNameUpdates = actualNameUpdates + 1 end)
Choose(editor.colorRow.button, "Default")
assert(actualNameUpdates == 0, "preview color restoration must not run Blizzard setup on the sample frame")
local refreshCount = refreshes
assert(editor:ApplySlot("name", "FRAME", "BOTTOM", "END"))
assert(name.anchorTarget == "FRAME" and name.inside.position == "BOTTOM" and name.inside.align == "END")
assert(refreshes == refreshCount + 1, "a drop must refresh the existing settings")
editor:Select("statusText")
local status = values.profile.partyFrame.statusText
assert(not editor.anchorRow.button.enabled and not editor.TargetDropdown.enabled,
    "Follow Edit Mode must lock status placement and drag target controls")
Choose(editor.modeRow.button, "Custom")
assert(editor.anchorRow.row:IsShown() and editor.anchorRow.button.enabled and editor.TargetDropdown.enabled
    and not editor.alignRow.row:IsShown() and editor.TargetRow:IsShown(),
    "status placement must offer an anchor and vertical positions without horizontal alignment")
local statusAnchors = Choose(editor.anchorRow.button, "Unit Frame")
assert(status.anchorTarget == "FRAME" and not statusAnchors["Player Name"]
    and editor.MockFrame.statusText.points[1][2] == editor.MockFrame,
    "status text must support the unit frame without offering the player name as an anchor")
Choose(editor.anchorRow.button, "Health Bar")
assert(editor:ApplySlot("statusText", "HEALTHBAR", "TOP", "MIDDLE"))
assert(status.inside.position == "TOP" and editor.MockFrame.statusText.points[1][1] == "TOPLEFT"
    and editor.MockFrame.statusText.points[2][1] == "TOPRIGHT",
    "status preview must span the health bar at the selected position")
assert(editor.verticalRow.slider.enabled, "vertical padding must be editable for top placement")
assert(editor:ApplySlot("statusText", "HEALTHBAR", "MIDDLE", "MIDDLE"))
assert(not editor.verticalRow.slider.enabled, "vertical padding must be disabled when status text is centered")
assert(editor.statusOverlay.Highlight:IsShown() and not editor.nameOverlay.Highlight:IsShown())
editor:Select("name")
local targetOptions = Choose(editor.TargetDropdown, "Health Bar")
assert(not targetOptions["Player Name"], "the name cannot select itself as drag target")
editor:Select("roleIcon")
assert(editor.selected == "name", "role icon must not be selectable while hidden in the preview")
editor.RoleIcon:SetChecked(true)
editor.RoleIcon.scripts.OnClick(editor.RoleIcon)
assert(editor.MockFrame.roleIcon:IsShown() and editor.roleIconOverlay:IsShown(),
    "showing the preview role icon must make it selectable")
local elementOptions = Choose(editor.ElementDropdown, "Role Icon")
assert(elementOptions["Role Icon"], "role icon should be offered while its preview is enabled")
elementOptions["Role Icon"].select()
assert(editor.selected == "roleIcon" and editor.roleIconOverlay.Highlight:IsShown(),
    "selecting the role icon must highlight it")
assert(not editor.TargetRow:IsShown() and editor.roleIconsSection.Frame:IsShown()
    and not editor.placementSection.Frame:IsShown() and not editor.textSection.Frame:IsShown(),
    "role icon selection must expose visibility settings without placement controls")
assert(not editor.roleIconOverlay.dragButton and not editor.roleIconOverlay.scripts.OnDragStart,
    "the role icon must not be draggable")

local tankToggle = editor.roleIcons.TANK.checkbox
tankToggle:SetChecked(false)
tankToggle.scripts.OnClick(tankToggle)
assert(not values.profile.partyFrame.roleIcons.showTankRoleIcon
    and not addon.DB:GetShowRoleIcon("TANK"), "the editor must save the Tank visibility setting")
local dpsToggle = editor.roleIcons.DAMAGER.checkbox
dpsToggle:SetChecked(true)
dpsToggle.scripts.OnClick(dpsToggle)
assert(values.profile.partyFrame.roleIcons.showDPSRoleIcon
    and addon.DB:GetShowRoleIcon("DAMAGER"), "the editor must save the DPS visibility setting")

editor.RoleIcon:SetChecked(false)
editor.RoleIcon.scripts.OnClick(editor.RoleIcon)
assert(editor.selected == "name" and not editor.roleIconOverlay:IsShown(),
    "hiding the preview icon must remove it from selection")
elementOptions = Choose(editor.ElementDropdown, "Player Name")
assert(not elementOptions["Role Icon"], "role icon must be absent from the selector while preview is hidden")

editor.placementHeader.scripts.OnClick()
assert(not editor.placementSection.Content:IsShown() and editor.textSection.Frame.points[1][5] == -44)
editor.placementHeader.scripts.OnClick()
assert(editor.placementSection.Content:IsShown())
editor.textHeader.scripts.OnClick()
assert(not editor.textSection.Content:IsShown())
editor.textHeader.scripts.OnClick()
assert(editor.textSection.Content:IsShown())

editor.target = "FRAME"
editor.MockFrame.rect = { 100, 100, 110, 46 }
editor.NameBounds.rect = { 100, 136, 10, 10 }
editor.NameBounds:SetSize(10, 10)
editor.MockFrame.name.rect = { 100, 136, 10, 10 }
editor.MockFrame.name:SetSize(10, 10)
cursorX, cursorY = 100 * 3.25, 146 * 3.25
editor:StartDrag("name", editor.nameOverlay)
assert(editor.dragElement == "name" and editor.DragCopy:IsShown())
assert(not editor.TargetDropdown.enabled and not editor.PowerBar.enabled
    and editor.PinPreview:IsShown() and editor.PlacementGhost:IsShown())
editor:StopDrag()
assert(not editor.dragElement and not editor.DragCopy:IsShown() and editor.TargetDropdown.enabled
    and editor.PowerBar.enabled)
assert(name.inside.position == "TOP" and name.inside.align == "START", "drop must persist snapped slot")

editor:StartDrag("name", editor.nameOverlay)
cursorX, cursorY = 1000, 1000
editor:StopDrag()
assert(name.inside.position == "TOP" and name.inside.align == "START", "invalid drops must not change placement")

cursorX, cursorY = 100 * 3.25, 146 * 3.25
editor:StartDrag("name", editor.nameOverlay)
name.placementMode = "BLIZZARD"
editor:StopDrag()
assert(not editor.dragElement and editor.modeRow.button.label == "Follow Edit Mode",
    "changing modes during a drag must cancel and refresh")

local real = Widget()
real:SetSize(180, 60)
real.healthBar, real.roleIcon = Widget(real), Widget(real)
real.healthBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
function real:GetPowerBarUsedHeight() return 9 end
real.name, real.statusText = Widget(real), Widget(real)
real.name:SetWidth(160)
real.name:SetFont("live-name", 13, "OUTLINE")
real.name:SetJustifyH("LEFT")
real.name:SetPoint("TOPLEFT", real.roleIcon, "TOPRIGHT", 3, -1)
real.statusText:SetSize(130, 24)
real.statusText:SetFont("live-status", 18, "THICKOUTLINE")
real.statusText._ffBaseFontSize, real.statusText._ffLastFontSize = 12, 18
real.statusText:SetJustifyV("TOP")
real.statusText:SetText("156")
real.statusText:SetTextColor(1, 1, 1, 1)
real.statusText:SetPoint("BOTTOM", real.healthBar, "BOTTOM", 0, 5)
status.placementMode = "BLIZZARD"
status.fontScale = 1.5
addon.Blizzard.GetFrames = function() return { real } end
editor:Refresh()
assert(editor.MockFrame.width == 180 and editor.MockFrame.height == 60
    and math.abs(editor.MockFrame.scale - 356 / 186) < 0.000001,
    "preview must match and scale the available live frame")
assert(math.abs(previewSection.Frame.points[1][5] + 139 + 60 * (320 / 180) / 2 - 32) < 0.000001,
    "the options must retain their original position when the header fits above them")
real:SetSize(1, 60)
editor:Refresh()
assert(math.abs(previewSection.Frame.points[1][5] + 230) < 0.000001,
    "the section must move down if an unusually narrow preview would overlap it")
real:SetSize(180, 60)
editor:Refresh()
assert(editor.MockFrame.healthBar.texture == "Interface\\Buttons\\WHITE8X8",
    "preview must use the live health bar texture rather than the fallback gradient")
assert(editor.MockFrame.powerBarUsedHeight == 9 and editor.MockFrame.powerBar.height == 8,
    "preview power bar height must match the live frame")
assert(editor.MockFrame.name.points[1][1] == "TOPLEFT"
    and editor.MockFrame.name.points[1][2] == editor.MockFrame.roleIcon,
    "Follow Edit Mode must copy readable live frame anchors")
assert(editor.MockFrame.name:GetWidth() == 160 and editor.MockFrame.name:GetJustifyH() == "LEFT",
    "Follow Edit Mode must preserve readable text width and justification")
assert(editor.MockFrame.name.font == "live-name" and editor.MockFrame.name.size == 19.5)
real.name:SetWidth(1)
for _, mode in ipairs({ "BLIZZARD", "CUSTOM" }) do
    name.placementMode = mode
    for _, text in ipairs({ "Fox", "A Much Longer Fictional Character Name" }) do
        editor.MockFrame.name:SetText(text)
        editor:Refresh()
        assert(editor.MockFrame.name:GetWidth() >= editor.MockFrame.name:GetUnboundedStringWidth(),
            "the fictional name must fit even when the live name region is narrow")
    end
end
editor.MockFrame.name:SetText("Sample Character")
real.name:ClearAllPoints()
real.name:SetPoint("TOPLEFT", real, "TOPLEFT", 3, -1)
real.name:SetPoint("TOPRIGHT", real, "TOPRIGHT", -3, -1)
name.placementMode = "BLIZZARD"
local getNameWidth = editor.MockFrame.name.GetWidth
editor.MockFrame.name.GetWidth = function(self)
    if self:GetNumPoints() > 1 then return 1 end
    return getNameWidth(self)
end
editor:Refresh()
assert(editor.MockFrame.name:GetWidth() >= editor.MockFrame.name:GetUnboundedStringWidth()
    and editor.MockFrame.name.points[1][2] == editor.MockFrame.nameLayoutAnchor
    and editor.MockFrame.nameLayoutAnchor:GetNumPoints() == 2,
    "opposing live anchors must not truncate the preview name")
editor.MockFrame.name.GetWidth = getNameWidth
real.name:SetWidth(160)
real.name:ClearAllPoints()
real.name:SetPoint("TOPLEFT", real.roleIcon, "TOPRIGHT", 3, -1)
name.placementMode = "BLIZZARD"
editor:Refresh()
local setNameTextColor = editor.MockFrame.name.SetTextColor
editor.MockFrame.name.SetTextColor = function(self, r, g, b, a)
    setNameTextColor(self, r, g, b, a)
    self:SetAlpha(a or 1)
end
for _, mode in ipairs({ "BLIZZARD", "CUSTOM" }) do
    name.placementMode = mode
    for _, colorMode in ipairs({ "DEFAULT", "CLASS", "CUSTOM" }) do
        name.colorMode = colorMode
        for _, opacity in ipairs({ 0.5, 0, 1 }) do
            name.opacity = opacity
            editor:Refresh()
            assert(editor.MockFrame.name:GetAlpha() == opacity,
                "player name opacity must be applied after preview colors in either placement mode")
        end
    end
end
editor.MockFrame.name.SetTextColor = setNameTextColor
name.placementMode, name.colorMode = "BLIZZARD", "DEFAULT"
editor:Refresh()
assert(editor.MockFrame.statusText.points[1][2] == editor.MockFrame
    and editor.MockFrame.statusText.points[1][1] == "BOTTOMLEFT"
    and editor.MockFrame.statusText.points[1][4] == 3 and editor.MockFrame.statusText.points[1][5] == 18
    and editor.MockFrame.statusText.points[2][1] == "BOTTOMRIGHT"
    and editor.MockFrame.statusText.points[2][4] == -3 and editor.MockFrame.statusText.points[2][5] == 18,
    "Follow Edit Mode status text must match Blizzard's frame anchors")
assert(editor.MockFrame.statusText:GetWidth() == 174 and editor.MockFrame.statusText:GetHeight() == 24,
    "preview status text must span the frame instead of copying a hidden region's width")
real.statusText:SetSize(1, 1)
real.statusText:Hide()
editor:Refresh()
assert(editor.MockFrame.statusText:GetWidth() == 174 and editor.MockFrame.statusText:GetText() == "100%"
    and editor.MockFrame.statusText:GetHeight() == 12 and editor.MockFrame.statusText:IsShown(),
    "a hidden live status region must not collapse the preview")
for _, scale in ipairs({ 0.5, 1, 2, 1.5 }) do
    status.fontScale = scale
    editor:Refresh()
    assert(editor.MockFrame.statusText:GetHeight() == 12,
        "the hidden-region fallback height must not change with font scaling")
end
real.statusText:SetHeight(24)
real.statusText:Show()
editor:Refresh()
assert(editor.MockFrame.statusText.font == "live-status" and editor.MockFrame.statusText.size == 18
    and editor.MockFrame.statusText.flags == "THICKOUTLINE"
    and editor.MockFrame.statusText:GetJustifyV() == "MIDDLE" and editor.MockFrame.statusText:GetText() == "100%"
    and editor.MockFrame.statusText.color[1] == 0.6,
    "preview must use grey sample status text and the live font without scaling it twice")
status.colorMode = "CUSTOM"
status.color = { r = 0.2, g = 0.4, b = 0.8 }
editor:Refresh()
assert(editor.MockFrame.statusText.color[1] == 0.2 and editor.MockFrame.statusText.color[3] == 0.8,
    "custom status text color must override the preview default")
status.colorMode = "CLASS"
editor:Refresh()
assert(editor.MockFrame.statusText.color[1] == 0.2 and editor.MockFrame.statusText.color[3] == 0.8,
    "class status text color must override the preview default")
status.colorMode = "DEFAULT"
editor:Refresh()
assert(editor.MockFrame.statusText.color[1] == 0.6 and editor.MockFrame.statusText.color[2] == 0.6,
    "returning to default must restore the grey preview color")
assert(status.previewBaseFontSize == 12, "persist the live unscaled status font size")
real.statusText:SetFont("live-status", 14, "THICKOUTLINE")
editor:Refresh()
assert(status.previewBaseFontSize == 14 and editor.MockFrame.statusText.size == 21,
    "an unscaled live font must become the new cached baseline")
real.statusText:SetFont("live-status", 21, "THICKOUTLINE")
real.statusText._ffBaseFontSize, real.statusText._ffLastFontSize = 14, 21
editor:Refresh()
assert(status.previewBaseFontSize == 14 and editor.MockFrame.statusText.size == 21,
    "a scaled live font must preserve its unscaled baseline")
real.statusText:SetFont("live-status", 18, "THICKOUTLINE")
real.statusText._ffBaseFontSize, real.statusText._ffLastFontSize = 12, 18
for _, text in ipairs({ "", " ", "42%" }) do
    real.statusText:SetText(text)
    editor:Select("statusText")
    editor:Refresh()
    assert(editor.MockFrame.statusText:GetText() == "100%",
        "status text must stay visible with sample data while editing, regardless of live text")
end
editor:Refresh()
assert(editor.MockFrame.statusText.size == 18, "repeated refreshes must not compound live font scaling")
for _, scale in ipairs({ 0.5, 1, 2, 1.5 }) do
    status.fontScale = scale
    editor:Refresh()
    assert(editor.MockFrame.statusText.size == 12 * scale
        and editor.MockFrame.statusText:GetWidth() == 174 and editor.MockFrame.statusText:GetHeight() == 24
        and editor.StatusBounds:GetWidth() == 174 and editor.StatusBounds:GetHeight() == 24,
        "font scaling must change only the text, not the live status container or selection bounds")
end
real.statusText:SetHeight(8)
status.fontScale = 0.5
editor:Refresh()
assert(editor.MockFrame.statusText.size == 6 and editor.MockFrame.statusText:GetHeight() == 8,
    "a usable live height must not be inflated by the unscaled font size")
real.statusText:SetHeight(24)
status.fontScale = 1.5
editor:Refresh()
real.statusText:ClearAllPoints()
real.statusText:SetPoint("TOPLEFT", real.roleIcon, "BOTTOMRIGHT", 7, -3)
real.statusText:SetJustifyH("LEFT")
editor:Refresh()
assert(editor.MockFrame.statusText.points[1][1] == "BOTTOMLEFT"
    and editor.MockFrame.statusText.points[1][2] == editor.MockFrame
    and editor.MockFrame.statusText:GetJustifyH() == "CENTER",
    "changing live layout anchors must not move Follow Edit Mode status text")
status.placementMode = "CUSTOM"
editor:Refresh()
assert(editor.MockFrame.statusText:GetWidth() == 174 and editor.MockFrame.statusText:GetHeight() == 24,
    "custom placement must span the health bar with configured padding")
editor:Select("statusText")
editor.target = "HEALTHBAR"
editor.MockFrame.healthBar.rect = { 100, 100, 180, 51 }
editor.MockFrame.statusText.rect = { 120, 110, 130, 24 }
cursorX, cursorY = 130 * 2, 130 * 2
editor:StartDrag("statusText", editor.statusOverlay)
assert(editor.DragCopy.width == 174 and editor.DragCopy.height == 24
    and editor.DragCopy.Text:GetJustifyV() == "TOP",
    "drag copies must preserve the status region and its text alignment")
editor:RestoreDrag()
for _, example in ipairs({ { "TOP", 151 }, { "MIDDLE", 137.5 }, { "BOTTOM", 124 } }) do
    cursorX, cursorY = 260, 260
    editor:StartDrag("statusText", editor.statusOverlay)
    local scale = editor.DragCopy:GetEffectiveScale()
    cursorX = (100 - editor.dragOffsetX) * scale
    cursorY = (example[2] - editor.dragOffsetY) * scale
    local drop = assert(editor:UpdateDrag())
    assert(drop.position == example[1] and drop.alignment == "MIDDLE",
        "status drag must snap to the centered " .. example[1] .. " slot")
    editor:StopDrag()
    assert(status.inside.position == example[1], "status drag must save " .. example[1])
end
Choose(editor.TargetDropdown, "Unit Frame")
editor.MockFrame.rect = { 100, 100, 180, 60 }
cursorX, cursorY = 260, 260
editor:StartDrag("statusText", editor.statusOverlay)
assert(editor.dragTarget == "FRAME", "status dragging must retain the selected drag frame")
local dragScale = editor.DragCopy:GetEffectiveScale()
cursorX = (100 - editor.dragOffsetX) * dragScale
cursorY = (160 - editor.dragOffsetY) * dragScale
editor:StopDrag()
assert(status.anchorTarget == "FRAME" and status.inside.position == "TOP",
    "dropping status text on the unit frame must save its anchor and position")
assert(editor:ApplySlot("statusText", "HEALTHBAR", "TOP", "MIDDLE"))
editor.dragElement, editor.dragTarget = "statusText", "HEALTHBAR"
editor:UpdatePinPreview({ position = "TOP", alignment = "MIDDLE" })
local ghostPoint = editor.PlacementGhost.points[1]
assert(ghostPoint[2] == editor.MockFrame.healthBar and ghostPoint[1] == "TOPLEFT"
    and editor.PlacementGhost.points[2][1] == "TOPRIGHT",
    "status drag ghost must span the health bar at the selected vertical position")
editor:RestoreDrag()
local secret = {}
rawset(_G, "issecretvalue", function(value) return value == secret end)
local getText, getFont = real.statusText.GetText, real.statusText.GetFont
real.statusText.GetText = function() return secret end
real.statusText.GetFont = function() return secret, secret, secret end
editor:Refresh()
assert(editor.MockFrame.statusText:GetText() == "100%" and editor.MockFrame.statusText.font == "font",
    "sample text and default font must work with restricted live values")
assert(editor.MockFrame.statusText.size == 18 and status.previewBaseFontSize == 12,
    "restricted live fonts must reuse the persisted unscaled size")
real.statusText.GetText, real.statusText.GetFont = getText, getFont
rawset(_G, "issecretvalue", nil)
function real:GetPowerBarUsedHeight() return 0 end
editor:Refresh()
assert(editor.MockFrame.powerBar:IsShown() and editor.MockFrame.powerBarUsedHeight == 9,
    "the preview must retain the last live power bar height when the live bar is hidden")
local writes, frameUpdates = 0, 0
local originalWrite, originalUpdate = addon.DB.storage.SetValue, FoxFrames.UpdateFrames
addon.DB.storage.SetValue = function(...) writes = writes + 1; return originalWrite(...) end
FoxFrames.UpdateFrames = function(...) frameUpdates = frameUpdates + 1; return originalUpdate(...) end
editor.PowerBar:SetChecked(false)
editor.PowerBar.scripts.OnClick(editor.PowerBar)
assert(not editor.MockFrame.powerBar:IsShown() and editor.MockFrame.powerBarUsedHeight == 0
    and editor.MockFrame.healthBar.points[2][5] == 1,
    "hiding the preview power bar must expand the health bar")
function real:GetPowerBarUsedHeight() return 12 end
editor:Refresh()
function real:GetPowerBarUsedHeight() return 0 end
editor.PowerBar:SetChecked(true)
editor.PowerBar.scripts.OnClick(editor.PowerBar)
assert(editor.MockFrame.powerBar:IsShown() and editor.MockFrame.powerBarUsedHeight == 12
    and editor.MockFrame.healthBar.points[2][5] == 13 and writes == 0 and frameUpdates == 0,
    "the latest live height must be retained while the preview is hidden without updating live frames")
addon.DB.storage.SetValue, FoxFrames.UpdateFrames = originalWrite, originalUpdate
addon.Blizzard.GetFrames = function() return {} end
editor:Refresh()
assert(editor.MockFrame.width == 110 and editor.MockFrame.height == 46,
    "preview must fall back when a live frame is unavailable")
assert(editor.MockFrame.powerBarUsedHeight == 12, "the last live power bar height must survive a missing live frame")
assert(editor.MockFrame.healthBar.texture == "Interface\\TargetingFrame\\UI-StatusBar",
    "preview fallback must match FoxAuras when no live texture is available")
assert(editor.MockFrame.statusText:GetText() == "100%" and editor.MockFrame.statusText.font == "font",
    "preview must restore its sample text and font when the live frame is unavailable")
status.placementMode = "BLIZZARD"
editor:Refresh()
assert(editor.MockFrame.statusText.points[1][1] == "BOTTOMLEFT"
    and editor.MockFrame.statusText:GetJustifyH() == "CENTER"
    and editor.MockFrame.statusText:GetJustifyV() == "MIDDLE",
    "Follow Edit Mode status text must also be centered without a live frame")
local fallbackWidth, fallbackHeight = editor.MockFrame.statusText:GetWidth(), editor.MockFrame.statusText:GetHeight()
for _, scale in ipairs({ 0.5, 1, 2, 1.5 }) do
    status.fontScale = scale
    editor:Refresh()
    assert(editor.MockFrame.statusText.size == 12 * scale
        and editor.MockFrame.statusText:GetWidth() == fallbackWidth
        and editor.MockFrame.statusText:GetHeight() == fallbackHeight
        and math.abs(editor.StatusBounds:GetWidth() - fallbackWidth) < 0.000001
        and math.abs(editor.StatusBounds:GetHeight() - fallbackHeight) < 0.000001,
        "fallback status container height must not change with font scaling")
end
addon.DB.db = { GetProfiles = function() return { "Layout: Test" } end }
addon.DB.storage.GetCurrentProfile = function() return "Layout: Test" end
addon.GlobalsDB = { db = { global = {} } }
addon.MinimapButton = { GetShowPreference = function() return true end, UpdateVisibility = function() end }
assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
addon.FramesSettings:Create(editor.GeneralSettingsPage)
FoxFrames:OpenSettings()
assert(editor.activeTab == "settings" and addon.FramesSettings.Content
    and not addon.FramesSettings.warning:IsShown(), "the real settings page must open inside the shared window")
editor:Open("name")
assert(editor.activeTab == "positions" and editor.PositionPage:IsShown(),
    "returning from the real settings page must restore the position editor")
rawset(_G, "EditModeSystemSelectionBaseMixin", {})
assert(loadfile("Settings/PositionEditor.lua"))("FoxFrames", addon)
local nativeEditor = addon.PositionEditor
nativeEditor:Open("healthBar")
assert(nativeEditor.healthBarOverlay.Highlight:IsShown()
    and nativeEditor.healthBarOverlay.Highlight.template == "EditModeSystemSelectionBaseTemplate"
    and nativeEditor.healthBarOverlay.Highlight.TopEdge:IsShown()
    and not nativeEditor.healthBarOverlay.Highlight.Center:IsShown()
    and nativeEditor.nameOverlay.Highlight.Center:IsShown()
    and nativeEditor.nameOverlay.Highlight.template == "EditModeSystemSelectionBaseTemplate",
    "health bar selection must retain Blizzard's glow without its center, leaving other selections unchanged")
assert(not nativeEditor.resourceBarOverlay.Highlight.Center:IsShown(),
    "the resource bar glow must also leave its texture unobscured")
missingSelectionCenter = true
assert(loadfile("Settings/PositionEditor.lua"))("FoxFrames", addon)
local fallbackEditor = addon.PositionEditor
fallbackEditor:Open("healthBar")
assert(fallbackEditor.healthBarOverlay.Highlight:IsShown()
    and not fallbackEditor.healthBarOverlay.Highlight.template
    and #fallbackEditor.healthBarOverlay.Highlight.children == 4,
    "a missing native center must fall back to an unfilled outline")
print("Position editor tests passed")
