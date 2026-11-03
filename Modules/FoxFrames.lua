local addonName, addon = ...

FoxFrames = LibStub("AceAddon-3.0"):NewAddon("FoxFrames", "AceConsole-3.0", "AceEvent-3.0")
local FF = FoxFrames
local Utils = addon.Utils
local Blizzard = addon.Blizzard
local DB = addon.DB
function FF:InAllowedGroup()
    if Blizzard:InRaidGroup() then return true end
    return BlizzardSettings:GetUseRaidStylePartyFrames() and Blizzard:InPartyGroup()
end

function FF:SetAllowAnyAnchoring()
    local alwaysUseTopLeftAnchor = not DB:GetAllowAnyAnchoring()

    if PartyFrame then
        PartyFrame.alwaysUseTopLeftAnchor = alwaysUseTopLeftAnchor
    end

    -- Raid-style party frames / raid frames use CompactRaidFrameContainer.
    if CompactRaidFrameContainer and CompactRaidFrameContainer.alwaysUseTopLeftAnchor ~= nil then
        CompactRaidFrameContainer.alwaysUseTopLeftAnchor = alwaysUseTopLeftAnchor
        Utils:Log("Allowing any anchoring on raid container", CompactRaidFrameContainer)
    end
end

function FF:ShowPartyFrameIfNeeded()
    if not Blizzard:InSoloMode() then return end
    if not CompactPartyFrame then return end

    if InCombatLockdown and InCombatLockdown() then
        return
    end

    CompactPartyFrame:SetShown(DB:GetShowInSolo())
end

function FF:ShowPlayerFrameIfNeeded()
    if not PlayerFrame then
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        return
    end

    local showType = DB:GetPlayerFrameShowType()
    local shouldShow

    if showType == DB.PLAYER_FRAME_SHOW_TYPES.SOLO then
        shouldShow = Blizzard:InSoloMode()
    else
        shouldShow = showType == DB.PLAYER_FRAME_SHOW_TYPES.ALWAYS
    end

    PlayerFrame:SetAlpha(shouldShow and 1 or 0)
    PlayerFrame:EnableMouse(shouldShow)
    PlayerFrame:EnableMouseWheel(shouldShow)
    PlayerFrame:EnableKeyboard(shouldShow)
end

function FF:ShowPartyFrameTitleIfNeeded()
    if not CompactPartyFrame then return end
    CompactPartyFrame.title:SetShown(DB:GetShowPartyFrameTitle())
end

function FF:UpdateRoleIcon(frame)
    if not (frame and type(frame.unit) == "string" and frame.unit ~= "") then
        return
    end

    local role = UnitGroupRolesAssigned(frame.unit)
    if not frame.roleIcon then
        return
    end

    if DB:GetShowRoleIcon(role) then
        frame.roleIcon:Show()
    else
        frame.roleIcon:Hide()
    end
end

-- Returns a list of Blizzard frames/APIs FoxFrames depends on that are missing in this client.
function FF:GetCompatibilityIssues()
    local required = {
        { "CompactPartyFrame", CompactPartyFrame ~= nil },
        { "PartyFrame", PartyFrame ~= nil },
        { "CompactRaidFrameContainer", CompactRaidFrameContainer ~= nil },
        { "EditModeManagerFrame", EditModeManagerFrame ~= nil },
        { "C_EditMode", C_EditMode ~= nil },
    }

    local missing = {}
    for _, entry in ipairs(required) do
        if not entry[2] then
            missing[#missing + 1] = entry[1]
        end
    end
    return missing
end

function FF:PrintStatus()
    local version, build, _, interface = GetBuildInfo()
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local frames = Blizzard:GetFrames()
    local inRaid = Blizzard:InRaidGroup()
    local profile = DB.storage and DB.storage:GetCurrentProfile()

    local function line(label, value)
        self:Print(Utils:C("ffd100", label .. ": ") .. tostring(value))
    end

    line("Addon version", metadata and metadata(addonName, "Version") or "unknown")
    line("Client", string.format("%s (build %s, interface %s)", tostring(version), tostring(build), tostring(interface)))
    local issues = self:GetCompatibilityIssues()
    line("Compatibility", #issues == 0 and "ok" or ("missing " .. table.concat(issues, ", ")))
    line("Group", inRaid and "raid" or (IsInGroup() and "party" or "solo"))
    line("Allowed group", self:InAllowedGroup() and "yes" or "no")
    line("Frames found", #frames)
    line("Profile", profile or "unknown")
    line("Debug logging", Utils:IsDebugEnabled() and "on" or "off")
end

function FF:SlashCommand(input)
    local trimmedInput = input and input:trim() or ""
    local command, argument = trimmedInput:match("^(%S+)%s*(.-)$")
    command = command and command:lower() or ""

    if command == "" then
        FF:OpenSettings()
    elseif command == "status" then
        self:PrintStatus()
    elseif command == "debug" then
        local enable
        argument = argument:lower()
        if argument == "on" then
            enable = true
        elseif argument == "off" then
            enable = false
        else
            enable = not Utils:IsDebugEnabled()
        end
        Utils:SetDebugEnabled(enable)
        self:Print("Debug logging " .. (enable and "on" or "off"))
    elseif command == "auracontainer" then
        local filter = argument:match("^[Ff][Ii][Ll][Tt][Ee][Rr]%s*(.*)$")
        if filter then
            self:SetAuraContainerFilter(filter:upper())
        elseif argument:lower():match("^max%s") then
            self:SetAuraContainerMax(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower():match("^spacing%s") then
            self:SetAuraContainerSpacing(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower():match("^match%s") then
            self:SetAuraContainerMatchEditMode(argument:lower():match("^match%s+(%S+)") == "on")
        elseif argument:lower():match("^iconsize%s") then
            self:SetAuraContainerIconSize(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower() == "reset" then
            self:ResetAuraContainer()
        elseif argument:lower():match("^scale%s") or argument:lower():match("^anchor%s") or argument:lower():match("^offset%s") then
            local kind, rest = argument:match("^(%a+)%s+(.*)$")
            self:HandleAuraContainerPlacementCommand(kind:lower(), rest)
        elseif argument:lower():match("^swipe") then
            self:HandleAuraContainerSwipeCommand(argument:match("^%S+%s*(.*)$"))
            return
        elseif argument:lower():match("^glow") then
            self:HandleAuraContainerGlowCommand(argument:match("^%S+%s*(.*)$"))
            return
        elseif argument:lower():match("^timer%s") then
            self:SetAuraContainerShowTimer(argument:lower():match("^timer%s+(%S+)") == "on")
        elseif argument:lower() == "sizes" then
            self:PrintAuraContainerSizes()
            return
        elseif argument:lower() == "enums" then
            self:DumpAuraContainerEnums()
            return
        elseif argument:lower() == "on" or argument:lower() == "off" then
            self:SetAuraContainerEnabled(argument:lower() == "on")
        end
        self:PrintAuraContainerStatus()
    elseif command == "auraproto" then
        local filter = argument:match("^[Ff][Ii][Ll][Tt][Ee][Rr]%s*(.*)$")
        if filter then
            self:SetAuraPrototypeFilter(filter:upper())
            self:SetAuraPrototypeEnabled(self:IsAuraPrototypeEnabled())
        elseif argument:lower():match("^max%s") then
            self:SetAuraPrototypeMax(argument:match("^%S+%s+(%d+)"))
            self:SetAuraPrototypeEnabled(self:IsAuraPrototypeEnabled())
        elseif argument:lower() == "dump" then
            self:DumpAuraPrototype()
            return
        elseif argument:lower():match("^hide%s+o[nf]+$") then
            self:SetAuraPrototypeHidingBlizzard(argument:lower():match("^hide%s+(%S+)") == "on")
        elseif argument:lower():match("^glow") then
            self:SetAuraPrototypeGlow(argument:match("^%S+%s+(%S+)"))
            self:SetAuraPrototypeEnabled(self:IsAuraPrototypeEnabled())
        elseif argument:lower() == "block" or argument:lower() == "unblock" then
            self:BlockAuraPrototype(argument:lower() == "block")
            return
        elseif argument:lower():match("^container%s+o[nf]+$") then
            self:TestPrivateAuraContainer(argument:lower():match("^container%s+(%S+)") == "on")
            return
        elseif argument:lower() == "reset" then
            self:ResetAuraPrototype()
            return
        elseif argument:lower() == "probe" then
            self:ProbeAuraAccess()
            return
        elseif argument:lower() == "frames" then
            self:DumpAuraFrames()
            return
        elseif argument:lower() == "on" or argument:lower() == "off" then
            self:SetAuraPrototypeEnabled(argument:lower() == "on")
        end
        self:PrintAuraPrototypeStatus()
    else
        self:Print(
            Utils:C("ffd100", "Usage: \n") ..
            Utils:C("80c0ff", "/ff") .. " open config\n" ..
            Utils:C("80c0ff", "/ff status") .. " show client and frame diagnostics\n" ..
            Utils:C("80c0ff", "/ff debug [on|off]") .. " toggle debug logging\n" ..
            Utils:C("80c0ff", "/ff auracontainer [on|off|reset|max <n>|filter <filter>|iconsize <px>|match on|off|spacing <px>|scale <n>|anchor <point> [x y]|offset <x> <y>|timer on|off|glow ...|swipe ...|sizes|enums]") .. " experimental buffs drawn by Blizzard's AuraContainer\n" ..
            Utils:C("80c0ff", "/ff auraproto [on|off|dump|frames|probe|reset|container on|off|block|unblock|glow <seconds>|max <n>|filter <filter>]") .. " experimental aura icons and API results"
        )
    end
end

function FF:UpdateHealthBarTexture(healthBar)
    if not healthBar then
        Utils:Log("Health bar missing on frame")
        return
    end

    local texture = DB:GetHealthBarTexture()
    if not texture then
        local originalTexture = healthBar._ffOriginalTexturePath
        if originalTexture then
            pcall(healthBar.SetStatusBarTexture, healthBar, originalTexture)
            healthBar._ffOriginalTexturePath = nil
        end
        return
    end

    if not healthBar._ffOriginalTexturePath then
        local currentTexture = Utils:EnsureTexturePath(healthBar)
        if currentTexture and currentTexture ~= texture then
            healthBar._ffOriginalTexturePath = currentTexture
        end
    end

    local ok = pcall(healthBar.SetStatusBarTexture, healthBar, texture)
    if not ok then
        Utils:Log("ERROR: could not apply health bar texture", texture)
    end
end

function FF:UpdateTextures(frame)
    self:UpdateHealthBarTexture(frame.healthBar)
end

function FF:UpdateFrame(frame)
    if frame:IsShown() then
        self:UpdateRoleIcon(frame)

        if not frame._loggedForDebug and Utils:IsDebugEnabled() then
            local ok, width, height = pcall(function()
                return frame:GetWidth(), frame:GetHeight()
            end)
            Utils:Log("First update of frame", {
                frame = frame,
                unit = frame.unit,
                displayedUnit = frame.displayedUnit,
                width = ok and width or nil,
                height = ok and height or nil,
            })
            frame._loggedForDebug = true
        end
    end

    self:ApplyPlayerStatusSettingsForFrame(frame)
    self:ApplyPlayerNameSettingsForFrame(frame)
    self:UpdateTextures(frame)
    self:UpdateAuraPrototype(frame)
    self:UpdateAuraContainer(frame)
end

function FF:UpdateFrames(reason)
    local partyFrames = Blizzard:GetFrames()
    Utils:Log("Updating party frames (" .. tostring(reason or "direct call") .. ")", #partyFrames .. " frames")

    -- One bad frame must not stop the others from being updated.
    for _, frame in ipairs(partyFrames) do
        local ok, err = pcall(self.UpdateFrame, self, frame)
        if not ok then
            Utils:Log("ERROR: updating frame failed:", err)
        end
    end
end

function FF:SetupFrames(reason)
    Utils:Log("Setting up frames (" .. tostring(reason or "direct call") .. ")")
    self:SetAllowAnyAnchoring()
    self:ApplyPlayerStatusSettings()
    self:ApplyPlayerNameSettings()
    self:ShowPartyFrameTitleIfNeeded()
    self:ShowPlayerFrameIfNeeded()
    self:UpdateFrames(reason)
end

-- Events like GROUP_ROSTER_UPDATE and PLAYER_ENTERING_WORLD fire together, so batch them into one pass.
local REFRESH_DELAY_SECONDS = 0.1
local refreshScheduled = false
local refreshNeedsSetup = false
local refreshReasons = {}

function FF:RequestFrameRefresh(reason, needsFullSetup)
    refreshReasons[#refreshReasons + 1] = tostring(reason)
    refreshNeedsSetup = refreshNeedsSetup or needsFullSetup == true

    if refreshScheduled then
        return
    end
    refreshScheduled = true

    C_Timer.After(REFRESH_DELAY_SECONDS, function()
        local reasons = table.concat(refreshReasons, ", ")
        local needsSetup = refreshNeedsSetup
        refreshScheduled = false
        refreshNeedsSetup = false
        refreshReasons = {}

        if needsSetup then
            self:SetupFrames(reasons)
        else
            self:UpdateFrames(reasons)
        end
    end)
end
