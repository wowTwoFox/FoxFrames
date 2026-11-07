local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Blizzard = addon.Blizzard
local DB = addon.DB
local ClientFlavor = assert(addon.ClientFlavor, "FoxFrames: ClientFlavor missing (load order issue)")

-- Dots: small markers on a party or raid frame while its unit has a chosen helpful buff. Buffs belong to one of
-- three groups (primary, secondary, tertiary). Each group has its own placement, direction and spacing, and each
-- buff its own color. A group is one AuraContainer with one aura group per buff, filtered by spell ID, so
-- Blizzard shows the markers in combat and we never read aura data.
local DOT_FRAME_LEVEL = 140
local PALETTE = {
    { 0.1, 1, 0.2 }, { 1, 0.85, 0.1 }, { 0.2, 0.7, 1 }, { 1, 0.3, 0.3 },
    { 0.8, 0.4, 1 }, { 1, 0.6, 0.1 }, { 0.1, 1, 0.9 }, { 1, 1, 1 },
}

local GROUPS = { primary = "Primary", secondary = "Secondary", tertiary = "Tertiary" }
local GROUP_ORDER = { "primary", "secondary", "tertiary" }

FF.DOTS_GROUPS = GROUPS
FF.DOTS_GROUP_ORDER = GROUP_ORDER

local function GetProfile()
    local globals = addon.GlobalsDB
    return globals and globals.GetDBProfile and globals:GetDBProfile()
end

local function GetData(create)
    local profile = GetProfile()
    if not profile then
        return nil
    end
    if type(profile.dots) ~= "table" then
        if not create then
            return nil
        end
        profile.dots = {}
    end
    return profile.dots
end

-- Buff lists and colors are saved per specialization; style, size and placement are shared by all of them.
local function GetSpecID()
    local index = GetSpecialization and GetSpecialization()
    local id = index and GetSpecializationInfo and GetSpecializationInfo(index)
    return id or 0
end

local function GetSpecData(create)
    local data = GetData(create)
    if not data then
        return nil
    end
    local specID = GetSpecID()
    if type(data.specs) ~= "table" then
        if not create then
            return nil
        end
        data.specs = {}
    end
    if type(data.specs[specID]) ~= "table" then
        if not create then
            return nil
        end
        data.specs[specID] = {}
    end
    return data.specs[specID]
end

local function GetSeenSpecData(create)
    local globals = addon.GlobalsDB
    local character = globals and globals.db and globals.db.char
    if type(character) ~= "table" then
        return nil
    end
    if type(character.dotSpellDiscovery) ~= "table" then
        if not create then
            return nil
        end
        character.dotSpellDiscovery = {}
    end
    local discovery = character.dotSpellDiscovery
    local specID = GetSpecID()
    if type(discovery[specID]) ~= "table" then
        if not create then
            return nil
        end
        discovery[specID] = {}
    end
    return discovery[specID]
end

-- Buffs eligible for the Buffs containers, recorded per spec from the player and group units. Filtered
-- aura fields are unreadable in restricted states, so those entries are skipped.
function FF:GetSeenSpells()
    local spec = GetSeenSpecData()
    return spec and spec.seenFilterVersion == 6 and type(spec.seen) == "table" and spec.seen or {}
end

function FF:ClearSeenSpells()
    local spec = GetSeenSpecData(true)
    if not spec then
        return false
    end
    spec.seen = {}
    spec.seenFilterVersion = 6
    if addon.DotOrganizer then
        addon.DotOrganizer:RefreshIfOpen()
    end
    return true
end

function FF:GetSeenSpellID(name)
    for spellID, seenName in pairs(self:GetSeenSpells()) do
        if seenName:lower() == name:lower() then
            return spellID
        end
    end
end

local function IsReadable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function RecordUnitBuffs(unit)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return
    end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then
        return
    end
    local spec = GetSeenSpecData(true)
    if not spec then
        return
    end
    if spec.seenFilterVersion ~= 6 then
        spec.seen = {}
        spec.seenFilterVersion = 6
    end
    local filter = FF.GetAuraContainerFilter and FF:GetAuraContainerFilter(true) or "HELPFUL|RAID_IN_COMBAT"
    local candidateFilters = FF.GetAuraContainerCandidateFilters
        and FF:GetAuraContainerCandidateFilters() or {}
    for index = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex(unit, index, filter)
        if not aura then
            break
        end
        local eligible = IsReadable(aura.spellId) and IsReadable(aura.name)
        if eligible and candidateFilters.isFromPlayerOrPlayerPet then
            eligible = IsReadable(aura.sourceUnit)
                and (aura.sourceUnit == "player" or aura.sourceUnit == "pet")
        end
        if eligible and candidateFilters.isPriorityAura then
            eligible = IsReadable(aura.isPriorityAura) and aura.isPriorityAura == true
        end
        if eligible and candidateFilters.maxDuration then
            eligible = IsReadable(aura.duration) and type(aura.duration) == "number"
                and aura.duration <= candidateFilters.maxDuration
        end
        if eligible then
            spec.seen = spec.seen or {}
            if spec.seen[aura.spellId] == nil then
                spec.seen[aura.spellId] = aura.name
            end
        end
    end
end

local seenPending = {}
local seenWatcher = CreateFrame("Frame")
seenWatcher:RegisterEvent("UNIT_AURA")
seenWatcher:SetScript("OnEvent", function(_, _, unit)
    if type(unit) ~= "string" or seenPending[unit] then
        return
    end
    if unit ~= "player" and not unit:find("^party%d") and not unit:find("^raid%d") then
        return
    end
    seenPending[unit] = true
    C_Timer.After(1, function()
        seenPending[unit] = nil
        RecordUnitBuffs(unit)
    end)
end)

-- Only names that still exist in the spell list are kept, so a removed spell can't leave a dead entry.
function FF:GetDotList(group)
    local spec = GetSpecData()
    local list = {}
    local saved = spec and type(spec.lists) == "table" and spec.lists[group]
    if type(saved) == "table" then
        for _, name in ipairs(saved) do
            if self:ResolveTrackedSpell(name) then
                list[#list + 1] = name
            end
        end
    end
    return list
end

function FF:SetDotList(group, names)
    local spec = GetSpecData(true)
    if not (spec and GROUPS[group]) then
        return
    end
    spec.lists = spec.lists or {}
    spec.lists[group] = #names > 0 and names or nil
    self:RebuildDots()
end

-- Seen buffs that aren't in any group yet, sorted by name. Entries are { name, id, class }.
function FF:GetUnassignedDotSpells()
    local trackedIDsByName = {}
    for _, group in ipairs(self:GetTrackedSpellGroups()) do
        for _, spell in ipairs(group[2]) do
            trackedIDsByName[spell[1]:lower()] = { spell[2], spell[3] }
        end
    end

    local assignedNames = {}
    local assignedIDs = {}
    for _, group in ipairs(self.DOTS_GROUP_ORDER) do
        for _, name in ipairs(self:GetDotList(group)) do
            local normalizedName = name:lower()
            assignedNames[normalizedName] = true
            for _, id in ipairs(trackedIDsByName[normalizedName] or {}) do
                if id then
                    assignedIDs[id] = true
                end
            end
        end
    end

    local available = {}
    local seenIDs = {}
    local seenNames = {}
    for _, group in ipairs(self:GetAvailableSpellGroups()) do
        for _, spell in ipairs(group[2]) do
            local name = spell[1]
            local id = tonumber(spell[2])
            local normalizedName = type(name) == "string" and name:lower()
            if normalizedName and id and not assignedNames[normalizedName] and not assignedIDs[id]
                and not seenNames[normalizedName] and not seenIDs[id] then
                available[#available + 1] = {
                    name = name,
                    id = id,
                    class = group[1],
                }
                seenNames[normalizedName] = true
                seenIDs[id] = true
            end
        end
    end
    table.sort(available, function(a, b)
        if a.name == b.name then
            return (a.id or 0) < (b.id or 0)
        end
        return a.name < b.name
    end)
    return available
end

function FF:GetDefaultDotColor(name)
    local sorted = self:GetTrackedSpellNames()
    for index, spellName in ipairs(sorted) do
        if spellName == name then
            local color = PALETTE[(index - 1) % #PALETTE + 1]
            return color[1], color[2], color[3]
        end
    end
    local spellID = self:ResolveTrackedSpell(name)
    if spellID then
        local color = PALETTE[spellID % #PALETTE + 1]
        return color[1], color[2], color[3]
    end
    return 1, 1, 1
end

function FF:GetDotColor(name)
    local spec = GetSpecData()
    local color = spec and type(spec.colors) == "table" and spec.colors[name]
    if type(color) == "table" and tonumber(color.r) and tonumber(color.g) and tonumber(color.b) then
        return color.r, color.g, color.b
    end
    return self:GetDefaultDotColor(name)
end

function FF:GetDotStyle(name)
    local spec = GetSpecData()
    local style = spec and type(spec.styles) == "table" and spec.styles[name]
    return style == DB.DOT_STYLES.ICON and DB.DOT_STYLES.ICON or DB.DOT_STYLES.DOT
end

function FF:SetDotStyle(name, style)
    assert(style == DB.DOT_STYLES.DOT or style == DB.DOT_STYLES.ICON, "invalid dot style")
    local spec = GetSpecData(true)
    if spec then
        spec.styles = spec.styles or {}
        spec.styles[name] = style == DB.DOT_STYLES.ICON and style or nil
        self:RebuildDots()
    end
end

-- Flashing is per buff and on by default; only buffs explicitly turned off are stored.
function FF:IsDotFlashAvailable()
    return not ClientFlavor.isForever
end

function FF:GetDotFlash(name)
    if not self:IsDotFlashAvailable() then
        return false
    end
    local spec = GetSpecData()
    return not (spec and spec.noFlash and spec.noFlash[name])
end

function FF:SetDotFlash(name, enabled)
    local spec = GetSpecData(true)
    if spec then
        spec.noFlash = spec.noFlash or {}
        spec.noFlash[name] = (not enabled) or nil
        self:RebuildDots()
    end
end

function FF:GetDotCountdownThreshold(name)
    local spec = GetSpecData()
    local value = spec and type(spec.countdownSeconds) == "table" and spec.countdownSeconds[name]
    if type(value) == "number" and value >= 0 and value <= 60 and value == math.floor(value) then
        return value
    end
    if spec and type(spec.countdowns) == "table" and spec.countdowns[name] == true then
        local previous = type(spec.countdownThresholds) == "table" and spec.countdownThresholds[name]
        if type(previous) == "number" and previous >= 1 and previous <= 60 and previous == math.floor(previous) then
            return previous
        end
        return 5
    end
    return 0
end

function FF:SetDotCountdownThreshold(name, seconds)
    assert(type(seconds) == "number" and seconds >= 0 and seconds <= 60 and seconds == math.floor(seconds),
        "dot countdown threshold must be a whole number between 0 and 60 seconds")
    local spec = GetSpecData(true)
    if spec then
        spec.countdownSeconds = spec.countdownSeconds or {}
        spec.countdownSeconds[name] = seconds
        self:RebuildDots()
    end
end

local debugExpiryPulse = false

function FF:GetDotDebugExpiryPulse()
    return debugExpiryPulse and addon.Utils:IsDebugEnabled()
end

function FF:SetDotDebugExpiryPulse(enabled)
    if enabled and not addon.Utils:IsDebugEnabled() then
        return false
    end
    if debugExpiryPulse ~= enabled then
        debugExpiryPulse = enabled
        self:RebuildDots()
    end
    return true
end

function FF:SetDotColor(name, r, g, b)
    local spec = GetSpecData(true)
    if spec then
        spec.colors = spec.colors or {}
        spec.colors[name] = { r = r, g = g, b = b }
        self:RebuildDots()
    end
end

-- Clears this specialization's buffs and colors, and resets shared dot display settings.
function FF:ResetDots()
    local data = GetData()
    if data then
        if type(data.specs) == "table" then
            data.specs[GetSpecID()] = nil
        end
        data.showCountdown = nil
        DB:ResetDotSettings()
        self:RebuildDots()
        if addon.SettingsCommon then
            addon.SettingsCommon:RefreshSettingsLayout()
        end
    end
end

-- Each specialization has its own buffs, so the markers and the settings page follow a spec change.
local specWatcher = CreateFrame("Frame")
specWatcher:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
specWatcher:RegisterEvent("PLAYER_TALENT_UPDATE")
specWatcher:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then
        return
    end
    FF:RebuildDots()
    if addon.SettingsCommon then
        addon.SettingsCommon:RefreshSettingsLayout()
    end
end)

-- The container is pinned by the placement's anchor point. Layout starts from the matching corner and grows
-- the way the group's direction says; Auto goes horizontally, away from the anchored side.
local function ApplyPlacement(container, frame, group)
    local point, relativePoint, target, x, y = DB:GetDotAnchors(group, Blizzard:InRaidGroup())
    local anchorTo = frame
    if target == DB.FRAME_ANCHOR_TARGETS.HEALTHBAR and frame.healthBar then
        anchorTo = frame.healthBar
    end
    container:ClearAllPoints()
    container:SetPoint(point, anchorTo, relativePoint, x, y)

    local direction = DB:GetDotDirection(group)
    if direction == DB.DOT_DIRECTIONS.AUTO then
        direction = point:find("RIGHT") and "LEFT" or "RIGHT"
    end
    local vertical = direction == "UP" or direction == "DOWN"
    local anchorV = (direction == "UP" and "BOTTOM") or (direction == "DOWN" and "TOP")
        or (point:find("BOTTOM") and "BOTTOM") or "TOP"
    local anchorH = (direction == "LEFT" and "RIGHT") or (direction == "RIGHT" and "LEFT")
        or (point:find("RIGHT") and "RIGHT") or "LEFT"
    local flow = AnchorUtil and AnchorUtil.FlowLayoutAxis
    if container.SetFlowLayoutAxis and flow then
        pcall(container.SetFlowLayoutAxis, container, vertical and flow.Vertical or flow.Horizontal)
    end
    if container.SetFlowLayoutAnchorPoint then
        pcall(container.SetFlowLayoutAnchorPoint, container, anchorV .. anchorH)
    end
    if container.SetFlowLayoutGrowthDirection then
        pcall(container.SetFlowLayoutGrowthDirection, container, anchorH == "RIGHT" and -1 or 1, anchorV == "BOTTOM" and 1 or -1)
    end
end

-- Blizzard controls the pandemic window; the flash does not read or compare aura timing values.
local function AddExpiryFlash(button, holder)
    local flash = holder:CreateAnimationGroup()
    flash:SetLooping("BOUNCE")
    local fade = flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(0.5)
    fade:SetSmoothing("IN_OUT")
    button:AddPandemicActiveAnimation(flash)
end

local FLAT = "Interface\\Buttons\\WHITE8X8"

local countdownCurve
local countdownFormatters = {}
local countdownErrorLogged = false

local function AddCountdown(button, size, threshold)
    local textFrame = CreateFrame("Frame", nil, button)
    textFrame:SetAllPoints(button)
    textFrame:SetFrameLevel(button:GetFrameLevel() + 1)
    local text = textFrame:CreateFontString(nil, "OVERLAY")
    local fontSize = math.max(8, math.min(14, size * 0.8))
    text:SetPoint("CENTER", textFrame, "CENTER")
    text:SetSize(math.max(size, fontSize) * 2, math.max(size, fontSize) * 2)
    text:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")

    if button._ffDotPreview then
        text:SetText(tostring(math.min(2, threshold - 1)))
        text:SetTextColor(1, 0.3, 0.2)
        return
    end

    assert(type(button.SetDurationText) == "function", "duration text is not supported on this client")
    assert(C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor
        and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear
        and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingPercent,
        "duration color curves are not supported on this client")
    assert(C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
        and Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Down,
        "duration formatters are not supported on this client")
    if not countdownCurve then
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Linear)
        curve:AddPoint(0, CreateColor(1, 0.2, 0.2))
        curve:AddPoint(50, CreateColor(1, 0.85, 0.2))
        curve:AddPoint(100, CreateColor(1, 1, 1))
        countdownCurve = curve
    end
    if not countdownFormatters[threshold] then
        local formatter = C_StringUtil.CreateNumericRuleFormatter()
        formatter:AddBreakpoint({
            threshold = 0, step = 1, rounding = Enum.NumericRuleFormatRounding.Down, min = 0, format = "%d",
        })
        formatter:AddBreakpoint({
            threshold = threshold, step = 1, rounding = Enum.NumericRuleFormatRounding.Down, format = "",
        })
        countdownFormatters[threshold] = formatter
    end
    button:SetDurationText(text, {
        textFormatter = countdownFormatters[threshold],
        textColor = { curve = countdownCurve, property = Enum.DurationTextBindingProperty.RemainingPercent },
    })
end

local expiryFormatters = {}
local expiryErrorLogged = false

local function AddExpiryOverlay(button, size, isIcon)
    local textFrame = CreateFrame("Frame", nil, button)
    textFrame:SetAllPoints(button)
    textFrame:SetFrameLevel(button:GetFrameLevel() + 1)
    local text = textFrame:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER")
    text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    text:SetJustifyH("CENTER")

    local texture = isIcon and FLAT or "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
    local pixels = math.floor(size + 0.5)
    local tint = isIcon and "255:30:30" or "255:255:255"
    local image = ("|T%s:%d:%d:0:0:1:1:0:1:0:1:%s|t"):format(texture, pixels, pixels, tint)
    local pulse = textFrame:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.8)
    fade:SetToAlpha(0.2)
    fade:SetDuration(0.5)
    fade:SetSmoothing("IN_OUT")

    if button._ffDotPreview then
        text:SetText(image)
        pulse:Play()
        return
    end

    assert(type(button.SetDurationText) == "function", "duration text is not supported on this client")
    assert(type(button.AddAuraShownAnimation) == "function", "aura animations are not supported on this client")
    assert(C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
        and Enum and Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Down,
        "duration formatters are not supported on this client")
    local key = (isIcon and "icon:" or "dot:") .. pixels
    if not expiryFormatters[key] then
        local formatter = C_StringUtil.CreateNumericRuleFormatter()
        local down = Enum.NumericRuleFormatRounding.Down
        formatter:AddBreakpoint({ threshold = 0, step = 1, rounding = down, min = 1, format = image })
        formatter:AddBreakpoint({ threshold = 5, step = 1, rounding = down, format = "" })
        expiryFormatters[key] = formatter
    end
    button:AddAuraShownAnimation(pulse)
    button:SetDurationText(text, {
        textFormatter = expiryFormatters[key],
    })
end

local function AddLayer(button, layer, grow, r, g, b, a)
    local texture = button:CreateTexture(nil, layer, nil, grow > 0 and 0 or 1)
    texture:SetPoint("TOPLEFT", -grow, grow)
    texture:SetPoint("BOTTOMRIGHT", grow, -grow)
    texture:SetTexture(FLAT)
    texture:SetVertexColor(r, g, b, a)
    return texture
end

local function StyleButton(button, size, isIcon, flashes, r, g, b, threshold, showDebugPulse)
    button:SetSize(size, size)
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints(button)
    if isIcon then
        local texture = AddLayer(holder, "OVERLAY", 0, 1, 1, 1, 1)
        button:SetIcon(texture)
    else
        local indicator = addon.DotIndicator:Create(holder, size)
        addon.DotIndicator:SetColor(indicator, r, g, b)
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetAlpha(0)
        button:SetIcon(icon)
    end
    if flashes then
        local ok, err = pcall(AddExpiryFlash, button, holder)
        if not ok then
            local version, build, _, interface = GetBuildInfo()
            addon.Utils:Log("ERROR: Dot flash setup failed", err, version, build, interface, WOW_PROJECT_ID)
        end
    end
    if showDebugPulse then
        local ok, err = pcall(AddExpiryOverlay, button, size, isIcon)
        if not ok and not expiryErrorLogged then
            expiryErrorLogged = true
            addon.Utils:Log("ERROR: Dot expiry overlay setup failed", err)
            FF:Print("Dot expiry overlay could not be enabled on this client. Enable debug logging for details.")
        end
    elseif threshold > 0 then
        local ok, err = pcall(AddCountdown, button, size, threshold)
        if not ok and not countdownErrorLogged then
            countdownErrorLogged = true
            addon.Utils:Log("ERROR: Dot countdown setup failed", err)
            FF:Print("Dot countdown could not be enabled on this client. Enable debug logging for details.")
        end
    end
end

-- A container factory is function(parent) returning an object with the AuraContainer methods used below.
-- The live one makes Blizzard's widget; a preview can pass its own.
local function CreateLiveContainer(parent)
    return CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
end

-- While set, frames that aren't given a factory use this one instead of the live one (preview mode).
local previewFactory

local function CreateContainer(frame, unit, group, names, newContainer)
    local size = DB:GetDotSize(group)
    local showDebugPulse = FF:GetDotDebugExpiryPulse()

    local ok, container = pcall(newContainer or previewFactory or CreateLiveContainer, frame)
    if not ok or not container then
        return nil
    end
    container:SetFrameLevel(DOT_FRAME_LEVEL)
    ApplyPlacement(container, frame, group)

    local spacing = DB:GetDotSpacing(group)
    local added = 0
    for order, name in ipairs(names) do
        local spellID = FF:ResolveTrackedSpell(name)
        local r, g, b = FF:GetDotColor(name)
        local isIcon = FF:GetDotStyle(name) == DB.DOT_STYLES.ICON
        local flashes = FF:GetDotFlash(name)
        local threshold = FF:GetDotCountdownThreshold(name)
        local groupAdded = spellID and pcall(container.AddAuraGroup, container, "dot" .. order, "HELPFUL", {
            maxFrameCount = 1,
            candidateFilters = { includeSpellIDs = { [spellID] = true } },
            initializeFrame = function(button)
                local styled, err = pcall(StyleButton, button, size, isIcon, flashes, r, g, b, threshold, showDebugPulse)
                if not styled then
                    addon.Utils:Log("ERROR: Dot styling failed", err)
                end
            end,
            layout = {
                elementSpacing = spacing,
                lineSpacing = spacing,
                groupSpacing = spacing,
                elementWidth = size,
                elementHeight = size,
                layoutIndex = order,
            },
        })
        if groupAdded then
            added = added + 1
        end
    end
    if added == 0 then
        container:Hide()
        return nil
    end
    pcall(container.SetUnit, container, unit)
    container._ffUnit = unit
    pcall(container.SetEnabled, container, true)
    return container
end

local function RemoveContainers(frame)
    local widgets = frame._ffDotWidgets
    if not widgets then
        return
    end
    for _, container in pairs(widgets) do
        pcall(container.SetEnabled, container, false)
        container:Hide()
    end
    frame._ffDotWidgets = nil
end

-- Removes the containers from a frame, for callers that draw dots on their own frame (a preview).
function FF:ClearDots(frame)
    RemoveContainers(frame)
end

-- Preview mode draws the real frames' dots with the given factory (nil turns it off) and rebuilds them.
function FF:SetDotsPreviewFactory(factory)
    previewFactory = factory
    self:RebuildDots()
end

-- Keeps each position on the unit its frame currently shows; frames get new units when the roster changes.
-- newContainer is only passed for frames that aren't Blizzard's; they get their containers from it.
function FF:UpdateDots(frame, newContainer)
    if not frame then
        return
    end
    local unit = frame.displayedUnit or frame.unit
    local widgets = frame._ffDotWidgets
    if not widgets then
        widgets = {}
        frame._ffDotWidgets = widgets
    end
    for _, group in ipairs(GROUP_ORDER) do
        local container = widgets[group]
        if not unit then
            if container then
                container:Hide()
            end
        else
            if not container then
                local names = self:GetDotList(group)
                if #names > 0 then
                    container = CreateContainer(frame, unit, group, names, newContainer)
                    widgets[group] = container
                end
            end
            if container then
                if container._ffUnit ~= unit and pcall(container.SetUnit, container, unit) then
                    container._ffUnit = unit
                end
                container:Show()
            end
        end
    end
end

-- Buttons are styled once when created, so any change replaces the containers. Debounced for sliders and pickers.
-- Sends DOTS_REBUILT afterwards, so a preview can redraw its own dots.
local rebuildPending = false

function FF:RebuildDots()
    if rebuildPending then
        return
    end
    rebuildPending = true
    C_Timer.After(0.25, function()
        rebuildPending = false
        for _, frame in ipairs(Blizzard:GetFrames()) do
            RemoveContainers(frame)
            self:UpdateDots(frame)
        end
        self:SendMessage("DOTS_REBUILT")
    end)
end

function FF:PrintDots()
    self:Print(("Dots (spec %d):"):format(GetSpecID()))
    local any = false
    for _, group in ipairs(GROUP_ORDER) do
        local names = self:GetDotList(group)
        if #names > 0 then
            any = true
            self:Print(("  %s: %s"):format(GROUPS[group], table.concat(names, ", ")))
        end
    end
    if not any then
        self:Print("  none configured (open /ff dots to assign spells)")
    end
end
