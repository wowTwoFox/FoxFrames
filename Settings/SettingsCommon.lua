local addonName, addon = ...

local Constants = addon.Constants
local DB = addon.DB
local Utils = addon.Utils

local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local SettingsCommon = {}
addon.SettingsCommon = SettingsCommon

SettingsCommon.ANCHOR_POINT_LABELS = {
    [Constants.ANCHOR_POINTS.TOPLEFT] = "Top Left",
    [Constants.ANCHOR_POINTS.TOP] = "Top",
    [Constants.ANCHOR_POINTS.TOPRIGHT] = "Top Right",
    [Constants.ANCHOR_POINTS.LEFT] = "Left",
    [Constants.ANCHOR_POINTS.CENTER] = "Center",
    [Constants.ANCHOR_POINTS.RIGHT] = "Right",
    [Constants.ANCHOR_POINTS.BOTTOMLEFT] = "Bottom Left",
    [Constants.ANCHOR_POINTS.BOTTOM] = "Bottom",
    [Constants.ANCHOR_POINTS.BOTTOMRIGHT] = "Bottom Right",
}

SettingsCommon.POSITION_LABELS = {
    INSIDE_TOP = "Inside: Top",
    INSIDE_CENTER = "Inside: Center",
    INSIDE_BOTTOM = "Inside: Bottom",
    OUTSIDE_START = "Outside: Before",
    OUTSIDE_END = "Outside: After",
}

SettingsCommon.POSITION_ORDER = {
    "INSIDE_TOP", "INSIDE_CENTER", "INSIDE_BOTTOM",
    "OUTSIDE_START", "OUTSIDE_END",
}

-- Raid frames touch their neighbours, so anything outside a frame would sit on another player's frame.
SettingsCommon.INSIDE_POSITION_ORDER = { "INSIDE_TOP", "INSIDE_CENTER", "INSIDE_BOTTOM" }

SettingsCommon.ALIGNMENT_LABELS = {
    START = "Start",
    CENTER = "Middle",
    END = "End",
}

SettingsCommon.ALIGNMENT_ORDER = { "START", "CENTER", "END" }

SettingsCommon.INSIDE_POSITION_LABELS = {
    TOP = "Top",
    MIDDLE = "Middle",
    BOTTOM = "Bottom",
}
SettingsCommon.INSIDE_POSITION_ORDER = { "TOP", "MIDDLE", "BOTTOM" }
SettingsCommon.INSIDE_ALIGN_LABELS = {
    START = "Left",
    MIDDLE = "Center",
    END = "Right",
}
SettingsCommon.INSIDE_ALIGN_ORDER = { "START", "MIDDLE", "END" }

SettingsCommon.FRAME_ANCHOR_TARGET_LABELS = {
    [DB.FRAME_ANCHOR_TARGETS.FRAME] = "Unit Frame",
    [DB.FRAME_ANCHOR_TARGETS.HEALTHBAR] = "Health Bar",
}

SettingsCommon.GROWTH_DIRECTION_LABELS = {
    [Constants.GROWTH_DIRECTIONS.RIGHT] = "Right",
    [Constants.GROWTH_DIRECTIONS.LEFT] = "Left",
    [Constants.GROWTH_DIRECTIONS.DOWN] = "Down",
    [Constants.GROWTH_DIRECTIONS.UP] = "Up",
}

function SettingsCommon.ValidateSettingsPath(path)
    if DB.storage and type(path) == "string" and path ~= "" then
        DB.storage:ValidatePathExists(path)
    end
end

function SettingsCommon:GetTextures()
    local alreadyAddedPaths = {}

    local textures = {{
        path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
        name = "Raid",
    }, {
        path = "Interface\\Buttons\\WHITE8X8",
        name = "Flat",
    }}

    for _, texture in ipairs(textures) do
        if texture.path then
            alreadyAddedPaths[texture.path] = texture.name
        end
    end

    local LSM = LibStub("LibSharedMedia-3.0", true)
    if LSM then
        local statusBarTextures = LSM:List("statusbar")
        for _, name in pairs(statusBarTextures) do
            local path = LSM:Fetch("statusbar", name)
            if path and not alreadyAddedPaths[path] then
                alreadyAddedPaths[path] = name
                table.insert(textures, {
                    path = path,
                    name = name,
                })
            end
        end
    end

    return textures
end

function SettingsCommon:RefreshSettingsLayout()
	if SettingsInbound and SettingsInbound.RepairDisplay then
		SettingsInbound.RepairDisplay()
		return
	end
	if SettingsPanel and SettingsPanel.RepairDisplay then
		SettingsPanel:RepairDisplay()
		return
	end
end

function SettingsCommon:AddFrameSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    assert(type(onChanged) == "function", "FoxFrames: AddFrameSettings requires onChanged callback")

    if not (category and path) then
        return
    end

    if not DB.storage then
        return
    end

    SettingsCommon.ValidateSettingsPath(path)

    local _, defaults = DB.storage:GetValueAndDefaultAtPath(path)
    defaults = type(defaults) == "table" and defaults or {}
    local defaultPosition = Utils:SanitizeOption(defaults.position, DB.POSITIONS) or DB.POSITIONS.INSIDE_CENTER
    local defaultAlign = Utils:SanitizeOption(defaults.align, DB.ALIGNMENTS) or DB.ALIGNMENTS.CENTER
    local defaultAnchorTarget = Utils:SanitizeOption(defaults.anchorTarget, DB.FRAME_ANCHOR_TARGETS) or DB.FRAME_ANCHOR_TARGETS.FRAME
    local defaultPositionOffset = Utils:ClampInteger(defaults.positionOffset, -40, 40, 0)
    local defaultAlignOffset = Utils:ClampInteger(defaults.alignOffset, -40, 40, 0)

    self:CreateDropdown(category, {
        path = path .. ".anchorTarget",
        name = "Anchor To",
        default = defaultAnchorTarget,
        values = SettingsCommon.FRAME_ANCHOR_TARGET_LABELS,
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, DB.FRAME_ANCHOR_TARGETS) or fallback
        end,
        onChanged = function()
            onChanged("anchorTarget")
        end,
        desc = "Place this element relative to the whole unit frame or only the health bar.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })

    self:CreateDropdown(category, {
        path = path .. ".position",
        name = "Position",
        default = defaultPosition,
        values = SettingsCommon.POSITION_LABELS,
        order = opts.insideOnly and SettingsCommon.INSIDE_POSITION_ORDER or SettingsCommon.POSITION_ORDER,
        sanitize = function(value, fallback)
            local position = Utils:SanitizeOption(value, DB.POSITIONS)
            if position and opts.insideOnly and not SettingsCommon.POSITION_LABELS[position]:find("^Inside") then
                return fallback
            end
            return position or fallback
        end,
        onChanged = function()
            onChanged("position")
        end,
        desc = "Inside places the element within the frame. Outside places it next to the frame: Before is left or above, After is right or below.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })

    self:CreateSlider(category, {
        path = path .. ".positionOffset",
        name = "Position Offset",
        min = -40,
        max = 40,
        step = 1,
        formatter = function(value)
            return string.format("%ipx", Utils:ClampInteger(value, -40, 40, defaultPositionOffset))
        end,
        sanitize = function(value, fallback)
            return Utils:ClampInteger(value, -40, 40, fallback)
        end,
        onChanged = function()
            onChanged("positionOffset")
        end,
        desc = "Gap between the element and the frame edge. Positive moves further inside for Inside positions and further out for Outside ones. For Inside: Center, positive moves down.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })

    self:CreateDropdown(category, {
        path = path .. ".align",
        name = "Align",
        default = defaultAlign,
        values = SettingsCommon.ALIGNMENT_LABELS,
        order = SettingsCommon.ALIGNMENT_ORDER,
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, DB.ALIGNMENTS) or fallback
        end,
        onChanged = function()
            onChanged("align")
        end,
        desc = "Which part of the chosen side to line up with. Start is the left or top, Middle is the center, and End is the right or bottom.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })

    self:CreateSlider(category, {
        path = path .. ".alignOffset",
        name = "Alignment Offset",
        min = -40,
        max = 40,
        step = 1,
        formatter = function(value)
            return string.format("%ipx", Utils:ClampInteger(value, -40, 40, defaultAlignOffset))
        end,
        sanitize = function(value, fallback)
            return Utils:ClampInteger(value, -40, 40, fallback)
        end,
        onChanged = function()
            onChanged("alignOffset")
        end,
        desc = "Slides the element along the aligned edge. Positive moves away from the edge chosen in Align. When centered, positive moves right (or up beside the frame).",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:AddInsidePlacementSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    assert(type(onChanged) == "function", "FoxFrames: AddInsidePlacementSettings requires onChanged callback")
    if not (category and path and DB.storage) then return end

    SettingsCommon.ValidateSettingsPath(path)
    local modeElement = self:CreateDropdown(category, {
        path = path .. ".placementMode",
        name = "Mode",
        values = { CUSTOM = "Custom", BLIZZARD = "Follow Edit Mode" },
        order = { "CUSTOM", "BLIZZARD" },
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, DB.TEXT_PLACEMENT_MODES) or fallback
        end,
        onChanged = function()
            onChanged("placementMode")
            SettingsCommon:RefreshSettingsLayout()
        end,
        desc = "Follow Edit Mode restores Blizzard's text position. Custom uses FoxAuras-style inside placement.",
        prefix = prefix,
        expandWith = opts.expandWith,
    })

    local customParentCheck = function()
        return DB.storage:GetOptionAtPath(path .. ".placementMode", DB.TEXT_PLACEMENT_MODES) == "CUSTOM"
    end
    local anchorTargets = opts.allowNameAnchor and DB.STATUS_ANCHOR_TARGETS or DB.FRAME_ANCHOR_TARGETS
    local anchorLabels = SettingsCommon.FRAME_ANCHOR_TARGET_LABELS
    if opts.allowNameAnchor then
        anchorLabels = { FRAME = "Unit Frame", HEALTHBAR = "Health Bar", NAME = "Player Name" }
    end
    local function IsNameAnchor()
        return DB.storage:GetOptionAtPath(path .. ".anchorTarget", anchorTargets) == "NAME"
    end
    local function ShowForTarget(element, nameAnchor)
        if opts.allowNameAnchor and element and element.AddShownPredicate then
            element:AddShownPredicate(function() return IsNameAnchor() == nameAnchor end)
        end
    end

    self:CreateDropdown(category, {
        path = path .. ".anchorTarget",
        name = "Anchor To",
        values = anchorLabels,
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, anchorTargets) or fallback
        end,
        onChanged = function()
            onChanged("anchorTarget")
            if opts.allowNameAnchor then SettingsCommon:RefreshSettingsLayout() end
        end,
        desc = opts.allowNameAnchor and "Place status text inside the unit frame or health bar, or beside the player name."
            or "Place text relative to the whole unit frame or only the health bar.",
        prefix = prefix,
        parent = modeElement,
        parentCheck = customParentCheck,
        expandWith = opts.expandWith,
    })

    local insidePosition = self:CreateDropdown(category, {
        path = path .. ".inside.position",
        name = "Inside Position",
        values = SettingsCommon.INSIDE_POSITION_LABELS,
        order = SettingsCommon.INSIDE_POSITION_ORDER,
        sanitize = function(value, fallback)
            return ({ TOP = "TOP", MIDDLE = "MIDDLE", BOTTOM = "BOTTOM" })[value] or fallback
        end,
        onChanged = function() onChanged("inside.position") end,
        desc = "Choose the vertical placement inside the selected frame or health bar.",
        prefix = prefix,
        parent = modeElement,
        parentCheck = customParentCheck,
        expandWith = opts.expandWith,
    })

    local insideAlign = self:CreateDropdown(category, {
        path = path .. ".inside.align",
        name = "Inside Align",
        values = SettingsCommon.INSIDE_ALIGN_LABELS,
        order = SettingsCommon.INSIDE_ALIGN_ORDER,
        sanitize = function(value, fallback)
            return ({ START = "START", MIDDLE = "MIDDLE", END = "END" })[value] or fallback
        end,
        onChanged = function() onChanged("inside.align") end,
        desc = "Choose Left, Center, or Right across the selected inside position.",
        prefix = prefix,
        parent = modeElement,
        parentCheck = customParentCheck,
        expandWith = opts.expandWith,
    })

    local insideVerticalPadding = self:CreateSlider(category, {
        path = path .. ".inside.verticalPadding",
        name = "Vertical Padding",
        min = -10,
        max = 40,
        step = 1,
        formatter = function(value)
            return string.format("%ipx", Utils:ClampInteger(value, -10, 40, 2))
        end,
        sanitize = function(value, fallback)
            return Utils:ClampInteger(value, -10, 40, fallback)
        end,
        onChanged = function() onChanged("inside.verticalPadding") end,
        desc = "Inset from the top or bottom edge.",
        prefix = prefix,
        parent = modeElement,
        parentCheck = customParentCheck,
        expandWith = opts.expandWith,
    })

    local insideHorizontalPadding = self:CreateSlider(category, {
        path = path .. ".inside.horizontalPadding",
        name = "Horizontal Padding",
        min = -10,
        max = 40,
        step = 1,
        formatter = function(value)
            return string.format("%ipx", Utils:ClampInteger(value, -10, 40, 2))
        end,
        sanitize = function(value, fallback)
            return Utils:ClampInteger(value, -10, 40, fallback)
        end,
        onChanged = function() onChanged("inside.horizontalPadding") end,
        desc = "Inset from the left or right edge.",
        prefix = prefix,
        parent = modeElement,
        parentCheck = customParentCheck,
        expandWith = opts.expandWith,
    })
    for _, element in ipairs({ insidePosition, insideVerticalPadding, insideAlign, insideHorizontalPadding }) do
        ShowForTarget(element, false)
    end

    if opts.allowNameAnchor then
        local outsidePosition = self:CreateDropdown(category, {
            path = path .. ".outside.position",
            name = "Outside Edge",
            values = { TOP = "Top", BOTTOM = "Bottom", LEFT = "Left", RIGHT = "Right" },
            order = { "TOP", "BOTTOM", "LEFT", "RIGHT" },
            sanitize = function(value, fallback)
                return ({ TOP = "TOP", BOTTOM = "BOTTOM", LEFT = "LEFT", RIGHT = "RIGHT" })[value] or fallback
            end,
            onChanged = function() onChanged("outside.position") end,
            desc = "Choose the edge of the player name to place status text beside.",
            prefix = prefix, parent = modeElement, parentCheck = customParentCheck, expandWith = opts.expandWith,
        })
        local outsideAlign = self:CreateDropdown(category, {
            path = path .. ".outside.align",
            name = "Alignment",
            values = { START = "Start", MIDDLE = "Middle", END = "End" },
            order = { "START", "MIDDLE", "END" },
            sanitize = function(value, fallback)
                return ({ START = "START", MIDDLE = "MIDDLE", END = "END" })[value] or fallback
            end,
            onChanged = function() onChanged("outside.align") end,
            desc = "Choose Start, Middle, or End along the selected outside edge.",
            prefix = prefix, parent = modeElement, parentCheck = customParentCheck, expandWith = opts.expandWith,
        })
        local outsidePadding = {}
        for _, axis in ipairs({ "vertical", "horizontal" }) do
            local label = axis == "vertical" and "Vertical" or "Horizontal"
            outsidePadding[#outsidePadding + 1] = self:CreateSlider(category, {
                path = path .. ".outside." .. axis .. "Padding",
                name = label .. " Padding", min = -10, max = 40, step = 1,
                formatter = function(value) return string.format("%ipx", Utils:ClampInteger(value, -10, 40, 2)) end,
                sanitize = function(value, fallback) return Utils:ClampInteger(value, -10, 40, fallback) end,
                onChanged = function() onChanged("outside." .. axis .. "Padding") end,
                desc = axis == "vertical" and "Distance from a top or bottom edge, or inset along a side edge."
                    or "Distance from a left or right edge, or inset along a top or bottom edge.",
                prefix = prefix, parent = modeElement, parentCheck = customParentCheck, expandWith = opts.expandWith,
            })
        end
        ShowForTarget(outsidePosition, true)
        ShowForTarget(outsideAlign, true)
        for _, element in ipairs(outsidePadding) do ShowForTarget(element, true) end
    end
end

function SettingsCommon:AddTextSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    assert(type(onChanged) == "function", "FoxFrames: AddTextSettings requires onChanged callback")

    if not (category and path) then
        return
    end

    if not DB.storage then
        return
    end

    SettingsCommon.ValidateSettingsPath(path)

    local _, defaults = DB.storage:GetValueAndDefaultAtPath(path)
    defaults = type(defaults) == "table" and defaults or {}
    local defaultOpacity = Utils:SanitizeOpacity(defaults.opacity, 1)

    local function OnChanged(settingKey)
        onChanged(settingKey)
    end

    self:CreateSlider(category, {
        path = path .. ".fontScale",
        name = "Font Scale",
        min = 0.5,
        max = 2,
        step = 0.05,
        formatter = function(value)
            return string.format("%d%%", Utils:ClampInteger(value * 100, 50, 200, 100))
        end,
        sanitize = function(value, fallback)
            return Utils:RoundToDecimals(Utils:ClampNumber(value, 0.5, 2, fallback), 2, 1)
        end,
        onChanged = function()
            OnChanged("fontScale")
        end,
        desc = "Scale the font size chosen by Blizzard for this frame.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })

    self:CreateSlider(category, {
        path = path .. ".opacity",
        name = "Opacity",
        min = 0,
        max = 1,
        step = 0.01,
        formatter = function(value)
            return string.format(
                "%d%%",
                Utils:ClampInteger((value and (value * 100) or nil), 0, 100, (defaultOpacity or 1) * 100)
            )
        end,
        sanitize = function(value, fallback)
            return Utils:SanitizeOpacity(value, fallback)
        end,
        onChanged = function()
            OnChanged("opacity")
        end,
        desc = "Adjust opacity for text on frames.",
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:AddColorSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil
    local modeValues = type(opts.modeValues) == "table" and opts.modeValues or nil
    local modeOrder = type(opts.modeOrder) == "table" and opts.modeOrder or nil

    assert(type(onChanged) == "function", "FoxFrames: AddColorSettings requires onChanged callback")

    if not (category and path and modeValues and modeOrder) then
        return
    end

    if not DB.storage then
        return
    end

    SettingsCommon.ValidateSettingsPath(path)

    local _, defaults = DB.storage:GetValueAndDefaultAtPath(path)
    defaults = type(defaults) == "table" and defaults or {}
    local defaultColor = Utils:SanitizeColor(defaults.color, { r = 1, g = 1, b = 1 })
    local modePath = opts.modePath

    local modeElement = self:CreateDropdown(category, {
        path = modePath,
        name = "Color",
        values = modeValues,
        order = modeOrder,
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, opts.modeEnum) or fallback
        end,
        onChanged = function(_)
            onChanged("colorMode")
            self:RefreshSettingsLayout()
        end,
        prefix = prefix,
        expandWith = opts.expandWith,
        desc = opts.modeDesc,
    })

    local colorElement = SettingsLib:CreateColorOverrides(category, {
        key = path .. ".color",
        entries = {
            { key = path, label = "Color" },
        },
        getColor = function()
            local color = Utils:SanitizeColor(DB.storage:GetValueAtPath(path .. ".color"), defaultColor)
            return color.r, color.g, color.b
        end,
        setColor = function(_, r, g, b)
            DB.storage:SetValue(path .. ".color", Utils:SanitizeColor({ r = r, g = g, b = b }, defaultColor))
            onChanged("color")
        end,
        getDefaultColor = function()
            return defaultColor.r, defaultColor.g, defaultColor.b
        end,
        hasOpacity = false,
        parent = modeElement,
        expandWith = opts.expandWith,
        parentCheck = function()
            return DB.storage:GetOptionAtPath(modePath, opts.modeEnum) == "CUSTOM"
        end,
        minHeight = 36,
    })
    if colorElement and colorElement.AddShownPredicate then
        colorElement:AddShownPredicate(function()
            return DB.storage:GetOptionAtPath(modePath, opts.modeEnum) == "CUSTOM"
        end)
    end
end

return SettingsCommon
