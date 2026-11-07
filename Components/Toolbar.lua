local _, addon = ...

-- The user-facing icon toolbar, moved with Edit Mode. Its position is saved per Edit Mode layout,
-- while selected actions and their order are shared. Debug-only actions require debug logging.
local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Utils = assert(addon.Utils, "FoxFrames: Utils missing (load order issue)")

addon.BUFF_ORGANIZER_ICON = "Interface\\Icons\\Spell_Holy_Renew"

local ICON_SIZE = 36
local DEFAULT_POSITION = { point = "TOP", x = 0, y = -80 }

local ACTIONS = {
    settings = {
        name = "Settings",
        description = "Open or close the FoxFrames settings.",
        icon = "Interface\\Icons\\INV_Misc_Gear_02",
        onClick = function()
            if SettingsPanel and SettingsPanel:IsShown() then
                HideUIPanel(SettingsPanel)
            else
                FF:OpenSettings()
            end
        end,
    },
    dots = {
        name = "Buff Organizer",
        description = "Open or close the buff organizer.",
        icon = addon.BUFF_ORGANIZER_ICON,
        onClick = function()
            local organizer = addon.DotOrganizer
            if not organizer then
                return
            end
            if organizer.Frame and organizer.Frame:IsShown() then
                organizer.Frame:Hide()
            else
                organizer:Open()
            end
        end,
    },
    cooldowns = {
        name = "Cooldown Manager",
        description = "Open or close the Cooldown Manager settings.",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_03",
        onClick = function()
            local panel = CooldownViewerSettings
            if not panel then
                return
            end
            if panel.TogglePanel then
                panel:TogglePanel()
            else
                panel:SetShown(not panel:IsShown())
            end
        end,
    },
    clickCasting = {
        name = "Click Casting",
        description = "Open or close the click casting bindings.",
        icon = "Interface\\Icons\\INV_Gauntlets_16",
        onClick = function()
            if InCombatLockdown() then
                return
            end
            if not ClickBindingFrame and C_AddOns and C_AddOns.LoadAddOn then
                C_AddOns.LoadAddOn("Blizzard_ClickBindingUI")
            end
            if ClickBindingFrame and ClickBindingFrame:IsShown() then
                HideUIPanel(ClickBindingFrame)
            elseif ToggleClickBindingFrame then
                ToggleClickBindingFrame()
            elseif ClickBindingFrame then
                ShowUIPanel(ClickBindingFrame)
            end
        end,
    },
    macros = {
        name = "Macros",
        description = "Open or close the macro window.",
        atlas = "NPE_Icon",
        onClick = function()
            if MacroFrame and MacroFrame:IsShown() then
                HideUIPanel(MacroFrame)
            elseif ShowMacroFrame then
                ShowMacroFrame()
            end
        end,
    },
    editMode = {
        name = "Edit Mode",
        description = "Open or close Edit Mode to move frames.",
        icon = "Interface\\Icons\\INV_Misc_Wrench_01",
        onClick = function()
            local manager = EditModeManagerFrame
            if not manager then
                return
            end
            if manager:IsShown() then
                HideUIPanel(manager)
            elseif not InCombatLockdown() then
                ShowUIPanel(manager)
            end
        end,
    },
    reload = {
        name = "Reload UI",
        description = "Reload the user interface.",
        icon = "Interface\\Icons\\INV_Misc_EngGizmos_27",
        onClick = ReloadUI,
    },
    rebuildDots = {
        name = "Rebuild Dots",
        description = "Rebuild all dot indicators.",
        icon = "Interface\\Icons\\INV_Hammer_17",
        onClick = function() FF:RebuildDots() end,
        debugOnly = true,
    },
    toolbarOrganizer = {
        name = "Toolbar Organizer",
        description = "Open or close the toolbar organizer.",
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        onClick = function()
            local organizer = addon.ToolbarOrganizer
            if not organizer then
                FF:Print("The toolbar organizer has not loaded. Check the addon files and reload the UI.")
            elseif organizer.Frame and organizer.Frame:IsShown() then
                organizer.Frame:Hide()
            else
                organizer:Open()
            end
        end,
    },
}

local DEFAULT_ORDER = {
    "settings", "dots", "cooldowns", "clickCasting", "macros", "editMode", "reload", "rebuildDots",
}
local ACTION_ORDER = {
    "settings", "dots", "cooldowns", "clickCasting", "macros", "editMode", "reload", "rebuildDots",
    "toolbarOrganizer",
}

local DEFAULT_SETTINGS = { direction = "RIGHT", scale = 100, spacing = 2 }
local DIRECTIONS = {
    { text = "Right", value = "RIGHT" },
    { text = "Left", value = "LEFT" },
    { text = "Down", value = "DOWN" },
    { text = "Up", value = "UP" },
}

local toolbar

local function GetStore()
    local globals = addon.GlobalsDB
    local store = globals and globals.db and globals.db.global
    if type(store) ~= "table" then
        return nil
    end
    store.userToolbar = store.userToolbar or {}
    return store.userToolbar
end

function FF:GetToolbarActions()
    return ACTIONS, ACTION_ORDER
end

function FF:GetToolbarOrder()
    local store = GetStore()
    local saved = store and store.actions
    local source = type(saved) == "table" and saved or DEFAULT_ORDER
    local order, seen = {}, {}
    for _, id in ipairs(source) do
        if type(id) == "string" and not seen[id] then
            order[#order + 1] = id
            seen[id] = true
        end
    end
    return order
end

function FF:MoveToolbarAction(id, destination, before)
    local action = ACTIONS[id]
    if not action or (action.debugOnly and not Utils:IsDebugEnabled())
        or (destination ~= "toolbar" and destination ~= "available") then
        self:Print("Could not move toolbar action: invalid action or destination.")
        return false
    end
    local order = self:GetToolbarOrder()
    local oldIndex
    for index, existing in ipairs(order) do
        if existing == id then oldIndex = index; break end
    end
    if before ~= nil then
        local target = ACTIONS[before]
        if destination ~= "toolbar" or before == id or not target
            or (target.debugOnly and not Utils:IsDebugEnabled()) then
            self:Print("Could not move toolbar action: invalid insertion target.")
            return false
        end
        local found = false
        for _, existing in ipairs(order) do
            if existing == before then found = true; break end
        end
        if not found then
            self:Print("Could not move toolbar action: insertion target is not on the toolbar.")
            return false
        end
    end
    local store = GetStore()
    if not store then
        self:Print("Could not save toolbar actions: global settings are unavailable.")
        return false
    end
    if oldIndex then table.remove(order, oldIndex) end
    if destination == "toolbar" then
        local index = #order + 1
        if before then
            for i, existing in ipairs(order) do
                if existing == before then index = i; break end
            end
        end
        table.insert(order, index, id)
    end
    store.actions = order
    self:UpdateUserToolbarLayout()
    return true
end

function FF:ResetToolbarActions()
    local store = GetStore()
    if not store then
        self:Print("Could not reset toolbar actions: global settings are unavailable.")
        return false
    end
    store.actions = nil
    self:UpdateUserToolbarLayout()
    return true
end

function FF:IsToolbarEnabled()
    local store = GetStore()
    return not (store and store.enabled == false)
end

local function GetSetting(key)
    local store = GetStore()
    local value = store and store[key]
    if value == nil then
        return DEFAULT_SETTINGS[key]
    end
    return value
end

local function GetSavedPosition(layoutName)
    local store = GetStore()
    return store and store.positions and store.positions[layoutName or "default"]
end

-- Screen coordinates of a point on a frame.
local function ScreenPoint(frame, point)
    local left, bottom, width, height = frame:GetRect()
    if not left then
        return nil
    end
    local scale = frame:GetEffectiveScale()
    local x = left + (point:find("LEFT") and 0 or point:find("RIGHT") and width or width / 2)
    local y = bottom + (point:find("BOTTOM") and 0 or point:find("TOP") and height or height / 2)
    return x * scale, y * scale
end

local anchorRetries = 0

-- A position can be anchored to a named frame the toolbar was snapped to in Edit Mode. If that frame is not
-- available yet (for example party frames that have not been built), the saved screen position is used and
-- the anchor is retried shortly after.
local function ApplyPosition(layoutName)
    local saved = GetSavedPosition(layoutName)
    local point = saved and saved.point or DEFAULT_POSITION.point
    local x = saved and saved.x or DEFAULT_POSITION.x
    local y = saved and saved.y or DEFAULT_POSITION.y
    local anchor = saved and saved.anchor and _G[saved.anchor]
    toolbar:ClearAllPoints()
    if anchor then
        toolbar:SetPoint(point, anchor, saved.relativePoint or point, x, y)
    elseif saved and saved.anchor then
        toolbar:SetPoint(point, UIParent, "BOTTOMLEFT", saved.fallbackX or 0, saved.fallbackY or 0)
        if anchorRetries < 5 then
            anchorRetries = anchorRetries + 1
            C_Timer.After(2, function() ApplyPosition(layoutName) end)
        end
    else
        toolbar:SetPoint(point, UIParent, saved and saved.relativePoint or point, x, y)
    end
end

-- The corner of the toolbar its first icon sits in for each direction.
local START_CORNERS = { RIGHT = "TOPLEFT", LEFT = "TOPRIGHT", DOWN = "TOPLEFT", UP = "BOTTOMLEFT" }

-- Anchors the toolbar by the corner holding its first icon, so that icon stays put and the rest grow away
-- from it when the direction, scale or spacing change. centerX/centerY is where that icon's center must be.
-- Keeps the saved anchor frame, only changing the offset from it.
local function PinToFirstIcon(centerX, centerY, layoutName)
    local direction = GetSetting("direction")
    local corner = START_CORNERS[direction] or START_CORNERS.RIGHT
    local half = ICON_SIZE * GetSetting("scale") / 200
    local first = toolbar.firstVisible
    local screenScale = first:GetEffectiveScale()
    local cornerX = (corner:find("LEFT") and centerX - half or centerX + half) * screenScale
    local cornerY = (corner:find("TOP") and centerY + half or centerY - half) * screenScale

    local store = GetStore()
    local saved = store and store.positions and store.positions[layoutName or "default"]
    local anchorName = saved and saved.anchor
    local anchor = anchorName and _G[anchorName]
    local relativePoint = anchor and saved.relativePoint or "BOTTOMLEFT"
    local originX, originY = 0, 0
    if anchor then
        originX, originY = ScreenPoint(anchor, relativePoint)
        if not originX then
            return
        end
    end
    local scale = toolbar:GetEffectiveScale()
    local x, y = (cornerX - originX) / scale, (cornerY - originY) / scale
    toolbar:ClearAllPoints()
    toolbar:SetPoint(corner, anchor or UIParent, relativePoint, x, y)
    if store then
        store.positions = store.positions or {}
        store.positions[layoutName or "default"] = {
            point = corner,
            relativePoint = relativePoint,
            x = x,
            y = y,
            anchor = anchor and anchorName or nil,
            fallbackX = cornerX / scale,
            fallbackY = cornerY / scale,
        }
    end
end

local function GetActiveLayoutName()
    local editMode = LibStub("LibEQOLEditMode-1.0", true)
    return editMode and editMode.activeLayoutName or nil
end

-- Edit Mode reports a drop as an offset from the screen, so when the toolbar snapped to a named frame the
-- frame is taken from the snap recorded by SnapToFrame (or, for nudges, from the toolbar's current anchor).
local function SavePosition(_, layoutName, point, x, y)
    local store = GetStore()
    if store then
        local entry = { point = point, x = x, y = y }
        local snap = toolbar.recentSnap
        toolbar.recentSnap = nil
        if snap and GetTime() - snap.time < 1 and _G[snap.anchor] then
            entry = { point = snap.point, relativePoint = snap.relativePoint, x = snap.x, y = snap.y, anchor = snap.anchor }
        else
            local _, relativeTo, relativePoint = toolbar:GetPoint(1)
            local name = relativeTo and relativeTo ~= UIParent and relativeTo.GetName and relativeTo:GetName()
            if name and _G[name] == relativeTo then
                entry.anchor = name
                entry.relativePoint = relativePoint
            end
        end
        store.positions = store.positions or {}
        store.positions[layoutName or "default"] = entry
    end
    anchorRetries = 0
    ApplyPosition(layoutName)
    local first = toolbar.firstVisible
    local centerX, centerY
    if first then
        centerX, centerY = first:GetCenter()
    end
    if centerX and centerY then
        PinToFirstIcon(centerX, centerY, layoutName)
    end
end

local function CreateButton(parent, action)
    local button = addon.IconTile:Create(parent, ICON_SIZE)
    if action.atlas then
        button.Icon:SetAtlas(action.atlas)
    else
        button.Icon:SetTexture(action.icon)
    end
    button.action = action
    button.Text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
    button.Text:SetPoint("BOTTOM", button, "BOTTOM", 0, 3)
    button:SetScript("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == "LeftButton" and upInside then
            action.onClick()
        end
    end)
    button:SetScript("OnEnter", function(self)
        self.Highlight:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(action.name)
        GameTooltip:AddLine(action.description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.Highlight:Hide()
        GameTooltip:Hide()
    end)
    return button
end

-- Places the visible buttons in a row or column, updates their state text and sizes the toolbar around them.
function FF:UpdateUserToolbarLayout()
    if addon.ToolbarOrganizer then
        addon.ToolbarOrganizer:RefreshIfOpen()
    end
    if not toolbar then
        return
    end
    local direction = GetSetting("direction")
    local spacing = GetSetting("spacing")
    local size = ICON_SIZE * GetSetting("scale") / 100
    local vertical = direction == "UP" or direction == "DOWN"
    local first = toolbar.firstVisible
    local centerX, centerY
    if first and first:IsShown() then
        centerX, centerY = first:GetCenter()
    end
    local anchors = {
        RIGHT = { "LEFT", "RIGHT", spacing, 0 },
        LEFT = { "RIGHT", "LEFT", -spacing, 0 },
        DOWN = { "TOP", "BOTTOM", 0, -spacing },
        UP = { "BOTTOM", "TOP", 0, spacing },
    }
    local anchor = anchors[direction] or anchors.RIGHT
    local debug = Utils:IsDebugEnabled()
    local count = 0
    local previous
    for _, button in pairs(toolbar.buttons) do
        button:Hide()
    end
    local firstVisible
    for _, id in ipairs(self:GetToolbarOrder()) do
        local button = toolbar.buttons[id]
        if button and (not button.action.debugOnly or debug) then
            addon.IconTile:SetSize(button, size)
            local text = button.action.text
            button.Text:SetText(type(text) == "function" and text() or "")
            button:ClearAllPoints()
            if previous then
                button:SetPoint(anchor[1], previous, anchor[2], anchor[3], anchor[4])
            else
                button:SetPoint(START_CORNERS[direction] or "TOPLEFT", toolbar, START_CORNERS[direction] or "TOPLEFT", 0, 0)
            end
            button:Show()
            firstVisible = firstVisible or button
            previous = button
            count = count + 1
        end
    end
    toolbar.firstVisible = firstVisible
    local length = count * size + math.max(count - 1, 0) * spacing
    toolbar:SetSize(vertical and size or math.max(1, length), vertical and math.max(1, length) or size)
    if centerX and centerY and firstVisible then
        PinToFirstIcon(centerX, centerY, GetActiveLayoutName())
    end
end

FF.UpdateToolbar = FF.UpdateUserToolbarLayout

local function SetSetting(key, value)
    local store = GetStore()
    if store then
        store[key] = value
    end
    FF:UpdateUserToolbarLayout()
end

local function CreateToolbar()
    toolbar = CreateFrame("Frame", "FoxFramesToolbar", UIParent)
    toolbar.editModeName = "FoxFrames Icon Toolbar"
    toolbar:SetFrameStrata("MEDIUM")
    toolbar:SetClampedToScreen(true)

    toolbar.buttons = {}
    for _, id in ipairs(ACTION_ORDER) do
        local action = ACTIONS[id]
        if action then
            toolbar.buttons[id] = CreateButton(toolbar, action)
        end
    end
    FF:UpdateUserToolbarLayout()
    ApplyPosition()

    local editMode = LibStub("LibEQOLEditMode-1.0", true)
    if editMode then
        editMode:AddFrame(toolbar, SavePosition, DEFAULT_POSITION)
        -- Remember which frame Edit Mode snapped the toolbar to; the library's drop callback only reports screen
        -- coordinates.
        local snapToFrame = toolbar.SnapToFrame
        if snapToFrame then
            toolbar.SnapToFrame = function(self, frameInfo)
                snapToFrame(self, frameInfo)
                local point, relativeTo, relativePoint, x, y = self:GetPoint(1)
                local name = relativeTo and relativeTo ~= UIParent and relativeTo.GetName and relativeTo:GetName()
                if name and _G[name] == relativeTo then
                    self.recentSnap = {
                        time = GetTime(), anchor = name, point = point, relativePoint = relativePoint, x = x, y = y,
                    }
                end
            end
        end
        editMode:AddFrameSettings(toolbar, {
            {
                kind = editMode.SettingType.Dropdown,
                name = "Direction",
                default = DEFAULT_SETTINGS.direction,
                values = DIRECTIONS,
                get = function() return GetSetting("direction") end,
                set = function(_, value) SetSetting("direction", value) end,
            },
            {
                kind = editMode.SettingType.Slider,
                name = "Scale",
                default = DEFAULT_SETTINGS.scale,
                minValue = 50,
                maxValue = 150,
                valueStep = 5,
                formatter = function(value) return string.format("%d%%", value) end,
                get = function() return GetSetting("scale") end,
                set = function(_, value) SetSetting("scale", value) end,
            },
            {
                kind = editMode.SettingType.Slider,
                name = "Spacing",
                default = DEFAULT_SETTINGS.spacing,
                minValue = 0,
                maxValue = 30,
                valueStep = 1,
                get = function() return GetSetting("spacing") end,
                set = function(_, value) SetSetting("spacing", value) end,
            },
        })
        -- Some clients' Edit Mode templates read selection.system, which the library only creates for newer
        -- interface versions; give the overlay one so selecting the toolbar doesn't error.
        for _, child in ipairs({ toolbar:GetChildren() }) do
            if child.MouseOverHighlight and not child.system then
                child.system = { GetSystemName = function() return toolbar.editModeName end }
            end
        end
        editMode:RegisterCallback("layout", function(layoutName)
            ApplyPosition(layoutName)
        end)
        if editMode.activeLayoutName then
            ApplyPosition(editMode.activeLayoutName)
        end
    end
end

function FF:SetToolbarEnabled(enabled)
    local store = GetStore()
    if store then
        store.enabled = enabled and true or false
    end
    if toolbar then
        toolbar:SetShown(enabled and true or false)
    end
end

function FF:SetupUserToolbar()
    if not toolbar then
        CreateToolbar()
    end
    toolbar:SetShown(self:IsToolbarEnabled())
end
