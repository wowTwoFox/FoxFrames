local addonName, addon = ...

FoxFrames = LibStub("AceAddon-3.0"):NewAddon("FoxFrames", "AceConsole-3.0", "AceEvent-3.0")
local FF = FoxFrames
local Utils = addon.Utils
local Blizzard = addon.Blizzard
local DB = addon.DB
-- Command output goes to the "FoxFrames" chat tab when one exists (see Utils:GetLogChatFrame).
local aceConsolePrint = FF.Print
function FF:Print(...)
    local chatFrame = Utils:GetLogChatFrame()
    if chatFrame then
        return aceConsolePrint(self, chatFrame, ...)
    end
    return aceConsolePrint(self, ...)
end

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

local function SerializeSettings(value, default, indent, lines, key, full)
    local pad = string.rep("  ", indent)
    if type(value) ~= "table" then
        if full or value ~= default then
            lines[#lines + 1] = string.format("%s%s = %s", pad, tostring(key), type(value) == "string" and string.format("%q", value) or tostring(value))
        end
        return
    end
    local keys = {}
    for k in pairs(value) do
        keys[#keys + 1] = k
    end
    if full and type(default) == "table" then
        -- Defaults that were never saved are only reachable through the defaults table.
        for k in pairs(default) do
            if rawget(value, k) == nil then
                keys[#keys + 1] = k
            end
        end
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local child = {}
    for _, k in ipairs(keys) do
        SerializeSettings(value[k], type(default) == "table" and default[k] or nil, indent + 1, child, k, full)
    end
    if #child > 0 then
        lines[#lines + 1] = string.format("%s%s = {", pad, tostring(key))
        for _, l in ipairs(child) do
            lines[#lines + 1] = l
        end
        lines[#lines + 1] = pad .. "}"
    end
end

local exportFrame

-- Lists every setting, or only those that differ from their default, so defaults can be reviewed from a real configuration.
function FF:ExportSettings(diffOnly)
    local full = not diffOnly
    local lines = {}
    local function Add(title, db)
        if db and type(db.profile) == "table" then
            local defaults = db.defaults and db.defaults.profile
            lines[#lines + 1] = "-- " .. title
            SerializeSettings(db.profile, defaults, 0, lines, "profile", full)
        end
    end
    Add("FoxFramesDB (profile " .. tostring(DB.storage and DB.storage:GetCurrentProfile()) .. ")", DB.db)
    Add("FoxFramesGlobalsDB", addon.GlobalsDB and addon.GlobalsDB.db)

    if full and self.GetAuraContainerExportLines then
        lines[#lines + 1] = "-- Buffs (effective values)"
        for _, l in ipairs(self:GetAuraContainerExportLines()) do
            lines[#lines + 1] = "  " .. l
        end
    end

    if not exportFrame then
        local frame = CreateFrame("Frame", "FoxFramesExportFrame", UIParent, "BasicFrameTemplateWithInset")
        frame:SetSize(560, 460)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame.TitleText:SetText("FoxFrames settings (Ctrl+A, Ctrl+C)")
        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(500)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() frame:Hide() end)
        scroll:SetScrollChild(edit)
        frame.edit = edit
        exportFrame = frame
    end
    exportFrame.edit:SetText(table.concat(lines, "\n"))
    exportFrame:Show()
    exportFrame.edit:SetFocus()
    exportFrame.edit:HighlightText()
end

local function NormalizeSettingPath(path)
    path = path:gsub("^%s+", ""):gsub("%s+$", "")
    if path == "" then
        return "profile"
    end
    if path ~= "profile" and not path:find("^profile%.") then
        path = "profile." .. path
    end
    return path
end

local function ListSettings(values, defaults, path, out)
    local keys, seen = {}, {}
    for _, source in ipairs({ values or {}, defaults or {} }) do
        for key in pairs(source) do
            if not seen[key] then
                seen[key] = true
                keys[#keys + 1] = key
            end
        end
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do
        local value = values and values[key]
        local default = defaults and defaults[key]
        local shown = value ~= nil and value or default
        local childPath = path .. "." .. tostring(key)
        if type(shown) == "table" then
            ListSettings(type(value) == "table" and value or nil, type(default) == "table" and default or nil, childPath, out)
        elseif childPath:find("^profile%.migration") == nil then
            out[#out + 1] = string.format("%s = %s%s", childPath:gsub("^profile%.", ""), tostring(shown),
                (value ~= nil and value ~= default) and " (changed)" or "")
        end
    end
end

-- Generic access to the saved profile: /ff get|set|reset|list <path> [value].
function FF:HandleSettingCommand(command, argument)
    local storage = DB.storage
    if not storage then
        return
    end

    if command == "list" or command == "get" then
        local path = NormalizeSettingPath(argument)
        local values, defaults = storage:GetValueAndDefaultAtPath(path)
        if values == nil and defaults == nil then
            self:Print("Unknown setting: " .. argument)
            return
        end
        local out = {}
        if type(values) == "table" or type(defaults) == "table" then
            ListSettings(type(values) == "table" and values or nil, type(defaults) == "table" and defaults or nil, path, out)
        else
            out[1] = string.format("%s = %s", path:gsub("^profile%.", ""), tostring(values ~= nil and values or defaults))
        end
        for _, text in ipairs(out) do
            self:Print(text)
        end
        return
    end

    local path, value = argument:match("^(%S+)%s*(.-)$")
    if not path then
        self:Print("Usage: /ff " .. command .. " <setting>" .. (command == "set" and " <value>" or ""))
        return
    end
    path = NormalizeSettingPath(path)
    local current, default = storage:GetValueAndDefaultAtPath(path)
    local reference = current ~= nil and current or default
    if reference == nil or type(reference) == "table" then
        self:Print("Not a single setting (use /ff list to see them): " .. path)
        return
    end

    local newValue
    if command == "reset" then
        newValue = default
    elseif type(reference) == "boolean" then
        local word = value:lower()
        if word == "on" or word == "true" then
            newValue = true
        elseif word == "off" or word == "false" then
            newValue = false
        end
    elseif type(reference) == "number" then
        newValue = tonumber(value)
    else
        newValue = value ~= "" and value or nil
    end
    if newValue == nil then
        self:Print("Invalid value for " .. path .. " (" .. type(reference) .. ")")
        return
    end

    if not storage:SetValue(path, newValue) then
        self:Print("Could not change " .. path)
        return
    end
    self:SetAllowAnyAnchoring()
    self:ShowPartyFrameIfNeeded()
    self:ShowPartyFrameTitleIfNeeded()
    self:RequestFrameRefresh("command", true)
    self:Print(string.format("%s = %s", path:gsub("^profile%.", ""), tostring(newValue)))
end

function FF:SlashCommand(input)
    local trimmedInput = input and input:trim() or ""
    local command, argument = trimmedInput:match("^(%S+)%s*(.-)$")
    command = command and command:lower() or ""

    if command == "" then
        FF:OpenSettings()
    elseif command == "status" then
        self:PrintStatus()
    elseif command == "get" or command == "set" or command == "reset" or command == "list" then
        self:HandleSettingCommand(command, argument)
    elseif command == "spells" then
        if argument:lower() == "clear" then
            if self:ClearSeenSpells() then
                self:Print("Discovered spell list cleared for this character. Spells will be saved again as they are discovered.")
            else
                self:Print("Could not clear the discovered spell list.")
            end
        else
            self:PrintTrackedSpells(argument)
        end
    elseif command == "dots" then
        local dotsArgument = argument:lower()
        if dotsArgument == "" or dotsArgument == "show" or dotsArgument == "organizer" then
            if addon.DotOrganizer then
                addon.DotOrganizer:Open()
            else
                self:Print("The dot organizer has not loaded. Check the addon files and reload the UI.")
            end
        elseif dotsArgument == "list" then
            self:PrintDots()
        else
            self:Print("Usage: /ff dots [show|list]")
        end
    elseif command == "export" then
        self:ExportSettings(argument:lower() == "diff")
    elseif command == "debug" then
        local enable
        argument = argument:lower()
        if argument:match("^dots%s+pulse") then
            local pulse = argument:match("^dots%s+pulse%s+(%a+)$")
            if pulse ~= "on" and pulse ~= "off" then
                self:Print("Usage: /ff debug dots pulse on|off")
            elseif not self:SetDotDebugExpiryPulse(pulse == "on") then
                self:Print("Enable debug logging with /ff debug on first.")
            else
                self:Print("Dot debug expiry pulse " .. pulse)
            end
            return
        end
        if argument ~= "" and argument ~= "on" and argument ~= "off" then
            self:Print("Usage: /ff debug [on|off] or /ff debug dots pulse on|off")
            return
        end
        if argument == "on" then
            enable = true
        elseif argument == "off" then
            enable = false
        else
            enable = not Utils:IsDebugEnabled()
        end
        Utils:SetDebugEnabled(enable)
        if not enable then
            self:SetDotDebugExpiryPulse(false)
        end
        self:Print("Debug logging " .. (enable and "on" or "off"))
        self:UpdateToolbar()
    elseif command == "toolbar" then
        local arg = argument:lower()
        local enable
        if arg == "on" then
            enable = true
        elseif arg == "off" then
            enable = false
        else
            enable = not self:IsToolbarEnabled()
        end
        self:SetToolbarEnabled(enable)
        self:Print("Toolbar " .. (enable and "shown" or "hidden"))
    elseif command == "buffs" then
        local filter = argument:match("^[Ff][Ii][Ll][Tt][Ee][Rr]%s*(.*)$")
        if filter then
            self:SetAuraContainerFilter(filter:upper())
        elseif argument:lower():match("^max%s") then
            self:SetAuraContainerMax(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower():match("^spacing%s") then
            self:SetAuraContainerSpacing(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower():match("^iconsize%s") then
            self:SetAuraContainerIconSize(argument:match("^%S+%s+(%d+)"))
        elseif argument:lower():match("^match%s") then
            self:SetAuraContainerMatchEditMode(argument:lower():match("^match%s+(%S+)") == "on")
        elseif argument:lower() == "reset" then
            self:ResetAuraContainer()
        elseif argument:lower():match("^scale%s") then
            self:SetAuraContainerIconScale(argument:match("^%S+%s+(%S+)"))
        elseif argument:lower():match("^swipe") then
            self:HandleAuraContainerSwipeCommand(argument:match("^%S+%s*(.*)$"))
            return
        elseif argument:lower():match("^glow") then
            self:HandleAuraContainerGlowCommand(argument:match("^%S+%s*(.*)$"))
            return
        elseif argument:lower():match("^timer%s") then
            self:SetAuraContainerShowTimer(argument:lower():match("^timer%s+(%S+)") == "on")
        elseif argument:lower() == "dump" then
            self:DumpAuraContainer()
            return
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
    else
        self:Print(
            Utils:C("ffd100", "Usage: \n") ..
            Utils:C("80c0ff", "/ff") .. " open config\n" ..
            Utils:C("80c0ff", "/ff toolbar [on|off]") .. " show or hide the icon toolbar (move it in Edit Mode)\n" ..
            Utils:C("80c0ff", "/ff status") .. " show client and frame diagnostics\n" ..
            Utils:C("80c0ff", "/ff debug [on|off]") .. " toggle debug logging\n" ..
            Utils:C("80c0ff", "/ff debug dots pulse on|off") .. " test the experimental dot expiry pulse\n" ..
            Utils:C("80c0ff", "/ff list [setting]") .. " list settings and values, e.g. /ff list partyFrame.playerName\n" ..
            Utils:C("80c0ff", "/ff get <setting>") .. " show one setting\n" ..
            Utils:C("80c0ff", "/ff set <setting> <value>") .. " change a setting, e.g. /ff set raidFrame.playerName.placementScale 70\n" ..
            Utils:C("80c0ff", "/ff reset <setting>") .. " restore a setting to its default\n" ..
            Utils:C("80c0ff", "/ff dots [show]") .. " open the buff organizer\n" ..
            Utils:C("80c0ff", "/ff dots list") .. " print the configured dots\n" ..
            Utils:C("80c0ff", "/ff spells [filter|clear]") .. " list known spells, or clear this character's discovered spell list\n" ..
            Utils:C("80c0ff", "/ff export [diff]") .. " show all settings (add \"diff\" for only those that differ from defaults)\n" ..
            Utils:C("80c0ff", "/ff buffs [on|off|reset|max <n>|filter <filter>|iconsize <px>|match on|off|spacing <px>|scale <50-200>|timer on|off|glow ...|swipe ...|sizes|enums]") .. " experimental buffs drawn by Blizzard's AuraContainer"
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
    self:UpdateAuraContainer(frame)
    self:UpdateDots(frame)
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
