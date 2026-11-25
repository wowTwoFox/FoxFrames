local addonName, addon = ...

local FF = FoxFrames
local Utils = addon.Utils
local DB = addon.DB
local GlobalsDB = addon.GlobalsDB
local Blizzard = addon.Blizzard
local RAID_STYLE_PARTY_FRAMES_DIALOG = "FOX_RAID_STYLE_PARTY_FRAMES"

function FF:GetRaidStylePartyFramesPromptSettings()
    if self:IsEnabled() and GlobalsDB.db then
        return GlobalsDB.db.global
    end
end

local function MaybePromptForRaidStylePartyFrames()
    if FF._raidStylePartyFramesPromptChecked then return end
    -- If both addons are enabled, FoxAuras owns the dialog and syncs the saved dismissal.
    if FoxAuras and FoxAuras.MaybePromptForRaidStylePartyFrames and FoxAuras:IsEnabled() then return end

    local settings = FF:GetRaidStylePartyFramesPromptSettings()
    if not settings then return end
    FF._raidStylePartyFramesPromptChecked = true
    if settings.skipRaidStylePartyFramesPrompt
        or not (EditModeManagerFrame and type(EditModeManagerFrame.UseRaidStylePartyFrames) == "function")
        or EditModeManagerFrame:UseRaidStylePartyFrames() ~= false
        or _G.FoxRaidStylePartyFramesPromptShown then
        return
    end

    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then
        FF:Print("Enable Use Raid-Style Party Frames in Edit Mode for FoxFrames party customizations.")
        return
    end

    StaticPopupDialogs[RAID_STYLE_PARTY_FRAMES_DIALOG] = {
        text = "FoxFrames needs raid-style party frames to customize frames in a party.\n\n"
            .. "In Edit Mode, select Party Frames, check \"Use Raid-Style Party Frames\", and save the layout.",
        button1 = "Open Edit Mode",
        button2 = "Not Now",
        button3 = "Don't Ask Again",
        OnAccept = function() BlizzardSettings:OpenRaidStylePartyFramesSetup() end,
        OnAlt = function() settings.skipRaidStylePartyFramesPrompt = true end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

    if StaticPopup_Show(RAID_STYLE_PARTY_FRAMES_DIALOG) then
        _G.FoxRaidStylePartyFramesPromptShown = true
    else
        FF._raidStylePartyFramesPromptChecked = false
        FF:Print("The raid-frame setup prompt could not be shown. Enable Use Raid-Style Party Frames in Edit Mode for party customizations.")
    end
end

-- PartyFrame layout updates can end up triggering Blizzard's GridLayout/Layouts while
-- some values are "secret" (e.g. during combat / edit mode) which then throws inside
-- Blizzard_SharedXML. Keep event-driven updates debounced and only run when it's safe.
local partyLayoutScheduled = false
local partyLayoutDirty = false
local partyLayoutInProgress = false
local lastPartyLayoutReason = nil
local partyFrameVisibilityScheduled = false

local function GetPartyLayoutSnapshot()
    local snapshot = {
        memberCount = 0,
    }

    if PartyFrame and PartyFrame.GetPoint then
        local ok, point, relativeTo, relativePoint, x, y = pcall(PartyFrame.GetPoint, PartyFrame, 1)
        if ok then
            snapshot.partyPoint = point
            snapshot.partyRelativeTo = relativeTo
            snapshot.partyRelativePoint = relativePoint
            snapshot.partyX = x
            snapshot.partyY = y
        end
        local okBounds, left, bottom = pcall(function()
            return PartyFrame:GetLeft(), PartyFrame:GetBottom()
        end)
        if okBounds then
            snapshot.partyLeft = left
            snapshot.partyBottom = bottom
        end
        local okPoints, numPoints = pcall(PartyFrame.GetNumPoints, PartyFrame)
        snapshot.partyNumPoints = okPoints and numPoints or nil
    end

    if CompactPartyFrame then
        local ok, point, relativeTo, relativePoint, x, y = pcall(CompactPartyFrame.GetPoint, CompactPartyFrame, 1)
        if ok then
        snapshot.compactPoint = point
        snapshot.compactRelativeTo = relativeTo
        snapshot.compactRelativePoint = relativePoint
        snapshot.compactX = x
        snapshot.compactY = y
        end
        local okBounds, left, bottom, width, height = pcall(function()
        return CompactPartyFrame:GetLeft(), CompactPartyFrame:GetBottom(),
            CompactPartyFrame:GetWidth(), CompactPartyFrame:GetHeight()
        end)
        if okBounds then
        snapshot.compactLeft = left
        snapshot.compactBottom = bottom
        snapshot.compactWidth = width
        snapshot.compactHeight = height
        end
    end

    local frames = Blizzard and Blizzard:GetFrames() or {}
    snapshot.memberCount = #frames
    if frames[1] and frames[1].GetPoint then
        local first = frames[1]
        local ok, point, relativeTo, relativePoint, x, y = pcall(first.GetPoint, first, 1)
        if ok then
            snapshot.memberPoint = point
            snapshot.memberRelativeTo = relativeTo
            snapshot.memberRelativePoint = relativePoint
            snapshot.memberX = x
            snapshot.memberY = y
        end
        local okBounds, left, bottom, width, height = pcall(function()
            return first:GetLeft(), first:GetBottom(), first:GetWidth(), first:GetHeight()
        end)
        if okBounds then
            snapshot.memberLeft = left
            snapshot.memberBottom = bottom
            snapshot.memberWidth = width
            snapshot.memberHeight = height
        end
        local okPoints, numPoints = pcall(first.GetNumPoints, first)
        snapshot.memberNumPoints = okPoints and numPoints or nil
    end

    return snapshot
end

local function SafeUpdatePartyFrameLayout()
    if partyLayoutInProgress then
        return
    end

    if not partyLayoutDirty then
        return
    end

    if not PartyFrame or type(PartyFrame.UpdateSpacingAndLayout) ~= "function" then
        partyLayoutDirty = false
        return
    end

    -- Don't try to force layout in restricted states.
    local inCombat = InCombatLockdown and InCombatLockdown() or false
    local editMode = BlizzardSettings:IsEditModeActive()
    if inCombat or editMode then
        Utils:Log("PartyFrame layout update deferred", {
            reason = lastPartyLayoutReason,
            inCombat = inCombat,
            editMode = editMode,
        })
        return
    end

    partyLayoutDirty = false
    partyLayoutInProgress = true
    Utils:Log("Applying PartyFrame layout update", {
        reason = lastPartyLayoutReason,
        inCombat = inCombat,
        editMode = editMode,
    })

    local ok, err = pcall(function()
        if securecallfunction then
            securecallfunction(PartyFrame.UpdateSpacingAndLayout, PartyFrame)
        else
            PartyFrame:UpdateSpacingAndLayout()
        end
    end)

    partyLayoutInProgress = false

    if not ok and Utils and Utils.Log then
        Utils:Log("FoxFrames: PartyFrame layout update failed", {
            reason = lastPartyLayoutReason,
            error = err,
            inCombat = inCombat,
            editMode = editMode,
        })
    else
        Utils:Log("PartyFrame layout update applied", {
            reason = lastPartyLayoutReason,
            inCombat = inCombat,
            editMode = editMode,
        })
    end
end

local function RequestPartyFrameLayoutUpdate(reason)
    lastPartyLayoutReason = reason or lastPartyLayoutReason
    partyLayoutDirty = true
    Utils:Log("PartyFrame layout update requested", {
        reason = lastPartyLayoutReason,
        inCombat = InCombatLockdown and InCombatLockdown() or false,
        editMode = BlizzardSettings:IsEditModeActive(),
        alreadyScheduled = partyLayoutScheduled,
    })

    if partyLayoutScheduled then
        return
    end

    partyLayoutScheduled = true

    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            partyLayoutScheduled = false
            SafeUpdatePartyFrameLayout()
        end)
    else
        partyLayoutScheduled = false
        SafeUpdatePartyFrameLayout()
    end
end

local function ReassertPlayerFrameVisibility(_, unit)
    if unit and unit ~= "player" then
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        return
    end

    if FF and FF.ShowPlayerFrameIfNeeded then
        FF:ShowPlayerFrameIfNeeded()
    end
end

local function SchedulePartyFrameVisibility()
    if partyFrameVisibilityScheduled then
        return
    end
    partyFrameVisibilityScheduled = true
    C_Timer.After(0.1, function()
        partyFrameVisibilityScheduled = false
        FF:ShowPartyFrameIfNeeded()
    end)
end

local function RestorePartyFramePreview()
    if not Blizzard:InSoloMode() or (InCombatLockdown and InCombatLockdown()) then
        return
    end
    if CompactPartyFrame and CompactPartyFrame.UpdateVisibility then
        -- Recompute Blizzard's preview even if Show In Solo already showed the compact frame.
        CompactPartyFrame:UpdateVisibility()
    end
end

-- Update role icons on all frames
local function GroupChangeEvent(event, ...)
    SchedulePartyFrameVisibility()
    ReassertPlayerFrameVisibility()

    if not FF:InAllowedGroup() then
        return
    end

    FF:RequestFrameRefresh(event)
end

local function GetProfileNameFromLayout(layout)
    if type(layout) ~= "table" then
        return nil
    end

    if type(layout.layoutName) ~= "string" then
        return nil
    end

    return "Layout: " .. layout.layoutName
end

function FF:ADDON_ACTION_BLOCKED(event, blockedAddon, blockedFunction)
    Utils:LogBlockedAddon(event, blockedAddon, blockedFunction)
end

function FF:ADDON_ACTION_FORBIDDEN(event, blockedAddon, blockedFunction)
    Utils:LogBlockedAddon(event, blockedAddon, blockedFunction)
end

function FF:UNIT_MODEL_CHANGED(event, ...)
    local unitAffectingCombat = _G.UnitAffectingCombat
    local unit = select(1, ...)
    if type(unit) ~= "string" or not (unit == "player" or unit:match("^party%d+$")) then
        return
    end

    -- This fixes an issue with the party frames being offset
    -- Caused by the frames being laid-out when the anchor points are set to TOPLEFT
    -- We fix it by re-applying the layout after the anchor points are correctly set
    Utils:Log("UNIT_MODEL_CHANGED", {
        unit = unit,
        inCombat = InCombatLockdown and InCombatLockdown() or false,
        unitAffectingCombat = unitAffectingCombat and unitAffectingCombat("player") or false,
        layout = GetPartyLayoutSnapshot(),
    })
    RequestPartyFrameLayoutUpdate("UNIT_MODEL_CHANGED")
    ReassertPlayerFrameVisibility()
end

-- Hooks a global function (target is a string) or an object method, and logs when it can't be hooked.
local function SafeHook(target, method, handler)
    if type(target) == "string" then
        if type(_G[target]) ~= "function" then
            Utils:Log("Hook skipped, function missing", target)
            return false
        end
        hooksecurefunc(target, handler)
        return true
    end

    if type(target) ~= "table" or type(target[method]) ~= "function" then
        Utils:Log("Hook skipped, method missing", tostring(method))
        return false
    end
    hooksecurefunc(target, method, handler)
    return true
end

function FF:OnInitialize()
    -- Register as early as possible so we catch blocks that happen during initialization.
    self:RegisterEvent("ADDON_ACTION_BLOCKED")
    self:RegisterEvent("ADDON_ACTION_FORBIDDEN")

    -- Load GlobalsDB first so the saved debug flag is available for startup logging.
    GlobalsDB:InitializeDB()

    -- Then load the main DB with its normal/default profile selection.
    DB:InitializeDB()
    self:SetAllowAnyAnchoring()

    self.DEFAULT_SETTINGS = DB.DEFAULT_SETTINGS

    -- Register Custom Textures with LSM if available

    -- Register slash commands
    self:RegisterChatCommand("ff", "SlashCommand")
    self:RegisterChatCommand("foxframes", "SlashCommand")

    local issues = self:GetCompatibilityIssues()
    if #issues > 0 then
        self:Print("Some Blizzard frames or APIs are missing in this client (" .. table.concat(issues, ", ") .. "). Some features may not work. Use /ff status for details.")
    end

    SafeHook(CompactPartyFrame, "UpdateVisibility", function()
        FF:ShowPartyFrameIfNeeded()
    end)

    SafeHook(PartyFrame, "SetPoint", function(frame, ...)
        local inCombat = InCombatLockdown and InCombatLockdown() or false
        local unitAffectingCombat = _G.UnitAffectingCombat
        local stack
        if debugstack then
            stack = debugstack(2, 12, 20)
        end
        Utils:Log("PartyFrame:SetPoint", {
            frame = frame,
            arguments = { n = select("#", ...), ... },
            alwaysUseTopLeftAnchor = frame and frame.alwaysUseTopLeftAnchor,
            inCombat = inCombat,
            unitAffectingCombat = unitAffectingCombat and unitAffectingCombat("player") or false,
            editMode = BlizzardSettings:IsEditModeActive(),
            stack = stack,
        })

        -- This is needed to re-align the player frames
        RequestPartyFrameLayoutUpdate("PartyFrame:SetPoint")
    end)

    for _, method in ipairs({ "SetSize", "SetShown", "Hide", "Show" }) do
        SafeHook(PartyFrame, method, function(...)
            local stack
            if debugstack then
                stack = debugstack(3, 10, 20)
            end
            Utils:Log("PartyFrame layout method", {
                method = method,
                arguments = { n = select("#", ...), ... },
                inCombat = InCombatLockdown and InCombatLockdown() or false,
                stack = stack,
            })
        end)
    end

    SafeHook(PartyFrame, "UpdatePaddingAndLayout", function()
        if partyLayoutInProgress then
            return
        end

        RequestPartyFrameLayoutUpdate("PartyFrame:UpdatePaddingAndLayout")
        SafeUpdatePartyFrameLayout()
    end)

    SafeHook(PartyFrame, "UpdateSpacingAndLayout", function(frame, ...)
        local stack
        if debugstack then
            stack = debugstack(2, 12, 20)
        end
        Utils:Log("PartyFrame:UpdateSpacingAndLayout", {
            frame = frame,
            arguments = { n = select("#", ...), ... },
            foxFramesCallInProgress = partyLayoutInProgress,
            inCombat = InCombatLockdown and InCombatLockdown() or false,
            editMode = BlizzardSettings:IsEditModeActive(),
            stack = stack,
            layout = GetPartyLayoutSnapshot(),
        })
    end)

    local function LogFrameLayoutMethod(method, frame, ...)
        local stack
        if debugstack then
            stack = debugstack(3, 10, 20)
        end
        Utils:Log("Compact frame layout method", {
            method = method,
            frame = frame,
            arguments = { n = select("#", ...), ... },
            inCombat = InCombatLockdown and InCombatLockdown() or false,
            stack = stack,
        })
    end

    for _, method in ipairs({ "ClearAllPoints", "SetPoint", "SetSize" }) do
        SafeHook(CompactPartyFrame, method, function(...)
            LogFrameLayoutMethod(method, CompactPartyFrame, ...)
        end)
    end

    local frames = Blizzard:GetFrames()
    local firstMember = frames[1]
    if firstMember then
        for _, method in ipairs({ "ClearAllPoints", "SetPoint", "SetSize" }) do
            SafeHook(firstMember, method, function(...)
                LogFrameLayoutMethod(method, firstMember, ...)
            end)
        end
    end

    if PlayerFrame and PlayerFrame.HookScript then
        PlayerFrame:HookScript("OnShow", function()
            FF:ShowPlayerFrameIfNeeded()
        end)
    end

    -- Setup options
    self:SetupOptions()
    addon:SetupQuickbar()
end

function FF:OnEnable()
    -- Register events for role changes
    self:RegisterEvent("GROUP_ROSTER_UPDATE", GroupChangeEvent)
    self:RegisterEvent("PARTY_LEADER_CHANGED", GroupChangeEvent)
    self:RegisterEvent("PLAYER_ROLES_ASSIGNED", GroupChangeEvent)
    self:RegisterEvent("COMPACT_UNIT_FRAME_PROFILES_LOADED", GroupChangeEvent)
    self:RegisterEvent("PLAYER_ENTERING_WORLD", function(...)
        GroupChangeEvent(...)
        if not self._raidStylePartyFramesPromptChecked then
            C_Timer.After(1, MaybePromptForRaidStylePartyFrames)
        end
    end)
    self:RegisterEvent("UNIT_MODEL_CHANGED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    -- PLAYER_REGEN_DISABLED previously used by Targetted Spells / Incoming Casts.
    self:RegisterEvent("PLAYER_TARGET_CHANGED", ReassertPlayerFrameVisibility)
    self:RegisterEvent("PLAYER_FOCUS_CHANGED", ReassertPlayerFrameVisibility)
    self:RegisterEvent("UNIT_ENTERED_VEHICLE", ReassertPlayerFrameVisibility)
    self:RegisterEvent("UNIT_EXITED_VEHICLE", ReassertPlayerFrameVisibility)

    -- Switch DB profiles based on the active Edit Mode layout.
    self:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    if EventRegistry then
        EventRegistry:RegisterCallback("EditMode.Enter", RestorePartyFramePreview, self)
        EventRegistry:RegisterCallback("EditMode.Exit", SchedulePartyFrameVisibility, self)
    end

    SafeHook("CompactUnitFrame_UpdateRoleIcon", nil, function(frame)
        self:UpdateRoleIcon(frame)
    end)

    -- The active Edit Mode layout can still be stale during OnInitialize().
    -- Apply the layout-based profile here (PLAYER_LOGIN timing) so the correct
    -- layout/profile is selected on load even if EDIT_MODE_LAYOUTS_UPDATED fired
    -- before we registered for it.
    self:EDIT_MODE_LAYOUTS_UPDATED()
    self:RequestFrameRefresh("PLAYER_LOGIN", true)
end

function FF:EDIT_MODE_LAYOUTS_UPDATED()
    if SettingsPanel and SettingsPanel:IsShown() then
        addon.SettingsCommon:RefreshSettingsLayout()
    end

    local layout = Blizzard:GetCurrentEditModeLayout()
    local profileName = GetProfileNameFromLayout(layout)
    if not profileName then
        Utils:Log("Could not determine profile name from layout, skipping profile switch", {
            layout = layout,
        })
        return
    end

    DB:SetProfile(profileName)
    self:RequestFrameRefresh("EDIT_MODE_LAYOUTS_UPDATED", true)
end

function FF:PLAYER_REGEN_ENABLED()
    -- If we skipped a layout update during combat, retry once combat drops.
    if partyLayoutDirty then
        RequestPartyFrameLayoutUpdate("PLAYER_REGEN_ENABLED")
    end

    if self.ShowPartyFrameIfNeeded then
        self:ShowPartyFrameIfNeeded()
    end

    ReassertPlayerFrameVisibility()
end

function FF:PLAYER_REGEN_DISABLED()
end

function FF:OnDisable()
    self:Print("Disabled.")

    if EventRegistry then
        EventRegistry:UnregisterCallback("EditMode.Enter", self)
        EventRegistry:UnregisterCallback("EditMode.Exit", self)
    end
    self:UnregisterAllEvents()
end
