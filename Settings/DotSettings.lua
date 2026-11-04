local _, addon = ...
local FF = FoxFrames
local Utils = addon.Utils

local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local DotSettings = {}
addon.DotSettings = DotSettings

function DotSettings:CreateDotSettings(rootCategory, options)
    local opts = type(options) == "table" and options or {}
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    if not (rootCategory and prefix) then
        return
    end

    local category = SettingsLib:CreateCategory(rootCategory, "Dots (Experimental)")

    SettingsLib:CreateHeader(category, { name = "Dots" })
    SettingsLib:CreateText(category, "Shows a marker on a frame while that player has the buff. Each buff belongs to a group. Every group has its own placement, direction and spacing. Pick a buff in a group's list to set its color or move it to another group.")

    SettingsLib:CreateButton(category, {
        text = "Reset",
        label = "Reset all dots",
        desc = "Removes every buff from every position and restores the default style, size and colors.",
        click = function()
            FF:ResetDots()
            if addon.SettingsCommon then
                addon.SettingsCommon:RefreshSettingsLayout()
            end
        end,
    })

    local SettingsCommon = addon.SettingsCommon
    local DB = addon.DB
    local DIRECTION_LABELS = {
        AUTO = "Auto", RIGHT = "Right", LEFT = "Left", DOWN = "Down", UP = "Up",
    }
    local DIRECTION_ORDER = { "AUTO", "RIGHT", "LEFT", "DOWN", "UP" }

    for _, group in ipairs(FF.DOTS_GROUP_ORDER) do
        SettingsLib:CreateHeader(category, { name = FF.DOTS_GROUPS[group] })

        local spellsSection = SettingsLib:CreateExpandableSection(category, { name = "Spells", expanded = false })
        addon:CreateDotTable(category, group, spellsSection)

        local section = SettingsLib:CreateExpandableSection(category, { name = "Layout", expanded = false })

        local path = "profile.dots." .. group
        local groupPrefix = prefix .. group .. "_"
        local function Rebuild()
            FF:RebuildDots()
        end

        SettingsCommon:AddFrameSettings(category, {
            path = path .. ".frame",
            prefix = groupPrefix,
            expandWith = section,
            onChanged = Rebuild,
        })

        SettingsCommon:CreateDropdown(category, {
            path = path .. ".style",
            name = "Style",
            values = { DOT = "Colored Dot", ICON = "Spell Icon" },
            order = { "DOT", "ICON" },
            sanitize = function(value, fallback)
                return Utils:SanitizeOption(value, DB.DOT_STYLES) or fallback
            end,
            onChanged = Rebuild,
            desc = "A solid colored dot, or the buff's own icon.",
            prefix = groupPrefix,
            expandWith = section,
        })

        SettingsCommon:CreateSlider(category, {
            path = path .. ".size",
            name = "Size",
            min = 4,
            max = 24,
            step = 1,
            formatter = function(value)
                return string.format("%dpx", value)
            end,
            sanitize = function(value, fallback)
                return Utils:ClampInteger(value, 4, 24, fallback)
            end,
            onChanged = Rebuild,
            desc = "Size of this group's markers in pixels.",
            prefix = groupPrefix,
            expandWith = section,
        })

        SettingsCommon:CreateCheckbox(category, {
            path = path .. ".outline",
            name = "Outline",
            onChanged = Rebuild,
            desc = "Draws a thin dark rim around each marker so it stands out against the frame.",
            prefix = groupPrefix,
            expandWith = section,
        })

        SettingsCommon:CreateDropdown(category, {
            path = path .. ".direction",
            name = "Direction",
            values = DIRECTION_LABELS,
            order = DIRECTION_ORDER,
            sanitize = function(value, fallback)
                return Utils:SanitizeOption(value, DB.DOT_DIRECTIONS) or fallback
            end,
            onChanged = Rebuild,
            desc = "Which way markers line up. Auto goes horizontally, away from the side the group is anchored to.",
            prefix = groupPrefix,
            expandWith = section,
        })

        SettingsCommon:CreateSlider(category, {
            path = path .. ".spacing",
            name = "Spacing",
            min = 0,
            max = 10,
            step = 1,
            formatter = function(value)
                return string.format("%dpx", value)
            end,
            sanitize = function(value, fallback)
                return Utils:ClampInteger(value, 0, 10, fallback)
            end,
            onChanged = Rebuild,
            desc = "Gap between markers in this group.",
            prefix = groupPrefix,
            expandWith = section,
        })
    end
end

return DotSettings
