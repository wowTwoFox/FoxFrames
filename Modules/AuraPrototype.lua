local _, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")

local Utils = addon.Utils
local Blizzard = addon.Blizzard

-- FINDINGS (12.1.5), from in-game tests of this prototype:
--  * Out of combat everything works: own icons, timers, threshold glow, hiding Blizzard's buffs
--    (AddBlockedAura).
--  * In combat, tainted code cannot list auras (GetUnitAuraInstanceIDs, GetAuraSlots, GetUnitAuras
--    and GetBuffDataByIndex are refused, spell-ID lookups return nothing), so this approach shows
--    nothing, and new auras cannot be blocked either. A private aura "container" anchor did nothing.
--  * The supported route is Blizzard's AuraContainer (CustomAuraContainerTemplate): we declare
--    groups, filters and styling, and the client fills the buttons. The follow-up replaces this module.
-- Experimental, off by default (/ff auraproto on). /ff auraproto reset turns everything off. Draws up to the configured number of buff icons per frame
-- without ever reading aura values: instance IDs, the icon texture, the duration object and the
-- display count are only passed along to widgets. Each step is pcall'd and counted so we can see
-- which calls the client allows from addon code (see /ff auraproto).
local MAX_ICONS_LIMIT = 12
local DEFAULT_MAX_ICONS = 6
local ICON_SIZE = 20
local ICON_SPACING = 2
-- Filters are evaluated by the client, so we never read the aura. Combine with "|", for example:
-- HELPFUL|RAID_IN_COMBAT (buffs Blizzard's raid frames consider worth showing, the default),
-- HELPFUL|RAID (only buffs your spells can apply directly, which drops things like Germination).
local DEFAULT_FILTER = "HELPFUL|RAID_IN_COMBAT"

local STEPS = { "instanceIDs", "auraData", "texture", "duration", "cooldown", "count", "block", "glow" }
local results = {}
for _, step in ipairs(STEPS) do
    results[step] = { ok = 0, failed = 0, lastError = nil }
end

local lastIDCount = nil

local function RunStep(step, fn, ...)
    local ok, a, b = pcall(fn, ...)
    local record = results[step]
    if ok then
        record.ok = record.ok + 1
        return true, a, b
    end
    record.failed = record.failed + 1
    record.lastError = tostring(a)
    return false
end

local function GetProfile()
    local globals = addon.GlobalsDB
    return globals and globals.GetDBProfile and globals:GetDBProfile()
end

local function GetMaxIcons()
    local profile = GetProfile()
    local value = profile and tonumber(profile.auraPrototypeMax)
    if not value then
        return DEFAULT_MAX_ICONS
    end
    return math.max(1, math.min(MAX_ICONS_LIMIT, math.floor(value)))
end

function FF:SetAuraPrototypeMax(value)
    local profile = GetProfile()
    if profile then
        profile.auraPrototypeMax = tonumber(value)
    end
end

local function GetFilter()
    local profile = GetProfile()
    local filter = profile and profile.auraPrototypeFilter
    return type(filter) == "string" and filter ~= "" and filter or DEFAULT_FILTER
end

-- Sorts auras you can apply first, then timed ones before permanent ones.
local function GetSortRule()
    local rules = Enum and Enum.UnitAuraSortRule
    return rules and rules.Expiration or nil
end

function FF:SetAuraPrototypeFilter(filter)
    local profile = GetProfile()
    if profile then
        profile.auraPrototypeFilter = filter ~= "" and filter or nil
    end
end

function FF:IsAuraPrototypeEnabled()
    local profile = GetProfile()
    return profile ~= nil and profile.auraPrototype == true
end

function FF:IsAuraPrototypeHidingBlizzard()
    local profile = GetProfile()
    return profile ~= nil and profile.auraPrototypeHide == true
end

local function ClearBlocked(unit)
    RunStep("block", C_UnitAuras.ClearBlockedAuras, unit)
end

-- Blocking is per aura instance, so every update blocks whatever currently matches the filter.
local function BlockMatching(unit)
    local ok, ids = RunStep("block", C_UnitAuras.GetUnitAuraInstanceIDs, unit, GetFilter(), 40, GetSortRule())
    if not ok or type(ids) ~= "table" then
        return
    end
    for _, id in ipairs(ids) do
        RunStep("block", C_UnitAuras.AddBlockedAura, unit, id)
    end
end

function FF:SetAuraPrototypeHidingBlizzard(hide)
    local profile = GetProfile()
    if not profile then
        return
    end
    profile.auraPrototypeHide = hide and true or nil
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        if unit and not hide then
            ClearBlocked(unit)
        end
        self:UpdateAuraPrototype(frame)
    end
end

-- Experiment: a glow that only appears below a remaining-time threshold. The client evaluates a
-- curve on the aura's duration object and we pass the (secret) result straight to SetAlpha.
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local glowCurve = nil
local glowSeconds = nil

local function GetGlowCurve()
    local profile = GetProfile()
    local seconds = profile and tonumber(profile.auraPrototypeGlow)
    if not seconds or seconds <= 0 then
        return nil
    end
    if glowCurve and glowSeconds == seconds then
        return glowCurve
    end

    local ok, curve = pcall(function()
        local created = C_CurveUtil.CreateCurve()
        if created.SetType and Enum.LuaCurveType and Enum.LuaCurveType.Step then
            created:SetType(Enum.LuaCurveType.Step)
        end
        created:AddPoint(0, 1)
        created:AddPoint(seconds, 0)
        return created
    end)
    if not ok then
        results.glow.failed = results.glow.failed + 1
        results.glow.lastError = "curve: " .. tostring(curve)
        return nil
    end
    glowCurve, glowSeconds = curve, seconds
    return curve
end

function FF:SetAuraPrototypeGlow(seconds)
    local profile = GetProfile()
    if profile then
        seconds = tonumber(seconds)
        profile.auraPrototypeGlow = seconds and seconds > 0 and seconds or nil
    end
    glowCurve = nil
end

local function UpdateGlow(icon, duration)
    if not icon.glow then
        return
    end

    local curve = GetGlowCurve()
    if not curve or not duration then
        icon.glow:SetAlpha(0)
        return
    end

    local ok, err = pcall(function()
        icon.glow:SetAlpha(duration:EvaluateRemainingDuration(curve))
    end)
    local record = results.glow
    if ok then
        record.ok = record.ok + 1
    else
        record.failed = record.failed + 1
        record.lastError = tostring(err)
        icon.glow:SetAlpha(0)
    end
end

local function CreateIcon(container)
    local icon = CreateFrame("Frame", nil, container)
    icon:SetSize(ICON_SIZE, ICON_SIZE)

    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()

    icon.cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    icon.cooldown:SetAllPoints()
    icon.cooldown:SetDrawSwipe(true)
    icon.cooldown:SetHideCountdownNumbers(false)

    local overlay = CreateFrame("Frame", nil, icon)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(icon.cooldown:GetFrameLevel() + 1)
    icon.count = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    icon.count:SetPoint("BOTTOMRIGHT", 2, 0)

    -- The glow frame's alpha is set by the curve; the flash animation only modulates the texture inside it.
    icon.glow = CreateFrame("Frame", nil, icon)
    icon.glow:SetPoint("TOPLEFT", -6, 6)
    icon.glow:SetPoint("BOTTOMRIGHT", 6, -6)
    icon.glow:SetFrameLevel(overlay:GetFrameLevel() + 1)
    icon.glow:SetAlpha(0)
    local glowTexture = icon.glow:CreateTexture(nil, "OVERLAY")
    glowTexture:SetAllPoints()
    glowTexture:SetTexture(GLOW_TEXTURE)
    glowTexture:SetBlendMode("ADD")
    glowTexture:SetVertexColor(1, 0.2, 0.1)
    local flash = glowTexture:CreateAnimationGroup()
    flash:SetLooping("BOUNCE")
    local fade = flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.4)
    flash:Play()

    return icon
end

-- Icons wrap into rows that fit the frame width.
local function LayoutIcons(container, frame)
    local step = ICON_SIZE + ICON_SPACING
    local perRow = math.max(1, math.floor(((frame:GetWidth() or step) - 4) / step))
    for index, icon in ipairs(container.icons) do
        local column = (index - 1) % perRow
        local row = math.floor((index - 1) / perRow)
        icon:ClearAllPoints()
        icon:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", column * step, row * step)
    end
end

local function GetContainer(frame)
    local container = frame._ffAuraContainer
    if not container then
        container = CreateFrame("Frame", nil, frame)
        container:SetSize(1, 1)
        container:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2)
        container.icons = {}
        for index = 1, MAX_ICONS_LIMIT do
            local icon = CreateIcon(container)
            icon:Hide()
            container.icons[index] = icon
        end
        frame._ffAuraContainer = container
    end

    LayoutIcons(container, frame)
    return container
end

local function HideIcons(frame)
    local container = frame and frame._ffAuraContainer
    if not container then
        return
    end
    for _, icon in ipairs(container.icons) do
        icon:Hide()
    end
end

local function FillIcon(icon, unit, auraInstanceID)
    local ok, data = RunStep("auraData", C_UnitAuras.GetAuraDataByAuraInstanceID, unit, auraInstanceID)
    if not ok or not data then
        return false
    end

    -- The texture value stays secret; it is only handed to SetTexture.
    if not RunStep("texture", function() icon.texture:SetTexture(data.icon) end) then
        return false
    end

    local hasDuration, duration = RunStep("duration", C_UnitAuras.GetAuraDuration, unit, auraInstanceID)
    if hasDuration and duration then
        RunStep("cooldown", function() icon.cooldown:SetCooldownFromDurationObject(duration) end)
    else
        icon.cooldown:Clear()
    end
    icon.duration = hasDuration and duration or nil
    UpdateGlow(icon, icon.duration)

    local hasCount, countText = RunStep("count", C_UnitAuras.GetAuraApplicationDisplayCount, unit, auraInstanceID, 2)
    icon.count:SetText(hasCount and countText or "")

    return true
end

function FF:UpdateAuraPrototype(frame)
    if not frame then
        return
    end

    local unit = frame.displayedUnit or frame.unit
    if not self:IsAuraPrototypeEnabled() or not unit then
        HideIcons(frame)
        return
    end

    if self:IsAuraPrototypeHidingBlizzard() then
        BlockMatching(unit)
    end

    local container = GetContainer(frame)
    local hasIDs, ids = RunStep("instanceIDs", C_UnitAuras.GetUnitAuraInstanceIDs, unit, GetFilter(), GetMaxIcons(), GetSortRule())
    if not hasIDs or type(ids) ~= "table" then
        HideIcons(frame)
        return
    end

    local maxIcons = GetMaxIcons()
    lastIDCount = #ids
    for index, icon in ipairs(container.icons) do
        local auraInstanceID = index <= maxIcons and ids[index] or nil
        if auraInstanceID and FillIcon(icon, unit, auraInstanceID) then
            icon:Show()
        else
            icon:Hide()
        end
    end
end

function FF:UpdateAuraPrototypeForUnit(unit)
    for _, frame in ipairs(Blizzard:GetFrames()) do
        if frame.unit == unit or frame.displayedUnit == unit then
            self:UpdateAuraPrototype(frame)
        end
    end
end

function FF:SetAuraPrototypeEnabled(enabled)
    local profile = GetProfile()
    if not profile then
        return false
    end

    profile.auraPrototype = enabled and true or nil
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        if unit and not enabled and self:IsAuraPrototypeHidingBlizzard() then
            ClearBlocked(unit)
        end
        self:UpdateAuraPrototype(frame)
    end
    return true
end

function FF:PrintAuraPrototypeStatus()
    self:Print("Aura prototype: " .. (self:IsAuraPrototypeEnabled() and "on" or "off") .. ", filter " .. GetFilter() .. ", max icons " .. GetMaxIcons() ..
        ", glow below " .. tostring(GetProfile() and GetProfile().auraPrototypeGlow or "off") ..
        ", hide Blizzard buffs " .. (self:IsAuraPrototypeHidingBlizzard() and "on" or "off"))
    self:Print("  instance IDs returned by last query: " .. tostring(lastIDCount))
    for _, step in ipairs(STEPS) do
        local record = results[step]
        local message = ("  %s: %d ok, %d failed"):format(step, record.ok, record.failed)
        if record.lastError then
            message = message .. " (last error: " .. record.lastError .. ")"
        end
        self:Print(message)
    end
end

-- Prints what the client reports for each aura matching the current filter on the first frame.
-- Values are only printed when they are not secret.
function FF:DumpAuraPrototype()
    local frame = Blizzard:GetFrames()[1]
    local unit = frame and (frame.displayedUnit or frame.unit)
    if not unit then
        self:Print("No frame found")
        return
    end

    local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, GetFilter(), 40, GetSortRule())
    if not ok or type(ids) ~= "table" then
        self:Print("Query failed: " .. tostring(ids))
        return
    end

    self:Print(("Unit %s, filter %s, %d auras"):format(tostring(unit), GetFilter(), #ids))
    for _, id in ipairs(ids) do
        local gotData, data = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
        if not gotData or not data then
            self:Print("  " .. tostring(id) .. ": no data")
        else
            local secret = issecretvalue and issecretvalue(data.spellId)
            if secret then
                self:Print("  " .. tostring(id) .. ": secret")
            else
                local filtered = {}
                for _, extra in ipairs({ "PLAYER", "RAID", "RAID_IN_COMBAT", "RAID_PLAYER_DISPELLABLE", "EXTERNAL_DEFENSIVE" }) do
                    local queried, isOut = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, id, "HELPFUL|" .. extra)
                    filtered[#filtered + 1] = extra .. "=" .. (queried and (isOut and "no" or "yes") or "invalid")
                end
                filtered[#filtered + 1] = "canApply=" .. tostring(data.canApplyAura)
                self:Print(("  %s: %s (spell %s) source=%s fromPlayer=%s %s"):format(
                    tostring(id), tostring(data.name), tostring(data.spellId), tostring(data.sourceUnit),
                    tostring(data.isFromPlayerOrPlayerPet), table.concat(filtered, " ")))
            end
        end
    end
end

local function DescribeObject(object)
    local ok, text = pcall(function()
        local forbidden = object.IsForbidden and object:IsForbidden()
        local name = object.GetName and object:GetName()
        local width, height
        if object.GetSize then
            width, height = object:GetSize()
        end
        local shown = object.IsShown and object:IsShown()
        local protected = object.IsProtected and object:IsProtected()
        return ("%s name=%s size=%sx%s shown=%s protected=%s forbidden=%s"):format(
            tostring(object.GetObjectType and object:GetObjectType()), tostring(name),
            tostring(width), tostring(height), tostring(shown), tostring(protected), tostring(forbidden))
    end)
    return ok and text or ("error: " .. tostring(text))
end

-- Lists the children, regions and non-standard fields of the first frame, to see which parts
-- (such as Blizzard's private aura container) are reachable from addon code.
function FF:DumpAuraFrames()
    local frame = Blizzard:GetFrames()[1]
    if not frame then
        self:Print("No frame found")
        return
    end

    self:Print("Frame: " .. DescribeObject(frame))
    local ok, children = pcall(function() return { frame:GetChildren() } end)
    if ok then
        for index, child in ipairs(children) do
            self:Print(("  child %d: %s"):format(index, DescribeObject(child)))
            local grandOk, grandchildren = pcall(function() return { child:GetChildren() } end)
            if grandOk then
                for grandIndex, grandchild in ipairs(grandchildren) do
                    self:Print(("    child %d.%d: %s"):format(index, grandIndex, DescribeObject(grandchild)))
                end
            end
        end
    else
        self:Print("  GetChildren failed: " .. tostring(children))
    end

    local fields = {}
    for key, value in pairs(frame) do
        if type(key) == "string" and type(value) == "table" and key:lower():find("aura") then
            fields[#fields + 1] = key
        end
    end
    table.sort(fields)
    self:Print("Aura-related fields: " .. (#fields > 0 and table.concat(fields, ", ") or "none"))
end

local function Safe(value)
    if issecretvalue and issecretvalue(value) then
        return "<secret>"
    end
    return tostring(value)
end

local function Probe(label, fn, ...)
    local function Pack(...)
        return { n = select("#", ...), ... }
    end
    local packed = Pack(pcall(fn, ...))
    local parts = {}
    for index = 2, packed.n do
        local value = packed[index]
        if type(value) == "table" then
            parts[#parts + 1] = "table(" .. (pcall(function() return #value end) and Safe(#value) or "?") .. ")"
        else
            parts[#parts + 1] = Safe(value)
        end
    end
    FF:Print(("  %s: %s %s"):format(label, packed[1] and "ok" or "ERROR", packed[1] and table.concat(parts, ", ") or Safe(packed[2])))
end

-- Run this during combat: prints which aura APIs still answer tainted addon code and the restriction state.
function FF:ProbeAuraAccess()
    self:Print("Aura access probe, in combat: " .. tostring(InCombatLockdown()))
    if C_Secrets then
        Probe("ShouldAurasBeSecret", C_Secrets.ShouldAurasBeSecret)
        Probe("HasSecretRestrictions", C_Secrets.HasSecretRestrictions)
        for _, spellID in ipairs({ 774, 155777 }) do
            Probe("GetSpellAuraSecrecy " .. spellID, C_Secrets.GetSpellAuraSecrecy, spellID)
        end
    end
    if C_RestrictedActions then
        Probe("GetAddOnRestrictionState", C_RestrictedActions.GetAddOnRestrictionState)
    end

    for _, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        if unit then
            self:Print("Unit " .. Safe(unit))
            Probe("GetUnitAuraInstanceIDs", C_UnitAuras.GetUnitAuraInstanceIDs, unit, GetFilter(), 10, GetSortRule())
            Probe("GetAuraSlots", C_UnitAuras.GetAuraSlots, unit, "HELPFUL")
            Probe("GetUnitAuras", C_UnitAuras.GetUnitAuras, unit, GetFilter(), 10, GetSortRule())
            Probe("GetUnitAuraBySpellID 774", C_UnitAuras.GetUnitAuraBySpellID, unit, 774)
            Probe("GetUnitAuraBySpellID 155777", C_UnitAuras.GetUnitAuraBySpellID, unit, 155777)
            Probe("GetBuffDataByIndex 1", C_UnitAuras.GetBuffDataByIndex, unit, 1)
        end
    end
    Probe("GetPlayerAuraBySpellID 774", C_UnitAuras.GetPlayerAuraBySpellID, 774)
    Probe("GetHiddenGroupBuffs", C_UnitAuras.GetHiddenGroupBuffs)
end

-- Experiment: asks Blizzard's private aura system to draw buffs for us in "container" mode. The container
-- reads its settings from attributes on the parent frame, which are copied from the real unit frame
-- (the ones Blizzard sets), so only the size and a few counts are overridden. The client draws the icons,
-- so combat restrictions on aura data should not matter.
local CONTAINER_ATTRIBUTES = {
    "max-buffs", "max-debuffs", "max-dispel-debuffs", "aura-organization-type", "always-hide-duration",
    "set-aura-size-to-icon-size", "display-larger-role-specific-debuffs", "dispel-indicator-overlay-type",
    "dispel-indicator-overlay-animation", "dispel-indicator-animated-border", "show-big-defensive",
    "big-defensive-size", "power-bar-used-height", "group-type", "display-only-dispellable-debuffs",
    "ignore-buffs", "ignore-debuffs", "ignore-dispel-debuffs", "dispel-indicator-option", "debuff-size",
    "buff-size", "debuff-border-scale", "buff-border-scale",
}
local containerAnchors = {}

local function RemoveContainers()
    for _, anchorID in ipairs(containerAnchors) do
        pcall(C_UnitAuras.RemovePrivateAuraAnchor, anchorID)
    end
    containerAnchors = {}
end

function FF:TestPrivateAuraContainer(enable)
    RemoveContainers()
    if not enable then
        for _, frame in ipairs(Blizzard:GetFrames()) do
            if frame._ffPrivateHost then
                frame._ffPrivateHost:Hide()
            end
        end
        self:Print("Private aura containers removed")
        return
    end

    for index, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        if unit then
            local host = frame._ffPrivateHost
            if not host then
                host = CreateFrame("Frame", nil, frame)
                frame._ffPrivateHost = host
            end
            host:Show()
            host:ClearAllPoints()
            host:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 4)
            host:SetSize(frame:GetWidth(), frame:GetHeight())

            local copied = {}
            for _, attribute in ipairs(CONTAINER_ATTRIBUTES) do
                local value = frame:GetAttribute(attribute)
                host:SetAttribute(attribute, value)
                copied[#copied + 1] = attribute .. "=" .. Safe(value)
            end
            host:SetAttribute("max-buffs", 6)
            host:SetAttribute("max-debuffs", 0)
            host:SetAttribute("max-dispel-debuffs", 0)
            host:SetAttribute("show-big-defensive", false)
            host:SetAttribute("buff-size", 24)

            if index == 1 then
                self:Print("Attributes copied from the unit frame: " .. table.concat(copied, ", "))
            end

            local ok, anchorID = pcall(C_UnitAuras.AddPrivateAuraAnchor, {
                unitToken = unit,
                auraIndex = 1,
                parent = host,
                isContainer = true,
                showCooldownFrame = true,
                showCooldownEdge = true,
                showCountdownNumbers = true,
                showDispelIcon = false,
            })
            if ok and anchorID then
                containerAnchors[#containerAnchors + 1] = anchorID
            end
            self:Print(("  %s: %s %s"):format(Safe(unit), ok and "ok" or "ERROR", Safe(anchorID)))
        end
    end
end

-- Turns every experiment off, clears the block lists and removes containers.
function FF:ResetAuraPrototype()
    local profile = GetProfile()
    if profile then
        profile.auraPrototype = nil
        profile.auraPrototypeHide = nil
        profile.auraPrototypeGlow = nil
        profile.auraPrototypeFilter = nil
        profile.auraPrototypeMax = nil
    end
    glowCurve = nil

    self:TestPrivateAuraContainer(false)
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local unit = frame.displayedUnit or frame.unit
        if unit then
            pcall(C_UnitAuras.ClearBlockedAuras, unit)
        end
        HideIcons(frame)
    end
    self:Print("Aura prototype reset: everything off. /reload to be safe.")
end

-- Experiment: asks the client to block (hide from the default UI) every aura matching the current
-- filter on the first frame's unit, or clears the block list for it.
function FF:BlockAuraPrototype(block)
    local frame = Blizzard:GetFrames()[1]
    local unit = frame and (frame.displayedUnit or frame.unit)
    if not unit then
        self:Print("No frame found")
        return
    end

    if not block then
        local ok, err = pcall(C_UnitAuras.ClearBlockedAuras, unit)
        self:Print(ok and ("Cleared blocked auras on " .. tostring(unit)) or ("ClearBlockedAuras failed: " .. tostring(err)))
        return
    end

    local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, GetFilter(), 40, GetSortRule())
    if not ok or type(ids) ~= "table" then
        self:Print("Query failed: " .. tostring(ids))
        return
    end

    local blocked, failed = 0, 0
    for _, id in ipairs(ids) do
        if pcall(C_UnitAuras.AddBlockedAura, unit, id) then
            blocked = blocked + 1
        else
            failed = failed + 1
        end
    end
    self:Print(("Blocked %d auras on %s (%d failed)"):format(blocked, tostring(unit), failed))
end

-- The curve is only evaluated when called, so shown icons are re-evaluated a few times per second.
local GLOW_REFRESH_INTERVAL = 0.2
local glowElapsed = 0
local glowTicker = CreateFrame("Frame")
glowTicker:SetScript("OnUpdate", function(_, elapsed)
    glowElapsed = glowElapsed + elapsed
    if glowElapsed < GLOW_REFRESH_INTERVAL then
        return
    end
    glowElapsed = 0

    if not FF:IsAuraPrototypeEnabled() or not GetGlowCurve() then
        return
    end
    for _, frame in ipairs(Blizzard:GetFrames()) do
        local container = frame._ffAuraContainer
        if container then
            for _, icon in ipairs(container.icons) do
                if icon:IsShown() and icon.duration then
                    UpdateGlow(icon, icon.duration)
                end
            end
        end
    end
end)

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:SetScript("OnEvent", function(_, _, unit)
    if not FF:IsAuraPrototypeEnabled() or type(unit) ~= "string" then
        return
    end

    local ok, err = pcall(FF.UpdateAuraPrototypeForUnit, FF, unit)
    if not ok then
        Utils:Log("ERROR: aura prototype update failed:", err)
    end
end)
