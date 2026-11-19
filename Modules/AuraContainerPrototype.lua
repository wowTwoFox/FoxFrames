local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")

local Utils = addon.Utils
local Blizzard = addon.Blizzard
local DB = addon.DB
local ClientFlavor = assert(addon.ClientFlavor, "FoxFrames: ClientFlavor missing (load order issue)")

-- Experimental, off by default (/ff buffs on). Shows buffs with Blizzard's AuraContainer widget
-- (CustomAuraContainerTemplate): we only declare a group (filter, count, layout) and style each button
-- (icon, cooldown, stack count); the client fills the buttons, so it keeps working while auras are
-- secret in combat. We never read aura data. Each call is pcall'd and counted (see /ff buffs).
local GROUP_KEY = "buffs"
local DEFAULT_FILTER = "HELPFUL|RAID_IN_COMBAT"
local FOREVER_FILTER = "HELPFUL|RAID"
local DEFAULT_MAX = 6
local MAX_LIMIT = 12
-- Final icon size is the base icon size times the scale, like Edit Mode's Buff Icon Size (11 px at 200% is 22 px).
local DEFAULT_ICON_SCALE = 200
local ICON_SPACING = 2
-- Blizzard's private aura buffs sit at absolute frame level 125 (debuffs 175, dispel overlay 200),
-- so ours go just above the buffs and stay below their debuffs.
local AURA_FRAME_LEVEL = 130
-- AuraContainerSortMethod lives in Blizzard's secure environment, so the values are used directly.
local SORT_METHODS = { DEFAULT = 0, IMPORTANT = 3, EXPIRATION = 4, NAME = 6, NAME_ONLY = 7, APPLIED = 8 }
local DEFAULT_SORT = "EXPIRATION"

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

function FF:AreExperimentalBuffSettingsShown()
    local profile = GetProfile()
    return profile ~= nil and profile.showExperimentalBuffSettings == true
end

function FF:SetExperimentalBuffSettingsShown(shown)
    local profile = GetProfile()
    if not profile then
        self:Print("Experimental buff settings are unavailable.")
        return
    end
    profile.showExperimentalBuffSettings = shown and true or nil
    for _, frame in ipairs(Blizzard:GetFrames()) do
        self:UpdateAuraContainer(frame)
    end
    self:RebuildAuraContainers()
    self:Print("Experimental buff settings " .. (shown and "shown" or "hidden")
        .. ". Reload the UI (/reload) to update the settings page.")
end

function FF:IsAuraContainerEnabled()
    local profile = GetProfile()
    return self:AreExperimentalBuffSettingsShown() and profile.auraContainer == true
end

local function GetFilter(inCombat)
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        -- Forever's regular raid-buff filter includes buffs excluded by RAID_IN_COMBAT and
        -- RAID_PLAYER_DISPELLABLE, which is intended for dispellable auras rather than friendly buffs.
        if ClientFlavor.isForever then
            return FOREVER_FILTER
        end
        if inCombat == nil then
            inCombat = InCombatLockdown()
        end
        return inCombat and DEFAULT_FILTER or "HELPFUL|PLAYER|RAID_PLAYER_DISPELLABLE"
    end
    local filter = profile and profile.auraContainerFilter
    if type(filter) == "string" and filter ~= "" then
        return filter
    end
    -- Forever's RAID_IN_COMBAT excludes raid buffs such as Rejuvenation.
    return ClientFlavor.isForever and FOREVER_FILTER or DEFAULT_FILTER
end

function FF:GetAuraContainerFilter(inCombat)
    return GetFilter(inCombat)
end

local BUFF_VISIBILITY_CVAR = "raidFramesDisplayBuffs"
local pendingBuffVisibility, visibilityError

function FF:GetHideBlizzardBuffs()
    return C_CVar and C_CVar.GetCVar(BUFF_VISIBILITY_CVAR) == "0" or false
end

local function ReportVisibilityError(message)
    Utils:Log("ERROR: Blizzard buff visibility:", message)
    if not visibilityError then
        visibilityError = true
        FF:Print("Could not update Blizzard buff visibility. Disable Hide Blizzard Buffs or reload the UI; see the error log for details.")
    end
end

function FF:SetHideBlizzardBuffs(hidden)
    if InCombatLockdown() then
        pendingBuffVisibility = hidden == true
        self:Print("Blizzard buff visibility will update after combat.")
        return
    end
    pendingBuffVisibility = nil
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar)
        or C_CVar.GetCVar(BUFF_VISIBILITY_CVAR) == nil then
        ReportVisibilityError("raidFramesDisplayBuffs is unavailable on this client")
        return
    end
    local value = hidden and "0" or "1"
    local ok, err = pcall(C_CVar.SetCVar, BUFF_VISIBILITY_CVAR, value)
    if not ok or C_CVar.GetCVar(BUFF_VISIBILITY_CVAR) ~= value then
        ReportVisibilityError(ok and "raidFramesDisplayBuffs did not change" or tostring(err))
        return
    end
    local dots = _G.FoxAuras
    if dots and dots.OnBlizzardBuffVisibilityChanged then
        dots:OnBlizzardBuffVisibilityChanged()
    end
end

-- Blizzard draws 11px at 100%; ours is 1px larger.
local DEFAULT_BASE_SIZE = 11
-- Blizzard's party and raid frames always show up to 6 buffs.
local BLIZZARD_MAX_BUFFS = 6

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
    return DEFAULT_BASE_SIZE * math.max(0.5, math.min(2, scale))
end

function FF:GetAuraContainerMatchEditMode()
    local profile = GetProfile()
    return profile ~= nil and profile.auraContainerMatchEditMode == true
end

local function GetIconSize(frame)
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        if frame and frame.GetBuffAuraSize then
            local size = frame:GetBuffAuraSize()
            if type(size) == "number" and not (issecretvalue and issecretvalue(size)) and size > 0 then
                return size
            end
        end
        local size = GetEditModeIconSize()
        if size then
            return size
        end
    end
    local base = profile and tonumber(profile.auraContainerIconSize) or DEFAULT_BASE_SIZE
    local percent = profile and tonumber(profile.auraContainerIconScale) or DEFAULT_ICON_SCALE
    return math.max(4, math.min(64, base)) * math.max(50, math.min(200, percent)) / 100
end


-- The container is anchored by the same point on itself and on the frame, so it sits inside the frame
-- and grows away from that edge.
-- Mirrors Blizzard's private aura layout templates: buffs sit bottom-right (Legacy, Buffs Right) or
-- top-right (Buffs Top). Offsets are relative to the health bar, which Blizzard insets 1 px from the frame
-- (and lifts above the power bar), so they equal Blizzard's frame offsets (-3, 2 + power height) minus that inset.
local function GetEditModeOrganization(frame)
    if frame.GetAuraOrganizationType then
        return frame:GetAuraOrganizationType()
    end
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
    return organization
end

-- Returns the container point, the frame point, the frame to attach to and the offsets.
local function GetAnchor(frame)
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        local organization = GetEditModeOrganization(frame)
        local organizations = Enum and Enum.RaidAuraOrganizationType
        if organization and organizations then
            if organization == organizations.BuffsTopDebuffsBottom then
                return "TOPRIGHT", "TOPRIGHT", frame, -3, -3
            end
            local powerHeight = frame.GetPowerBarUsedHeight and frame:GetPowerBarUsedHeight() or 0
            return "BOTTOMRIGHT", "BOTTOMRIGHT", frame, -3, 2 + powerHeight
        end
        error("Cover Blizzard Buffs cannot determine the aura organization")
    end
    local point, relativePoint, target, x, y = DB:GetBuffAnchors(Blizzard:InRaidGroup())
    local anchorTo = frame
    if target == DB.FRAME_ANCHOR_TARGETS.HEALTHBAR and frame.healthBar then
        anchorTo = frame.healthBar
    end
    return point, relativePoint, anchorTo, x, y
end

local function ApplyContainerPlacement(container, frame)
    local point, relativePoint, anchorTo, x, y = GetAnchor(frame)
    container:ClearAllPoints()
    container:SetPoint(point, anchorTo, relativePoint, x, y)
    if FF:GetAuraContainerMatchEditMode() then
        local top = point == "TOPRIGHT"
        local flow = AnchorUtil and AnchorUtil.FlowLayoutAxis
        if container.SetFlowLayoutAxis and container.SetFlowLayoutAnchorPoint
            and container.SetFlowLayoutGrowthDirection and container.SetFlowLayoutMaximumLineSize and flow then
            container:SetFlowLayoutAxis(flow.Horizontal)
            container:SetFlowLayoutAnchorPoint(top and "TOPRIGHT" or "BOTTOMRIGHT")
            container:SetFlowLayoutGrowthDirection(-1, top and -1 or 1)
            container:SetFlowLayoutMaximumLineSize(GetIconSize(frame) * (top and 6 or 3))
        else
            error("Cover Blizzard Buffs requires AuraContainer flow layout controls")
        end
    end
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

local function GetSort()
    local profile = GetProfile()
    -- Covering Blizzard's buffs only works if ours sit in the same order, because hovering passes through to
    -- Blizzard's icon underneath and its tooltip must describe the aura that is visible. Compact frames
    -- use AuraUtil.DefaultAuraCompare, not the expiration comparator used by our custom-mode default.
    if profile and profile.auraContainerMatchEditMode == true then
        return SORT_METHODS.DEFAULT, 0
    end
    local key = profile and profile.auraContainerSort
    local method = SORT_METHODS[key] or SORT_METHODS[DEFAULT_SORT]
    return method, (profile and profile.auraContainerSortReverse == true) and 1 or 0
end

-- Candidate filters run after the filter string. Matching Edit Mode must show the same buffs as Blizzard,
-- since Blizzard's own buffs can't be hidden, so no extra filtering applies then.
local function GetCandidateFilters()
    local profile = GetProfile()
    local filters = {}
    if not profile or profile.auraContainerMatchEditMode == true then
        return filters
    end
    if profile.auraContainerSource == "MINE" then
        filters.isFromPlayerOrPlayerPet = true
    end
    if profile.auraContainerImportant == true then
        filters.isPriorityAura = true
    end
    local maxDuration = tonumber(profile.auraContainerMaxDuration)
    if maxDuration and maxDuration > 0 then
        filters.maxDuration = maxDuration
    end
    return filters
end

function FF:GetAuraContainerCandidateFilters()
    return GetCandidateFilters()
end

local function GetLayoutOptions(frame)
    return {
        elementSpacing = GetSpacing(),
        lineSpacing = GetSpacing(),
        elementWidth = GetIconSize(frame),
        elementHeight = GetIconSize(frame),
    }
end

local function GetMax()
    local profile = GetProfile()
    if profile and profile.auraContainerMatchEditMode == true then
        return BLIZZARD_MAX_BUFFS
    end
    local value = profile and tonumber(profile.auraContainerMax)
    if not value then
        return DEFAULT_MAX
    end
    return math.max(1, math.min(MAX_LIMIT, math.floor(value)))
end

-- Glow look, tweakable in game with /ff buffs glow ....
-- Size is the glow's scale relative to the icon for ring, proc and alert, and the line thickness in pixels for "border".
local GLOW_DEFAULTS = { style = "alert", color = { 1, 0.15, 0.1 }, alpha = 1, pulse = 0.7, minAlpha = 0.35, fadeIn = 1 }
local GLOW_DEFAULT_SIZE = { ring = 1.7, proc = 1.7, alert = 1.7, border = 2 }
local GLOW_STYLES = { ring = true, proc = true, alert = true, border = true, tint = true, none = true }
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
    if config.style ~= "border" and config.style ~= "tint" then
        config.size = saved.scale or GLOW_DEFAULT_SIZE[config.style] or 1
    end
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
    local fadeParent = CreateFrame("Frame", nil, button)
    fadeParent:SetAllPoints()
    fadeParent:SetFrameLevel(button:GetFrameLevel() + 10)
    local holder = CreateFrame("Frame", nil, fadeParent)
    holder:SetAllPoints()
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
    elseif config.style == "proc" then
        -- Blizzard's action bar proc glow: a looping flipbook (6x5 atlas, 30 frames, 1s); the shared pulse below fades it in and out.
        local proc = holder:CreateTexture(nil, "OVERLAY")
        if pcall(proc.SetAtlas, proc, "UI-HUD-ActionBar-Proc-Loop-Flipbook") then
            proc:SetVertexColor(r, g, b, config.alpha)
            proc:SetPoint("CENTER")
            proc:SetSize(GetIconSize() * config.size, GetIconSize() * config.size)
            AddGlowRegion(button, proc)
            local loop = proc:CreateAnimationGroup()
            loop:SetLooping("REPEAT")
            local flip = loop:CreateAnimation("FlipBook")
            flip:SetFlipBookRows(6)
            flip:SetFlipBookColumns(5)
            flip:SetFlipBookFrames(30)
            flip:SetDuration(1)
            Run("pandemic", button.AddPandemicActiveAnimation, button, loop)
        end
    elseif config.style == "alert" then
        -- Classic spell-activation alert glow.
        local alert = holder:CreateTexture(nil, "OVERLAY")
        alert:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
        alert:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
        alert:SetBlendMode("ADD")
        alert:SetVertexColor(r, g, b, config.alpha)
        alert:SetPoint("CENTER")
        alert:SetSize(GetIconSize() * config.size, GetIconSize() * config.size)
        AddGlowRegion(button, alert)
    elseif config.style == "tint" then
        local tint = holder:CreateTexture(nil, "OVERLAY")
        tint:SetColorTexture(r, g, b, config.alpha)
        tint:SetAllPoints()
        -- Rounded corners via Blizzard's cooldown-manager icon mask; falls back to square if the atlas is missing.
        local mask = holder:CreateMaskTexture()
        mask:SetAllPoints()
        if pcall(mask.SetAtlas, mask, "UI-HUD-CoolDownManager-Mask") then
            tint:AddMaskTexture(mask)
        end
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

    if config.fadeIn > 0 then
        local fadeGroup = fadeParent:CreateAnimationGroup()
        local fadeIn = fadeGroup:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(config.fadeIn)
        fadeIn:SetSmoothing("IN")
        Run("pandemic", button.AddPandemicActiveAnimation, button, fadeGroup)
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

-- /ff buffs glow style|color|alpha|pulse|min|size|reset ...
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
    elseif key == "fadein" and number then
        saved.fadeIn = math.max(0, math.min(2, number))
    elseif key == "min" and number then
        saved.minAlpha = math.max(0, math.min(1, number))
    elseif key == "size" and number and number > 0 then
        local style = GetGlowConfig().style
        if style == "border" then
            saved.size = math.min(number, GetIconSize() / 2)
        else
            saved.scale = math.min(number, 6)
        end
    elseif key then
        self:Print("Usage: glow style ring|proc|alert|border|tint|none, color <RRGGBB or r g b 0-1>, alpha <0-1>, "
            .. "pulse <seconds, 0 = steady>, min <0-1>, fadein <0-2 seconds, 0 = off>, size <glow scale, or border pixels>, reset")
    end

    self:RebuildAuraContainers()
    local config = GetGlowConfig()
    self:Print(("  glow: style %s, color %.2f %.2f %.2f, alpha %.2f, pulse %.2fs, min %.2f, size %.2f"):format(
        config.style, config.color[1], config.color[2], config.color[3], config.alpha, config.pulse, config.minAlpha, config.size))
end

-- Swipe look, tweakable in game with /ff buffs swipe ....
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

-- /ff buffs swipe on|off|edge on|off|reverse on|off|alpha <0-1>|color <RRGGBB>|reset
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

    self:RebuildAuraContainers()
    local config = GetSwipeConfig()
    self:Print(("  swipe: %s, edge %s, reverse %s, color %.2f %.2f %.2f, alpha %.2f"):format(
        config.show and "on" or "off", config.edge and "on" or "off", config.reverse and "on" or "off",
        config.color[1], config.color[2], config.color[3], config.alpha))
end

-- Runs once per button, inside Blizzard's secure call. Regions must be created fresh here, as children
-- of the button, and handed to Blizzard through the setters so it can bind them to the real aura.
local function InitializeButton(button, frame)
    button:SetSize(GetIconSize(frame), GetIconSize(frame))

    -- When covering Blizzard's buffs, let the mouse fall through so only Blizzard's tooltip shows.
    if FF:GetAuraContainerMatchEditMode() then
        if button.SetMouseMotionEnabled then
            button:SetMouseMotionEnabled(false)
        end
        if button.SetMouseClickEnabled then
            button:SetMouseClickEnabled(false)
        end
    end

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

    if not Run("place", ApplyContainerPlacement, container, frame) then
        container:Hide()
        Utils:Log("ERROR: aura container placement failed:", results.place.lastError)
        return nil
    end
    container:SetFrameLevel(AURA_FRAME_LEVEL)

    local unit = frame.displayedUnit or frame.unit
    if unit then
        Run("unit", container.SetUnit, container, unit)
        container._ffUnit = unit
    end

    local added = Run("group", container.AddAuraGroup, container, GROUP_KEY, GetFilter(), {
        maxFrameCount = GetMax(),
        candidateFilters = GetCandidateFilters(),
        sortMethod = (GetSort()),
        sortDirection = select(2, GetSort()),
        initializeFrame = function(button)
            Run("button", InitializeButton, button, frame)
        end,
        layout = GetLayoutOptions(frame),
    })
    if not added then
        return nil
    end

    Run("enable", container.SetEnabled, container, true)
    container._ffIconSize = GetIconSize(frame)
    return container
end

function FF:UpdateAuraContainer(frame)
    if not frame then
        return
    end

    local container = frame._ffAuraContainerWidget
    if not self:IsAuraContainerEnabled() then
        if container then
            Run("enable", container.SetEnabled, container, false)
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
    if self:GetAuraContainerMatchEditMode() and container._ffIconSize ~= GetIconSize(frame) then
        Run("enable", container.SetEnabled, container, false)
        container:Hide()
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
        if not Run("place", ApplyContainerPlacement, container, frame) then
            container:Hide()
            Utils:Log("ERROR: aura container placement failed:", results.place.lastError)
            return
        end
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

-- Blizzard builds a container's buttons once, so look changes (size, glow, swipe, timer) need fresh
-- containers. The old ones are disabled and hidden; the API can't destroy them. Debounced for slider drags.
local rebuildPending = false

function FF:RebuildAuraContainers()
    if rebuildPending then
        return
    end
    rebuildPending = true
    C_Timer.After(0.25, function()
        rebuildPending = false
        for _, frame in ipairs(Blizzard:GetFrames()) do
            local old = frame._ffAuraContainerWidget
            if old then
                Run("enable", old.SetEnabled, old, false)
                old:Hide()
                frame._ffAuraContainerWidget = nil
            end
            FF:UpdateAuraContainer(frame)
        end
    end)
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
        Run("enable", container.SetEnabled, container, self:IsAuraContainerEnabled())
    end)
    return true
end

function FF:GetAuraContainerShowTimer()
    local profile = GetProfile()
    return profile ~= nil and profile.auraContainerTimer == true
end

function FF:SetAuraContainerShowTimer(show)
    local profile = GetProfile()
    if profile then
        profile.auraContainerTimer = show and true or nil
    end
    self:RebuildAuraContainers()
end

-- Base icon size in pixels, before the scale.
function FF:SetAuraContainerIconSize(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerIconSize = tonumber(value)
    end
    self:RebuildAuraContainers()
end

-- Percentage of Blizzard's base icon size, 50-200 like Edit Mode's Buff Icon Size.
function FF:SetAuraContainerIconScale(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerIconScale = tonumber(value)
    end
    self:RebuildAuraContainers()
end

-- Overrides size, spacing, anchor and offset while on. Rebuilds so the size is re-read from Edit Mode.
function FF:SetAuraContainerMatchEditMode(enabled)
    local profile = GetProfile()
    if profile then
        profile.auraContainerMatchEditMode = enabled and true or nil
    end
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
        Run("place", container.SetAuraGroupLayout, container, GROUP_KEY, GetLayoutOptions(frame))
        Run("group", container.SetAuraGroupMaxFrameCount, container, GROUP_KEY, GetMax())
    end)
    self:RebuildAuraContainers()
end

function FF:UpdateAuraContainerPlacement()
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
    end)
end

function FF:SetAuraContainerSpacing(value)
    local profile = GetProfile()
    if profile then
        profile.auraContainerSpacing = tonumber(value)
    end
    ForEachContainer(function(container, frame)
        Run("place", container.SetAuraGroupLayout, container, GROUP_KEY, GetLayoutOptions(frame))
    end)
end

-- Clears every aura container setting.
function FF:ResetAuraContainer()
    local profile = GetProfile()
    if not profile then
        return
    end
    self:SetHideBlizzardBuffs(false)
    self:SetAuraContainerEnabled(false)
    profile.auraContainerFilter = nil
    profile.auraContainerMax = nil
    profile.auraContainerSort = nil
    profile.auraContainerSortReverse = nil
    profile.auraContainerSource = nil
    profile.auraContainerImportant = nil
    profile.auraContainerMaxDuration = nil
    profile.auraContainerIconSize = nil
    profile.auraContainerIconScale = nil
    profile.auraContainerSpacing = nil
    profile.auraContainerMatchEditMode = nil
    profile.auraContainerTimer = nil
    profile.auraContainerGlowConfig = nil
    profile.auraContainerSwipe = nil
    DB:ResetBuffFrameSettings()
    ForEachContainer(function(container, frame)
        Run("place", ApplyContainerPlacement, container, frame)
    end)
    self:RebuildAuraContainers()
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

function FF:SetAuraContainerSort(key, reverse)
    local profile = GetProfile()
    if not profile then
        return
    end
    if key ~= nil then
        profile.auraContainerSort = SORT_METHODS[key] and key or nil
    end
    if reverse ~= nil then
        profile.auraContainerSortReverse = reverse == true or nil
    end
    local method, direction = GetSort()
    ForEachContainer(function(container)
        Run("group", container.SetAuraGroupSortMethod, container, GROUP_KEY, method, direction)
    end)
end

local function ApplyCandidateFilters()
    ForEachContainer(function(container)
        Run("group", container.SetAuraGroupCandidateFilters, container, GROUP_KEY, GetCandidateFilters())
    end)
end

function FF:SetAuraContainerCandidateFilter(name, value)
    local profile = GetProfile()
    if not profile then
        return
    end
    if name == "source" then
        profile.auraContainerSource = value == "MINE" and "MINE" or nil
    elseif name == "important" then
        profile.auraContainerImportant = value == true or nil
    elseif name == "maxDuration" then
        local seconds = tonumber(value)
        profile.auraContainerMaxDuration = seconds and seconds > 0 and seconds or nil
    end
    ApplyCandidateFilters()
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

-- Lists every helpful aura on every frame's unit with the filter flags the client reports for it, to see
-- why a buff is or isn't covered. A flag is shown when the aura passes HELPFUL plus that flag. Values are only
-- printed when they are not secret.
local DUMP_FLAGS = { "PLAYER", "RAID", "RAID_IN_COMBAT", "RAID_PLAYER_DISPELLABLE", "EXTERNAL_DEFENSIVE" }

function FF:DumpAuraContainer()
    self:Print(("Flags: %s (in combat: %s)"):format(table.concat(DUMP_FLAGS, ", "), tostring(InCombatLockdown())))
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, "HELPFUL", 40, Enum.UnitAuraSortRule.Expiration)
        if ok and type(ids) == "table" then
            self:Print(("%s: %d helpful auras"):format(tostring(unit), #ids))
            for _, id in ipairs(ids) do
                local gotData, data = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
                if not gotData or not data or (issecretvalue and issecretvalue(data.spellId)) then
                    self:Print("  secret")
                else
                    local flags = {}
                    for _, extra in ipairs(DUMP_FLAGS) do
                        local queried, isOut = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, id, "HELPFUL|" .. extra)
                        flags[#flags + 1] = (queried and not isOut) and "Y" or "-"
                    end
                    self:Print(("  %s (%s) from %s canApply=%s [%s]"):format(tostring(data.name), tostring(data.spellId),
                        tostring(data.sourceUnit), tostring(data.canApplyAura), table.concat(flags, " ")))
                end
            end
        end
    end
end

function FF:PrintAuraContainerStatus()
    self:Print(("Aura container: %s, filter %s, max %d, icon size %.1f%s, timer %s, in combat %s"):format(
        self:IsAuraContainerEnabled() and "on" or "off", (GetFilter():gsub("|", "||")), GetMax(), GetIconSize(),
        self:GetAuraContainerMatchEditMode() and " (matches Edit Mode)" or "",
        self:GetAuraContainerShowTimer() and "shown" or "hidden",
        tostring(InCombatLockdown())))
    self:Print(("  spacing %g"):format(GetSpacing()))
    for _, line in ipairs(self:GetAuraContainerExportLines()) do
        self:Print("  " .. line)
    end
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

-- Settings page API. Reads return the stored value (not the Edit Mode override), so controls show what the user chose.
local function RawNumber(key, default, min, max)
    local profile = GetProfile()
    local value = profile and tonumber(profile[key])
    return value and math.max(min, math.min(max, value)) or default
end

local function SaveSub(key, field, value)
    local profile = GetProfile()
    if not profile then
        return
    end
    profile[key] = profile[key] or {}
    profile[key][field] = value
    FF:RebuildAuraContainers()
end

function FF:GetAuraContainerSetting(name)
    local glow, swipe = GetGlowConfig(), GetSwipeConfig()
    if name == "hideBlizzardBuffs" then
        return self:GetHideBlizzardBuffs()
    elseif name == "mode" then
        if not self:IsAuraContainerEnabled() then
            return "OFF"
        end
        return self:GetAuraContainerMatchEditMode() and "MATCH" or "ENABLED"
    elseif name == "max" then
        return GetMax()
    elseif name == "source" then
        local profile = GetProfile()
        return profile and profile.auraContainerSource == "MINE" and "MINE" or "ALL"
    elseif name == "important" then
        local profile = GetProfile()
        return profile ~= nil and profile.auraContainerImportant == true
    elseif name == "maxDuration" then
        return RawNumber("auraContainerMaxDuration", 0, 0, 3600)
    elseif name == "sort" then
        local profile = GetProfile()
        return SORT_METHODS[profile and profile.auraContainerSort] and profile.auraContainerSort or DEFAULT_SORT
    elseif name == "sortReverse" then
        local profile = GetProfile()
        return profile ~= nil and profile.auraContainerSortReverse == true
    elseif name == "spacing" then
        return RawNumber("auraContainerSpacing", ICON_SPACING, 0, 20)
    elseif name == "iconSize" then
        return RawNumber("auraContainerIconSize", DEFAULT_BASE_SIZE, 4, 64)
    elseif name == "scale" then
        return RawNumber("auraContainerIconScale", DEFAULT_ICON_SCALE, 50, 200)
    elseif name == "timer" then
        return self:GetAuraContainerShowTimer()
    elseif name == "glowStyle" then
        return glow.style
    elseif name == "glowPulse" then
        return glow.pulse
    elseif name == "glowFadeIn" then
        return glow.fadeIn
    elseif name == "glowAlpha" then
        return glow.alpha
    elseif name == "glowSize" then
        return glow.size
    elseif name == "swipeShow" then
        return swipe.show
    elseif name == "swipeEdge" then
        return swipe.edge
    elseif name == "swipeReverse" then
        return swipe.reverse
    elseif name == "swipeAlpha" then
        return swipe.alpha
    end
end

local EXPORT_SETTINGS = {
    "mode", "hideBlizzardBuffs", "max", "spacing", "iconSize", "scale", "timer", "source", "important", "maxDuration", "sort", "sortReverse",
    "glowStyle", "glowPulse", "glowFadeIn", "glowAlpha", "glowSize",
    "swipeShow", "swipeEdge", "swipeReverse", "swipeAlpha",
}

-- Effective buff values (stored or default), for /ff export.
function FF:GetAuraContainerExportLines()
    local lines = {}
    for _, name in ipairs(EXPORT_SETTINGS) do
        lines[#lines + 1] = ("%s = %s"):format(name, tostring(self:GetAuraContainerSetting(name)))
    end
    local function Color(label, color)
        lines[#lines + 1] = ("%s = %.2f, %.2f, %.2f"):format(label, color[1], color[2], color[3])
    end
    Color("glowColor", GetGlowConfig().color)
    Color("swipeColor", GetSwipeConfig().color)
    return lines
end

function FF:SetAuraContainerSetting(name, value)
    if name == "hideBlizzardBuffs" then
        self:SetHideBlizzardBuffs(value == true)
    elseif name == "mode" then
        self:SetAuraContainerMatchEditMode(value == "MATCH")
        self:SetAuraContainerEnabled(value ~= "OFF")
    elseif name == "max" then
        self:SetAuraContainerMax(value)
    elseif name == "source" or name == "important" or name == "maxDuration" then
        self:SetAuraContainerCandidateFilter(name, value)
    elseif name == "sort" then
        self:SetAuraContainerSort(value, nil)
    elseif name == "sortReverse" then
        self:SetAuraContainerSort(nil, value == true)
    elseif name == "spacing" then
        self:SetAuraContainerSpacing(value)
    elseif name == "iconSize" then
        self:SetAuraContainerIconSize(value)
    elseif name == "scale" then
        self:SetAuraContainerIconScale(value)
    elseif name == "timer" then
        self:SetAuraContainerShowTimer(value == true)
    elseif name == "glowStyle" and GLOW_STYLES[value] then
        SaveSub("auraContainerGlowConfig", "style", value)
    elseif name == "glowPulse" then
        SaveSub("auraContainerGlowConfig", "pulse", tonumber(value))
    elseif name == "glowSize" then
        SaveSub("auraContainerGlowConfig", "scale", tonumber(value))
    elseif name == "glowFadeIn" then
        SaveSub("auraContainerGlowConfig", "fadeIn", tonumber(value))
    elseif name == "glowAlpha" then
        SaveSub("auraContainerGlowConfig", "alpha", tonumber(value))
    elseif name == "swipeShow" then
        SaveSub("auraContainerSwipe", "show", value == true)
    elseif name == "swipeEdge" then
        SaveSub("auraContainerSwipe", "edge", value == true)
    elseif name == "swipeReverse" then
        SaveSub("auraContainerSwipe", "reverse", value == true)
    elseif name == "swipeAlpha" then
        SaveSub("auraContainerSwipe", "alpha", tonumber(value))
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and pendingBuffVisibility ~= nil then
        FF:SetHideBlizzardBuffs(pendingBuffVisibility)
    end
    if event ~= "GROUP_ROSTER_UPDATE" then
        if (event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED")
            and FF:IsAuraContainerEnabled() and FF:GetAuraContainerMatchEditMode() then
            ForEachContainer(function(container)
                Run("group", container.SetAuraGroupFilterString, container, GROUP_KEY, GetFilter())
            end)
        end
        return
    end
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
