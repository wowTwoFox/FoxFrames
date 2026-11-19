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
-- Blizzard_SharedXML. Keep this debounced and only run when it's safe.
local partyLayoutScheduled = false
local partyLayoutDirty = false
local partyLayoutInProgress = false
local lastPartyLayoutReason = nil
local partyFrameVisibilityScheduled = false

local function SafeUpdatePartyFrameLayout()
    partyLayoutScheduled = false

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
    if (InCombatLockdown and InCombatLockdown()) or BlizzardSettings:IsEditModeActive() then
        return
    end

    partyLayoutDirty = false
    partyLayoutInProgress = true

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
            inCombat = InCombatLockdown and InCombatLockdown() or nil,
            editMode = BlizzardSettings:IsEditModeActive() or nil,
        })
    end
end

local function RequestPartyFrameLayoutUpdate(reason)
    lastPartyLayoutReason = reason or lastPartyLayoutReason
    partyLayoutDirty = true

    if partyLayoutScheduled then
        return
    end

    partyLayoutScheduled = true

    if C_Timer and C_Timer.After then
        C_Timer.After(0, SafeUpdatePartyFrameLayout)
    else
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
    -- This fixes an issue with the party frames being offset
    -- Caused by the frames being laid-out when the anchor points are set to TOPLEFT
    -- We fix it by re-applying the layout after the anchor points are correctly set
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

    SafeHook(PartyFrame, "SetPoint", function()
        -- This is needed to re-align the player frames
        RequestPartyFrameLayoutUpdate("PartyFrame:SetPoint")
    end)

    if PlayerFrame and PlayerFrame.HookScript then
        PlayerFrame:HookScript("OnShow", function()
            FF:ShowPlayerFrameIfNeeded()
        end)
    end

    SafeHook("CompactUnitFrame_UpdateStatusText", nil, function(frame)
        FF:ApplyPlayerStatusSettingsForFrame(frame)
    end)

    SafeHook("CompactUnitFrame_UpdateAll", nil, function(frame)
        FF:ApplyPlayerStatusSettingsForFrame(frame)
    end)

    SafeHook("CompactUnitFrame_UpdateName", nil, function(frame)
        self:ApplyPlayerNameSettingsForFrame(frame)
    end)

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
