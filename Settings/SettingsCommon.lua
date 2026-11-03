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
    OUTSIDE_LEFT = "Outside: Left of frame",
    OUTSIDE_RIGHT = "Outside: Right of frame",
    OUTSIDE_ABOVE = "Outside: Above frame",
    OUTSIDE_BELOW = "Outside: Below frame",
}

SettingsCommon.POSITION_ORDER = {
    "INSIDE_TOP", "INSIDE_CENTER", "INSIDE_BOTTOM",
    "OUTSIDE_LEFT", "OUTSIDE_RIGHT", "OUTSIDE_ABOVE", "OUTSIDE_BELOW",
}

SettingsCommon.ALIGNMENT_LABELS = {
    START = "Left / Top",
    CENTER = "Center / Middle",
    END = "Right / Bottom",
}

SettingsCommon.ALIGNMENT_ORDER = { "START", "CENTER", "END" }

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

local function ValidateSettingsPath(path)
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

    ValidateSettingsPath(path)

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
        order = SettingsCommon.POSITION_ORDER,
        sanitize = function(value, fallback)
            return Utils:SanitizeOption(value, DB.POSITIONS) or fallback
        end,
        onChanged = function()
            onChanged("position")
        end,
        desc = "Inside places the element within the frame. Outside places it next to the frame.",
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
        desc = "Which edge to line up with along the chosen position. Use left, center or right for Inside, Above and Below. Use top, middle or bottom for Left and Right of the frame.",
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

    ValidateSettingsPath(path)

    local _, defaults = DB.storage:GetValueAndDefaultAtPath(path)
    defaults = type(defaults) == "table" and defaults or {}
    local defaultFontSize = Utils:ClampInteger(defaults.fontSize, 8, 32, 10)
    local defaultOpacity = Utils:SanitizeOpacity(defaults.opacity, 1)

    local function OnChanged(settingKey)
        onChanged(settingKey)
    end

    self:CreateSlider(category, {
        path = path .. ".fontSize",
        name = "Size",
        min = 8,
        max = 32,
        step = 1,
        formatter = function(value)
            return string.format("%ipt", Utils:ClampInteger(value, 8, 32, defaultFontSize))
        end,
        sanitize = function(value, fallback)
            return Utils:ClampInteger(value, 8, 32, fallback)
        end,
        onChanged = function()
            OnChanged("fontSize")
        end,
        desc = "Adjust the text size on frames.",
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

    ValidateSettingsPath(path)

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

    SettingsLib:CreateColorOverrides(category, {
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
end


function SettingsCommon:CreateCheckbox(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    if not (path and name) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end

    local defaultValue = defaultCandidate == true

    return SettingsLib:CreateCheckbox(category, {
        key = path,
        name = name,
        default = defaultValue,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end
            return value == true
        end,
        set = function(value)
            if DB.storage:SetValue(path, value == true) and onChanged then
                onChanged(value == true)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:CreateDropdown(category, options)
    local opts = type(options) == "table" and options or {}
    local key = (type(opts.key) == "string" and opts.key ~= "" and opts.key) or nil
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local values = (type(opts.values) == "table" and opts.values) or (type(opts.options) == "table" and opts.options)
    local optionfunc = type(opts.optionfunc) == "function" and opts.optionfunc or nil
    local sanitize = type(opts.sanitize) == "function" and opts.sanitize or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    -- Non-storage mode: allow callers to centralize dropdown creation without DB.storage.
    -- Requires a unique key plus explicit get/set functions.
    if not path then
        if not (key and name and (values or optionfunc)) then
            return nil
        end

        if not (type(opts.get) == "function" and type(opts.set) == "function") then
            return nil
        end

        return SettingsLib:CreateDropdown(category, {
            key = key,
            name = name,
            default = opts.default,
            values = values,
            order = opts.order,
            optionfunc = optionfunc,
            get = opts.get,
            set = opts.set,
            desc = desc,
            prefix = prefix,
            parent = opts.parent,
            parentCheck = opts.parentCheck,
            expandWith = opts.expandWith,
        })
    end

    if not (path and name and (values or optionfunc)) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end

    if defaultCandidate == nil then
        return nil
    end

    local defaultValue = defaultCandidate
    if sanitize then
        defaultValue = sanitize(defaultValue, defaultCandidate) or defaultCandidate
    end

    if defaultValue == nil then
        return nil
    end

    return SettingsLib:CreateDropdown(category, {
        key = path,
        name = name,
        default = defaultValue,
        values = values,
        order = opts.order,
        optionfunc = optionfunc,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end

            if sanitize then
                value = sanitize(value, defaultValue)
            end

            if value == nil then
                return defaultValue
            end

            return value
        end,
        set = function(value)
            local newValue = value
            if sanitize then
                newValue = sanitize(newValue, defaultValue)
            end
            if newValue == nil then
                newValue = defaultValue
            end

            if DB.storage:SetValue(path, newValue) and onChanged then
                onChanged(newValue)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:CreateSlider(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local min = type(opts.min) == "number" and opts.min or nil
    local max = type(opts.max) == "number" and opts.max or nil
    local step = type(opts.step) == "number" and opts.step or nil
    local formatter = type(opts.formatter) == "function" and opts.formatter or nil
    local sanitize = type(opts.sanitize) == "function" and opts.sanitize or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    if not (path and name and min and max and step) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end
    if defaultCandidate == nil then
        defaultCandidate = min
    end

    local defaultValue = defaultCandidate
    if sanitize then
        defaultValue = sanitize(defaultValue, defaultCandidate)
    end
    if defaultValue == nil then
        defaultValue = defaultCandidate
    end

    return SettingsLib:CreateSlider(category, {
        key = path,
        name = name,
        default = defaultValue,
        min = min,
        max = max,
        step = step,
        formatter = formatter,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end

            if sanitize then
                value = sanitize(value, defaultValue)
            end

            if value == nil then
                return defaultValue
            end

            return value
        end,
        set = function(value)
            local newValue = value
            if sanitize then
                newValue = sanitize(newValue, defaultValue)
            end
            if newValue == nil then
                newValue = defaultValue
            end

            if DB.storage:SetValue(path, newValue) and onChanged then
                onChanged(newValue)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:CreateCheckboxSlider(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local sliderPath = (type(opts.sliderPath) == "string" and opts.sliderPath ~= "" and opts.sliderPath)

    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil

    local sliderName = (type(opts.sliderName) == "string" and opts.sliderName ~= "" and opts.sliderName) or nil
    local sliderDesc = (type(opts.sliderDesc) == "string" and opts.sliderDesc ~= "" and opts.sliderDesc) or nil
    local min = type(opts.min) == "number" and opts.min or nil
    local max = type(opts.max) == "number" and opts.max or nil
    local step = type(opts.step) == "number" and opts.step or nil
    local formatter = type(opts.formatter) == "function" and opts.formatter or nil
    local sanitize = type(opts.sanitize) == "function" and opts.sanitize or nil

    local onCheckboxChanged = type(opts.onCheckboxChanged) == "function" and opts.onCheckboxChanged or nil
    local onSliderChanged = type(opts.onSliderChanged) == "function" and opts.onSliderChanged or nil

    if not (path and sliderPath and name and min and max and step) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    ValidateSettingsPath(path)
    ValidateSettingsPath(sliderPath)

    local defaultCheckboxCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCheckboxCandidate == nil then
        defaultCheckboxCandidate = DB.storage:GetValueAtPath(path)
    end
    local defaultCheckbox = defaultCheckboxCandidate == true

    local defaultSliderCandidate = DB.storage:GetDefaultAtPath(sliderPath)
    if defaultSliderCandidate == nil then
        defaultSliderCandidate = DB.storage:GetValueAtPath(sliderPath)
    end
    if defaultSliderCandidate == nil then
        defaultSliderCandidate = min
    end
    local defaultSlider = defaultSliderCandidate
    if sanitize then
        defaultSlider = sanitize(defaultSlider, defaultSliderCandidate)
    end
    if defaultSlider == nil then
        defaultSlider = defaultSliderCandidate
    end

    return SettingsLib:CreateCheckboxSlider(category, {
        key = path,
        sliderKey = sliderPath,
        name = name,
        desc = desc,
        prefix = prefix,

        sliderName = sliderName,
        sliderDesc = sliderDesc,
        sliderMin = min,
        sliderMax = max,
        sliderStep = step,
        sliderFormatter = formatter,
        sliderDefault = defaultSlider,

        getCheckbox = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultCheckbox
            end
            return value == true
        end,
        setCheckbox = function(value)
            local newValue = value == true
            Utils:Log("SettingsCommon:CreateCheckboxSlider", { value = value, path = path })
            if DB.storage:SetValue(path, newValue) and onCheckboxChanged then
                onCheckboxChanged(newValue)
            end
        end,

        sliderGet = function()
            local value = DB.storage:GetValueAtPath(sliderPath)
            if value == nil then
                return defaultSlider
            end
            if sanitize then
                value = sanitize(value, defaultSlider)
            end
            if value == nil then
                return defaultSlider
            end
            return value
        end,
        sliderSet = function(value)
            local newValue = value
            if sanitize then
                newValue = sanitize(newValue, defaultSlider)
            end
            if newValue == nil then
                newValue = defaultSlider
            end
            if DB.storage:SetValue(sliderPath, newValue) and onSliderChanged then
                onSliderChanged(newValue)
            end
        end,

        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

return SettingsCommon
