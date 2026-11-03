local addonName, addon = ...
local FF = FoxFrames

local SettingsCommon = addon.SettingsCommon
local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local BuffSettings = {}
addon.BuffSettings = BuffSettings

local GLOW_LABELS = { ring = "Ring", proc = "Proc", alert = "Spell Alert", border = "Border", tint = "Tint", none = "None" }
local GLOW_ORDER = { "ring", "proc", "alert", "border", "tint", "none" }

function BuffSettings:CreateBuffSettings(category, options)
    local opts = type(options) == "table" and options or {}
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    if not (category and prefix) then
        return
    end

    local function Get(name)
        return function()
            return FF:GetAuraContainerSetting(name)
        end
    end

    local function Set(name)
        return function(value)
            FF:SetAuraContainerSetting(name, value)
        end
    end

    local function Checkbox(name, label, default, desc, extra)
        extra = extra or {}
        return SettingsLib:CreateCheckbox(category, {
            key = "Buffs_" .. name,
            name = label,
            default = default,
            get = Get(name),
            set = Set(name),
            desc = desc,
            prefix = prefix,
            parent = extra.parent,
            parentCheck = extra.parentCheck,
            expandWith = extra.expandWith,
        })
    end

    local function Slider(name, label, default, min, max, step, desc, format, extra)
        extra = extra or {}
        return SettingsLib:CreateSlider(category, {
            key = "Buffs_" .. name,
            name = label,
            default = default,
            min = min,
            max = max,
            step = step,
            formatter = function(value)
                return string.format(format or "%d", format == "%d%%" and (name == "swipeAlpha" or name == "glowAlpha") and value * 100 or value)
            end,
            get = Get(name),
            set = Set(name),
            desc = desc,
            prefix = prefix,
            parent = extra.parent,
            parentCheck = extra.parentCheck,
            expandWith = extra.expandWith,
        })
    end

    local function Dropdown(name, label, default, values, order, desc, extra)
        extra = extra or {}
        return SettingsLib:CreateDropdown(category, {
            key = "Buffs_" .. name,
            name = label,
            default = default,
            values = values,
            order = order,
            get = Get(name),
            set = Set(name),
            desc = desc,
            prefix = prefix,
            parent = extra.parent,
            parentCheck = extra.parentCheck,
            expandWith = extra.expandWith,
        })
    end

    SettingsLib:CreateHeader(category, { name = "Buffs (Experimental)" })

    SettingsLib:CreateText(
        category,
        "Buffs drawn by Blizzard's AuraContainer, which keeps working in combat. Blizzard's own buffs are not hidden: use 'Match Edit Mode' to draw ours on top of them."
    )

    local modeElement = SettingsLib:CreateDropdown(category, {
        key = "Buffs_mode",
        name = "Buffs",
        default = "OFF",
        values = {
            OFF = "Disabled",
            ENABLED = "Enabled",
            MATCH = "Match Edit Mode",
        },
        order = { "OFF", "ENABLED", "MATCH" },
        get = Get("mode"),
        set = Set("mode"),
        desc = "Enabled draws buffs with your own size and placement. Match Edit Mode uses Blizzard's buff icon size, spacing and position from Edit Mode so our icons sit over Blizzard's, and disables those settings below.",
        prefix = prefix,
    })

    SettingsLib:CreateButton(category, {
        text = "Reset",
        label = "Reset all buff settings",
        desc = "Restores every buff setting to its default and disables buffs.",
        click = function()
            FF:ResetAuraContainer()
            if addon.SettingsCommon then
                addon.SettingsCommon:RefreshSettingsLayout()
            end
        end,
    })

    local function IsOn()
        return FF:GetAuraContainerSetting("mode") ~= "OFF"
    end

    local function IsCustom()
        return FF:GetAuraContainerSetting("mode") == "ENABLED"
    end

    local function Section(name)
        return SettingsLib:CreateExpandableSection(category, { name = name, expanded = false })
    end

    local layoutSection = Section("Layout")
    local function On(section)
        return { parent = modeElement, parentCheck = IsOn, expandWith = section }
    end
    local function Custom(section)
        return { parent = modeElement, parentCheck = IsCustom, expandWith = section }
    end

    Slider("max", "Max Buffs", 6, 1, 12, 1, "Maximum number of buffs per frame.", "%d", Custom(layoutSection))
    Slider("iconSize", "Icon Size", 12, 4, 32, 1,
        "Base icon size in pixels, before Icon Scale. Blizzard's own base size is 11px.", "%dpx", Custom(layoutSection))
    Slider("scale", "Icon Scale", 200, 50, 200, 5,
        "Multiplies Icon Size, like Edit Mode's Buff Icon Size. 12px at 200% is 24px.", "%d%%", Custom(layoutSection))
    Slider("spacing", "Spacing", 2, 0, 20, 1, "Gap between icons in pixels.", "%dpx", Custom(layoutSection))

    local placementSection = Section("Placement")
    SettingsCommon:AddFrameSettings(category, {
        path = "profile.buffs.frame",
        prefix = prefix .. "Buffs_",
        parent = modeElement,
        parentCheck = IsCustom,
        expandWith = placementSection,
        onChanged = function()
            FF:UpdateAuraContainerPlacement()
        end,
    })

    local glowSection = Section("Expiring Glow")
    Dropdown("glowStyle", "Glow Style", "alert", GLOW_LABELS, GLOW_ORDER,
        "Highlight shown while a buff is in its refresh window (Blizzard's pandemic timing).", On(glowSection))
    Slider("glowSize", "Glow Size", 1.7, 1.5, 1.8, 0.01, "Glow size relative to the icon. Applies to Ring, Proc and Spell Alert.", "%.2f", On(glowSection))
    Slider("glowAlpha", "Glow Opacity", 1, 0.1, 1, 0.05, "Opacity of the glow.", "%d%%", On(glowSection))
    Slider("glowFadeIn", "Glow Fade In", 1, 0, 2, 0.1, "Seconds the glow takes to fade in once a buff starts expiring, before it pulses. 0 shows it instantly.", "%.1fs", On(glowSection))
    Slider("glowPulse", "Glow Pulse", 0.7, 0, 3, 0.1, "Seconds per pulse. 0 keeps the glow steady.", "%.1fs", On(glowSection))

    local swipeSection = Section("Cooldown")
    Checkbox("swipeShow", "Show Swipe", true, "Show the darkening sweep as time runs out.", On(swipeSection))
    Checkbox("swipeEdge", "Show Swipe Edge", false, "Show the bright line at the leading edge of the swipe.", On(swipeSection))
    Checkbox("swipeReverse", "Reverse Swipe", true, "Swipe fills as time passes instead of draining.", On(swipeSection))
    Checkbox("timer", "Show Timer Text", false, "Show the countdown number on each buff.", On(swipeSection))
    Slider("swipeAlpha", "Swipe Opacity", 0.6, 0, 1, 0.05, "Opacity of the swipe overlay.", "%d%%", On(swipeSection))
end
