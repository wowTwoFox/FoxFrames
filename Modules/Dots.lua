local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local Blizzard = addon.Blizzard
local DB = addon.DB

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

-- Flashing is per buff and on by default; only buffs explicitly turned off are stored.
function FF:GetDotFlash(name)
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

function FF:SetDotColor(name, r, g, b)
    local spec = GetSpecData(true)
    if spec then
        spec.colors = spec.colors or {}
        spec.colors[name] = { r = r, g = g, b = b }
        self:RebuildDots()
    end
end

-- Clears the current specialization's buffs and colors, and restores every group's style, size and placement.
function FF:ResetDots()
    local data = GetData()
    if data then
        if type(data.specs) == "table" then
            data.specs[GetSpecID()] = nil
        end
        DB:ResetDotSettings()
        self:RebuildDots()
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

-- Blizzard plays pandemic animations only while the aura is in its final stretch (the last 30% of its duration),
-- so the remaining time is never read here and this works in combat.
local flashLogged = 0

-- When the dot flash debug lines print (debug logging must also be on): always, only in combat, or never.
local LOG_MODES = { always = true, combat = true, never = true }

function FF:GetDotLogMode()
    local globals = addon.GlobalsDB
    local profile = globals and globals.GetDBProfile and globals:GetDBProfile()
    local mode = profile and profile.dotLogMode
    return LOG_MODES[mode] and mode or "combat"
end

function FF:SetDotLogMode(mode)
    local globals = addon.GlobalsDB
    local profile = globals and globals.GetDBProfile and globals:GetDBProfile()
    if profile and LOG_MODES[mode] then
        profile.dotLogMode = mode
        return true
    end
    return false
end

local function ShouldLogDots()
    if not addon.Utils:IsDebugEnabled() then
        return false
    end
    local mode = FF:GetDotLogMode()
    return mode == "always" or (mode == "combat" and InCombatLockdown())
end

-- Debug mode only: every few seconds, logs which aura timing values are readable (not secret), and whether
-- the player is in combat, to see if a self-driven pulse could work there.
local function Describe(value)
    if issecretvalue and issecretvalue(value) then
        return "<secret>"
    end
    return tostring(value)
end

local function LogAuraTimings()
    local C = C_UnitAuras
    local combat = InCombatLockdown()
    local okIDs, ids = pcall(C.GetUnitAuraInstanceIDs, "player", "HELPFUL")
    if not okIDs or type(ids) ~= "table" then
        addon.Utils:Log("Dot flash: timings", "combat", combat, "aura list unreadable", Describe(ids))
        return
    end
    addon.Utils:Log("Dot flash: timings", "combat", combat, "auras", #ids)
    for _, id in ipairs(ids) do
        local okData, data = pcall(C.GetAuraDataByAuraInstanceID, "player", id)
        if not okData or type(data) ~= "table" then
            addon.Utils:Log("Dot flash: aura", "data unreadable", Describe(data))
        else
            local remaining = C.GetAuraDurationRemaining and select(2, pcall(C.GetAuraDurationRemaining, "player", id))
            local percent = C.GetAuraDurationRemainingPercent
                and select(2, pcall(C.GetAuraDurationRemainingPercent, "player", id))
            addon.Utils:Log("Dot flash: aura", Describe(data.name), Describe(data.spellId),
                "duration", Describe(data.duration), "expires", Describe(data.expirationTime),
                "remaining", Describe(remaining), "percent", Describe(percent))
        end
    end
end

local timingTicker

local function AddExpiryFlash(button)
    local debug = ShouldLogDots() and flashLogged < 3
    local steps = {}
    local function Step(name, fn, ...)
        local ok, result = pcall(fn, ...)
        steps[#steps + 1] = name .. "=" .. (ok and "ok" or ("ERR " .. tostring(result)))
        if not ok then
            error(name .. ": " .. tostring(result), 0)
        end
        return result
    end

    local done, err = pcall(function()
        local flash = Step("CreateAnimationGroup", button.CreateAnimationGroup, button)
        flash:SetLooping("BOUNCE")
        local fade = Step("CreateAnimation", flash.CreateAnimation, flash, "Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        fade:SetDuration(0.5)
        fade:SetSmoothing("IN_OUT")
        Step("AddPandemicActiveAnimation", button.AddPandemicActiveAnimation, button, flash)
        if debug then
            flash:SetScript("OnPlay", function() addon.Utils:Log("Dot flash: OnPlay") end)
            flash:SetScript("OnStop", function() addon.Utils:Log("Dot flash: OnStop") end)
        end
    end)

    if not timingTicker then
        timingTicker = C_Timer.NewTicker(4, function()
            if ShouldLogDots() then
                pcall(LogAuraTimings)
            end
        end)
    end
    if debug then
        flashLogged = flashLogged + 1
        local version, build, _, interface = GetBuildInfo()
        addon.Utils:Log("Dot flash: setup", done, tostring(err), table.concat(steps, ", "),
            "client", version, build, interface, "project", WOW_PROJECT_ID,
            "button", button:GetObjectType(), "methods",
            type(button.AddPandemicActiveAnimation), type(button.AddPandemicRegion))
    end
    if not done then
        error(err, 0)
    end
end

local FLAT = "Interface\\Buttons\\WHITE8X8"

local function AddLayer(button, layer, grow, r, g, b, a)
    local texture = button:CreateTexture(nil, layer, nil, grow > 0 and 0 or 1)
    texture:SetPoint("TOPLEFT", -grow, grow)
    texture:SetPoint("BOTTOMRIGHT", grow, -grow)
    texture:SetTexture(FLAT)
    texture:SetVertexColor(r, g, b, a)
    return texture
end

local function StyleButton(button, size, isIcon, flashes, r, g, b)
    button:SetSize(size, size)
    if flashes then
        local ok, err = pcall(AddExpiryFlash, button)
        if not ok and ShouldLogDots() then
            local version, build, _, interface = GetBuildInfo()
            addon.Utils:Log("Dot flash: setup FAILED", tostring(err), version, build, interface, WOW_PROJECT_ID)
        end
    end
    if isIcon then
        local texture = AddLayer(button, "OVERLAY", 0, 1, 1, 1, 1)
        button:SetIcon(texture)
        return
    end
    local indicator = addon.DotIndicator:Create(button, size)
    addon.DotIndicator:SetColor(indicator, r, g, b)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetAlpha(0)
    button:SetIcon(icon)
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
    local isIcon = DB:GetDotStyle(group) == DB.DOT_STYLES.ICON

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
        local flashes = FF:GetDotFlash(name)
        local groupAdded = spellID and pcall(container.AddAuraGroup, container, "dot" .. order, "HELPFUL", {
            maxFrameCount = 1,
            candidateFilters = { includeSpellIDs = { [spellID] = true } },
            initializeFrame = function(button)
                pcall(StyleButton, button, size, isIcon, flashes, r, g, b)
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
