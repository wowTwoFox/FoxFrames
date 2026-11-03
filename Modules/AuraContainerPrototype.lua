local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")

local Utils = addon.Utils
local Blizzard = addon.Blizzard

-- Experimental, off by default (/ff auracontainer on). Shows buffs with Blizzard's AuraContainer widget
-- (CustomAuraContainerTemplate): we only declare a group (filter, count, layout) and style each button
-- (icon, cooldown, stack count); the client fills the buttons, so it keeps working while auras are
-- secret in combat. We never read aura data. Each call is pcall'd and counted (see /ff auracontainer).
local GROUP_KEY = "buffs"
local DEFAULT_FILTER = "HELPFUL|RAID_IN_COMBAT"
local DEFAULT_MAX = 6
local MAX_LIMIT = 12
local DEFAULT_ICON_SIZE = 22
local ICON_SPACING = 2
-- Blizzard's private aura buffs sit at absolute frame level 125 (debuffs 175, dispel overlay 200),
-- so ours go just above the buffs and stay below their debuffs.
local AURA_FRAME_LEVEL = 130
-- AuraContainerSortMethod lives in Blizzard's secure environment, so the value is used directly (4 = Expiration).
local SORT_EXPIRATION = 4

local STEPS = { "create", "unit", "group", "enable", "button", "pandemic", "place" }
local results = {}
for _, step in ipairs(STEPS) do
    results[step] = { ok = 0, failed = 0, lastError = nil }
end

local function Run(step, fn, ...)
    local ok, a = pcall(fn, ...)
    local record = results[step]
    if ok then
        record.ok = record.ok + 1
        return true, a
    end
    record.failed = record.failed + 1
    record.lastError = tostring(a)
    return false
end

local function GetProfile()
    local globals = addon.GlobalsDB
    return globals and globals.GetDBProfile and globals:GetDBProfile()
end

function FF:IsAuraContainerEnabled()
    local profile = GetProfile()
    return profile ~= nil and profile.auraContainer == true
end

local function GetFilter()
    local profile = GetProfile()
    local filter = profile and profile.auraContainerFilter
    return type(filter) == "string" and filter ~= "" and filter or DEFAULT_FILTER
end

local NATIVE_AURA_SIZE = 11

-- Blizzard draws buffs at 11 px times the Edit Mode "Buff Icon Size" percentage (clamped to 50-200%).
-- Read once per call from Edit Mode's own setting store, never written.
local function GetEditModeIconSize()
    local indices = Enum and Enum.EditModeUnitFrameSystemIndices
    local setting = Enum and Enum.EditModeUnitFrameSetting and Enum.EditModeUnitFrameSetting.BuffIconSize
    if not (EditModeManagerFrame and indices and setting) then
        return nil
    end
    local systemIndex = Blizzard:InRaidGroup() and indices.Raid or indices.Party
    local ok, percent = pcall(EditModeManagerFrame.GetSettingValue, EditModeManagerFrame,
        Enum.EditModeSystem.UnitFrame, systemIndex, setting)
    if not ok then
        return nil
    end
    local scale = (type(percent) == "number" and percent > 0) and percent / 100 or 1
    return NATIVE_AURA_SIZE * math.max(0.5, math.min(2, scale))
end

function FF:GetAuraContainerMatchEditMode()
    local profile = GetProfile()
    return profile ~= nil and profile.auraContainerMatchEditMode == true
end

local function GetIconSize()
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        local size = GetEditModeIconSize()
        if size then
            return size
        end
    end
    local value = profile and tonumber(profile.auraContainerIconSize)
    return value and math.max(10, math.min(64, value)) or DEFAULT_ICON_SIZE
end

local ANCHOR_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function GetScale()
    local profile = GetProfile()
    local value = profile and tonumber(profile.auraContainerScale)
    return value and math.max(0.5, math.min(3, value)) or 1
end

-- The container is anchored by the same point on itself and on the frame, so it sits inside the frame
-- and grows away from that edge.
-- Mirrors Blizzard's private aura layout templates: buffs sit bottom-right (Legacy, Buffs Right) or
-- top-right (Buffs Top). Offsets are relative to the health bar, which Blizzard insets 1 px from the frame
-- (and lifts above the power bar), so they equal Blizzard's frame offsets (-3, 2 + power height) minus that inset.
local function GetEditModeAnchor(frame)
    local indices = Enum and Enum.EditModeUnitFrameSystemIndices
    local setting = Enum and Enum.EditModeUnitFrameSetting and Enum.EditModeUnitFrameSetting.AuraOrganizationType
    local organizations = Enum and Enum.RaidAuraOrganizationType
    if not (EditModeManagerFrame and indices and setting and organizations) then
        return nil
    end
    local systemIndex = Blizzard:InRaidGroup() and indices.Raid or indices.Party
    local ok, organization = pcall(EditModeManagerFrame.GetSettingValue, EditModeManagerFrame,
        Enum.EditModeSystem.UnitFrame, systemIndex, setting)
    if not ok then
        return nil
    end
    if organization == organizations.BuffsTopDebuffsBottom then
        return "TOPRIGHT", -2, -2
    end
    return "BOTTOMRIGHT", -2, 1
end

local function GetAnchor(frame)
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        local point, x, y = GetEditModeAnchor(frame)
        if point then
            return point, x, y
        end
    end
    local saved = profile and profile.auraContainerAnchor
    if type(saved) ~= "table" then
        saved = {}
    end
    local point = type(saved.point) == "string" and ANCHOR_POINTS[saved.point] and saved.point or "BOTTOMLEFT"
    return point, tonumber(saved.x) or 2, tonumber(saved.y) or 2
end

local function ApplyContainerPlacement(container, frame)
    local point, x, y = GetAnchor(frame)
    container:ClearAllPoints()
    local anchorTo = frame.healthBar or frame
    container:SetPoint(point, anchorTo, point, x, y)
    container:SetScale(GetScale())
end

-- Blizzard's own buff grid has no gaps between icons, so matching Edit Mode forces 0.
local function GetSpacing()
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        return 0
    end
    local value = profile and tonumber(profile.auraContainerSpacing)
    return value and math.max(0, math.min(20, value)) or ICON_SPACING
end

local function GetLayoutOptions()
    return {
        elementSpacing = GetSpacing(),
        lineSpacing = GetSpacing(),
        elementWidth = GetIconSize(),
        elementHeight = GetIconSize(),
    }
end

local function GetMax()
    local profile = GetProfile()
    local value = profile and tonumber(profile.auraContainerMax)
    if not value then
        return DEFAULT_MAX
    end
    return math.max(1, math.min(MAX_LIMIT, math.floor(value)))
end

-- Glow look, tweakable in game with /ff auracontainer glow ... (applies to buttons created after a /reload).
-- Size is the ring's scale relative to the icon for "ring", and the line thickness in pixels for "border".
local GLOW_DEFAULTS = { style = "ring", color = { 1, 0.15, 0.1 }, alpha = 1, pulse = 0.7, minAlpha = 0.35 }
local GLOW_DEFAULT_SIZE = { ring = 1.7, border = 2 }
local GLOW_STYLES = { ring = true, border = true, tint = true, none = true }
-- The stock action-button ring has soft edges. It is drawn larger than the icon and clipped to the icon's
-- bounds, which leaves only its inner half, so neighbouring auras can't crop it.
local RING_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"

local function GetGlowConfig()
    local profile = GetProfile()
    local saved = profile and profile.auraContainerGlowConfig or {}
    local config = {}
    for key, value in pairs(GLOW_DEFAULTS) do
        if saved[key] ~= nil then
            config[key] = saved[key]
        else
            config[key] = value
        end
    end
    config.size = saved.size or GLOW_DEFAULT_SIZE[config.style] or 1
    return config
end

local function AddGlowRegion(button, region)
    region:Hide()
    Run("pandemic", button.AddPandemicRegion, button, region)
end

local function ApplyPandemicGlow(button)
    local config = GetGlowConfig()
    if config.style == "none" then
        return
    end

    -- Pandemic regions are shown by the client only inside the aura's pandemic window (its final stretch,
    -- chosen by Blizzard), so the glow needs no per-frame work.
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints()
    holder:SetFrameLevel(button:GetFrameLevel() + 10)
    holder:SetClipsChildren(true)

    local r, g, b = config.color[1], config.color[2], config.color[3]
    if config.style == "ring" then
        local ring = holder:CreateTexture(nil, "OVERLAY")
        ring:SetTexture(RING_TEXTURE)
        ring:SetBlendMode("ADD")
        ring:SetVertexColor(r, g, b, config.alpha)
        ring:SetPoint("CENTER")
        ring:SetSize(GetIconSize() * config.size, GetIconSize() * config.size)
        AddGlowRegion(button, ring)
    elseif config.style == "tint" then
        local tint = holder:CreateTexture(nil, "OVERLAY")
        tint:SetColorTexture(r, g, b, config.alpha)
        tint:SetAllPoints()
        AddGlowRegion(button, tint)
    else
        local function Strip(point1, point2, width, height)
            local strip = holder:CreateTexture(nil, "OVERLAY")
            strip:SetColorTexture(r, g, b, config.alpha)
            strip:SetPoint(point1)
            strip:SetPoint(point2)
            if width then
                strip:SetWidth(width)
            else
                strip:SetHeight(height)
            end
            AddGlowRegion(button, strip)
        end
        Strip("TOPLEFT", "TOPRIGHT", nil, config.size)
        Strip("BOTTOMLEFT", "BOTTOMRIGHT", nil, config.size)
        Strip("TOPLEFT", "BOTTOMLEFT", config.size)
        Strip("TOPRIGHT", "BOTTOMRIGHT", config.size)
    end

    if config.pulse > 0 then
        local flash = holder:CreateAnimationGroup()
        flash:SetLooping("BOUNCE")
        local fade = flash:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(config.minAlpha)
        fade:SetDuration(config.pulse)
        Run("pandemic", button.AddPandemicActiveAnimation, button, flash)
    end
end

function FF:ApplyAuraContainerGlow(button)
    ApplyPandemicGlow(button)
end

local function ParseColor(args)
    local hex = args:match("^#?(%x%x%x%x%x%x)$")
    if hex then
        return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
    end
    local r, g, b = args:match("^([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)$")
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if r and g and b then
        return { math.min(r, 1), math.min(g, 1), math.min(b, 1) }
    end
end

-- /ff auracontainer glow style|color|alpha|pulse|min|size|reset ...
function FF:HandleAuraContainerGlowCommand(args)
    local profile = GetProfile()
    if not profile then
        return
    end
    local saved = profile.auraContainerGlowConfig or {}
    profile.auraContainerGlowConfig = saved

    local key, value = args:match("^(%S+)%s*(.*)$")
    key = key and key:lower()
    local number = tonumber(value)
    if key == "reset" then
        profile.auraContainerGlowConfig = nil
    elseif key == "style" and GLOW_STYLES[value:lower()] then
        saved.style = value:lower()
        saved.size = nil
    elseif key == "color" and ParseColor(value) then
        saved.color = ParseColor(value)
    elseif key == "alpha" and number then
        saved.alpha = math.max(0, math.min(1, number))
    elseif key == "pulse" and number then
        saved.pulse = math.max(0, number)
    elseif key == "min" and number then
        saved.minAlpha = math.max(0, math.min(1, number))
    elseif key == "size" and number and number > 0 then
        local style = GetGlowConfig().style
        saved.size = style == "ring" and math.min(number, 6) or math.min(number, GetIconSize() / 2)
    elseif key then
        self:Print("Usage: glow style ring|border|tint|none, color <RRGGBB or r g b 0-1>, alpha <0-1>, "
            .. "pulse <seconds, 0 = steady>, min <0-1>, size <ring scale, or border pixels>, reset")
    end

    local config = GetGlowConfig()
    self:Print(("  glow: style %s, color %.2f %.2f %.2f, alpha %.2f, pulse %.2fs, min %.2f, size %.2f (/reload to apply)"):format(
        config.style, config.color[1], config.color[2], config.color[3], config.alpha, config.pulse, config.minAlpha, config.size))
end

-- Swipe look, tweakable in game with /ff auracontainer swipe ... (applies after a /reload).
local SWIPE_DEFAULTS = { show = true, edge = false, reverse = true, color = { 0, 0, 0 }, alpha = 0.6 }

local function GetSwipeConfig()
    local profile = GetProfile()
    local saved = profile and profile.auraContainerSwipe or {}
    local config = {}
    for key, value in pairs(SWIPE_DEFAULTS) do
        if saved[key] ~= nil then
            config[key] = saved[key]
        else
            config[key] = value
        end
    end
    return config
end

function FF:ApplyAuraContainerSwipe(cooldown)
    local config = GetSwipeConfig()
    cooldown:SetDrawSwipe(config.show)
    cooldown:SetDrawEdge(config.edge)
    cooldown:SetReverse(config.reverse)
    cooldown:SetSwipeColor(config.color[1], config.color[2], config.color[3], config.alpha)
end

-- /ff auracontainer swipe on|off|edge on|off|reverse on|off|alpha <0-1>|color <RRGGBB>|reset
function FF:HandleAuraContainerSwipeCommand(args)
    local profile = GetProfile()
    if not profile then
        return
    end
    local saved = profile.auraContainerSwipe or {}
    profile.auraContainerSwipe = saved

    local key, value = args:match("^(%S+)%s*(.*)$")
    key = key and key:lower()
    value = value:lower()
    local number = tonumber(value)
    local hex = value:match("^#?(%x%x%x%x%x%x)$")
    if key == "reset" then
        profile.auraContainerSwipe = nil
    elseif key == "on" or key == "off" then
        saved.show = key == "on"
    elseif (key == "edge" or key == "reverse") and (value == "on" or value == "off") then
        saved[key] = value == "on"
    elseif key == "alpha" and number then
        saved.alpha = math.max(0, math.min(1, number))
    elseif key == "color" and hex then
        saved.color = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
    elseif key then
        self:Print("Usage: swipe on|off, edge on|off, reverse on|off, alpha <0-1>, color <RRGGBB>, reset")
    end

    local config = GetSwipeConfig()
    self:Print(("  swipe: %s, edge %s, reverse %s, color %.2f %.2f %.2f, alpha %.2f (/reload to apply)"):format(
        config.show and "on" or "off", config.edge and "on" or "off", config.reverse and "on" or "off",
        config.color[1], config.color[2], config.color[3], config.alpha))
end

-- Runs once per button, inside Blizzard's secure call. Regions must be created fresh here, as children
-- of the button, and handed to Blizzard through the setters so it can bind them to the real aura.
local function InitializeButton(button)
    button:SetSize(GetIconSize(), GetIconSize())

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()

    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetAllPoints()
    FF:ApplyAuraContainerSwipe(cooldown)
    cooldown:SetHideCountdownNumbers(not FF:GetAuraContainerShowTimer())

    local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    count:SetPoint("BOTTOMRIGHT", 2, 0)

    button:SetIcon(icon)
    button:SetDurationCooldown(cooldown)
    FF:ApplyAuraContainerGlow(button)
    button:SetApplicationCount(count, {})
end

local function CreateContainer(frame)
    local created, container = Run("create", CreateFrame, "AuraContainer", nil, frame, "CustomAuraContainerTemplate")
    if not created or not container then
        return nil
    end

    ApplyContainerPlacement(container, frame)
    container:SetFrameLevel(AURA_FRAME_LEVEL)

    local unit = frame.displayedUnit or frame.unit
    if unit then
        Run("unit", container.SetUnit, container, unit)
        container._ffUnit = unit
    end

    local added = Run("group", container.AddAuraGroup, container, GROUP_KEY, GetFilter(), {
        maxFrameCount = GetMax(),
        sortMethod = SORT_EXPIRATION,
        sortDirection = 0,
        initializeFrame = function(button)
            Run("button", InitializeButton, button)
        end,
        layout = GetLayoutOptions(),
    })
    if not added then
        return nil
    end

    Run("enable", container.SetEnabled, container, true)
    return container
end

function FF:UpdateAuraContainer(frame)
    if not frame then
        return
    end

    local container = frame._ffAuraContainerWidget
    if not self:IsAuraContainerEnabled() then
        if container then
            container:Hide()
        end
        return
    end

    local unit = frame.displayedUnit or frame.unit
    if not unit then
        return
    end

    if not container then
        container = CreateContainer(frame)
        frame._ffAuraContainerWidget = container
        if not container then
            return
        end
    end

    if container._ffUnit ~= unit then
        if Run("unit", container.SetUnit, container, unit) then
            container._ffUnit = unit
        end
    end
    if self:GetAuraContainerMatchEditMode() then
        Run("place", ApplyContainerPlacement, container, frame)
    end
    container:Show()
end

local function ForEachContainer(fn)
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local container = frame._ffAuraContainerWidget
        if container then
            fn(container, frame)
        end
    end
end

function FF:SetAuraContainerEnabled(enabled)
    local profile = GetProfile()
    if not profile then
        return false
    end

    profile.auraContainer = enabled and true or nil
    for _, frame in ipairs(Blizzard:GetFrames()) do
        self:UpdateAuraContainer(frame)
    end
    ForEachContainer(function(container)
        Run("enable", container.SetEnabled, container, enabled and true or false)
    end)
    return true
end

function FF:GetAuraContainerShowTimer()
    local profile = GetProfile()
    return profile ~= nil and profile.auraContainerTimer == true
end

-- Applies to buttons created afterwards, so a /reload is needed for existing ones.
function FF:SetAuraContainerShowTimer(show)
    local profile = GetProfile()
    if profile then
        profile.auraContainerTimer = show and true or nil
    end
end

-- Applies to buttons created afterwards, so a /reload is needed.
function FF:SetAuraContainerIconSize(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerIconSize = tonumber(value)
    end
end

-- Size applies to buttons created afterwards, so a /reload is needed (also after changing Edit Mode).
-- The anchor follows Edit Mode live and overrides anchor/offset while on.
function FF:SetAuraContainerMatchEditMode(enabled)
    local profile = GetProfile()
    if profile then
        profile.auraContainerMatchEditMode = enabled and true or nil
    end
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
        Run("place", container.SetAuraGroupLayout, container, GROUP_KEY, GetLayoutOptions())
    end)
end

function FF:SetAuraContainerSpacing(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerSpacing = tonumber(value)
    end
    ForEachContainer(function(container)
        Run("place", container.SetAuraGroupLayout, container, GROUP_KEY, GetLayoutOptions())
    end)
end

function FF:SetAuraContainerScale(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerScale = tonumber(value)
    end
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
    end)
end

-- point and offsets are optional, so "anchor TOPRIGHT" keeps the current offsets and "offset 4 -2" keeps the point.
function FF:SetAuraContainerAnchor(point, x, y)
    local profile = GetProfile()
    if not profile then
        return
    end
    local currentPoint, currentX, currentY = GetAnchor()
    profile.auraContainerAnchor = {
        point = point or currentPoint,
        x = tonumber(x) or currentX,
        y = tonumber(y) or currentY,
    }
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
    end)
end

function FF:HandleAuraContainerPlacementCommand(kind, args)
    if kind == "scale" then
        self:SetAuraContainerScale(args:match("^(%S+)"))
    elseif kind == "anchor" then
        local point, x, y = args:match("^(%a+)%s*(%-?[%d%.]*)%s*(%-?[%d%.]*)")
        point = point and point:upper()
        if not point or not ANCHOR_POINTS[point] then
            self:Print("Anchor must be one of TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT")
            return
        end
        self:SetAuraContainerAnchor(point, x ~= "" and x or nil, y ~= "" and y or nil)
    elseif kind == "offset" then
        local x, y = args:match("^(%-?[%d%.]+)%s+(%-?[%d%.]+)")
        if not x then
            self:Print("Usage: /ff auracontainer offset <x> <y>")
            return
        end
        self:SetAuraContainerAnchor(nil, x, y)
    end
end

-- Clears every aura container setting. Existing buttons keep their look until a /reload.
function FF:ResetAuraContainer()
    local profile = GetProfile()
    if not profile then
        return
    end
    self:SetAuraContainerEnabled(false)
    profile.auraContainerFilter = nil
    profile.auraContainerMax = nil
    profile.auraContainerIconSize = nil
    profile.auraContainerScale = nil
    profile.auraContainerSpacing = nil
    profile.auraContainerMatchEditMode = nil
    profile.auraContainerAnchor = nil
    profile.auraContainerTimer = nil
    profile.auraContainerGlowConfig = nil
    profile.auraContainerSwipe = nil
end

function FF:SetAuraContainerFilter(filter)
    local profile = GetProfile()
    if profile then
        profile.auraContainerFilter = filter ~= "" and filter or nil
    end
    ForEachContainer(function(container)
        Run("group", container.SetAuraGroupFilterString, container, GROUP_KEY, GetFilter())
    end)
end

function FF:SetAuraContainerMax(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerMax = tonumber(value)
    end
    ForEachContainer(function(container)
        Run("group", container.SetAuraGroupMaxFrameCount, container, GROUP_KEY, GetMax())
    end)
end

function FF:DumpAuraContainerEnums()
    for name, enum in pairs(Enum) do
        if type(enum) == "table" and (name:find("Aura") or name:find("Duration") or name:find("Curve") or name:find("Color")) then
            local parts = {}
            for key, value in pairs(enum) do
                parts[#parts + 1] = tostring(key) .. "=" .. tostring(value)
            end
            table.sort(parts)
            self:Print(name .. ": " .. table.concat(parts, ", "))
        end
    end
end

function FF:PrintAuraContainerStatus()
    self:Print(("Aura container: %s, filter %s, max %d, icon size %.1f%s, timer %s, in combat %s"):format(
        self:IsAuraContainerEnabled() and "on" or "off", (GetFilter():gsub("|", "||")), GetMax(), GetIconSize(),
        self:GetAuraContainerMatchEditMode() and " (matches Edit Mode)" or "",
        self:GetAuraContainerShowTimer() and "shown" or "hidden",
        tostring(InCombatLockdown())))
    local point, x, y = GetAnchor()
    self:Print(("  scale %.2f, anchor %s %g %g, spacing %g"):format(GetScale(), point, x, y, GetSpacing()))
    for _, step in ipairs(STEPS) do
        local record = results[step]
        local message = ("  %s: %d ok, %d failed"):format(step, record.ok, record.failed)
        if record.lastError then
            message = message .. " (last error: " .. record.lastError .. ")"
        end
        self:Print(message)
    end
    self:Print("  secret auras: " .. tostring(C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()))
    local frames = Blizzard:GetFrames()
    local created = 0
    for _, frame in ipairs(frames) do
        if frame._ffAuraContainerWidget then
            created = created + 1
        end
    end
    self:Print(("  containers: %d of %d frames"):format(created, #frames))
end

-- Read-only: compares Blizzard's buff size attributes and effective scales with our icon size.
function FF:PrintAuraContainerSizes()
    local shown = 0
    for _, frame in ipairs(Blizzard:GetFrames()) do
        if frame:IsShown() and shown < 2 then
            shown = shown + 1
            local widget = frame._ffAuraContainerWidget
            self:Print(("%s: buff-size %s, border-scale %s, frame scale %.2f, effective %.2f, container effective %s, ours %d"):format(
                frame:GetName() or "?",
                tostring(frame:GetAttribute("buff-size")),
                tostring(frame:GetAttribute("buff-border-scale")),
                frame:GetScale(), frame:GetEffectiveScale(),
                widget and ("%.2f"):format(widget:GetEffectiveScale()) or "none",
                GetIconSize()))
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:SetScript("OnEvent", function()
    if not FF:IsAuraContainerEnabled() then
        return
    end
    local ok, err = pcall(function()
        for _, frame in ipairs(Blizzard:GetFrames()) do
            FF:UpdateAuraContainer(frame)
        end
    end)
    if not ok then
        Utils:Log("ERROR: aura container update failed:", err)
    end
end)
