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
    if BlizzardSettings:IsEditModeActive() then return end

    if InCombatLockdown and InCombatLockdown() then
        return
    end

    CompactPartyFrame:SetShown(DB:GetShowInSolo())

    -- Blizzard's parent layout excludes hidden children; solo visibility must resize it.
    if PartyFrame and type(PartyFrame.UpdatePaddingAndLayout) == "function" then
        PartyFrame:UpdatePaddingAndLayout()
    else
        Utils:Log("Could not update solo party frame layout: UpdatePaddingAndLayout unavailable")
    end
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
        else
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
    elseif command == "export" then
        self:ExportSettings(argument:lower() == "diff")
    elseif command == "debug" then
        local enable
        argument = argument:lower()
        if argument ~= "" and argument ~= "on" and argument ~= "off" then
            self:Print("Usage: /ff debug [on|off]")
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
        self:Print("Debug logging " .. (enable and "on" or "off"))
    elseif command == "toolbar" then
        self:Print("The FoxFrames toolbar has been removed. Install FoxBar to use a toolbar.")
    elseif command == "buffs" then
        self:Print("FoxFrames experimental buffs have been removed. Use FoxAuras for buff customization.")
    else
        self:Print(
            Utils:C("ffd100", "Usage: \n") ..
            Utils:C("80c0ff", "/ff") .. " open config\n" ..
            Utils:C("80c0ff", "/ff status") .. " show client and frame diagnostics\n" ..
            Utils:C("80c0ff", "/ff debug [on|off]") .. " toggle debug logging\n" ..
            Utils:C("80c0ff", "/ff list [setting]") .. " list settings and values, e.g. /ff list partyFrame\n" ..
            Utils:C("80c0ff", "/ff get <setting>") .. " show one setting\n" ..
            Utils:C("80c0ff", "/ff set <setting> <value>") .. " change a setting, e.g. /ff set partyFrame.showTitle on\n" ..
            Utils:C("80c0ff", "/ff reset <setting>") .. " restore a setting to its default\n" ..
            Utils:C("80c0ff", "/ff export [diff]") .. " show all settings (add \"diff\" for only those that differ from defaults)"
        )
    end
end

local function IsTiledHealthBarTexture(texture)
    if type(texture) ~= "string" then return false end
    local directory = "Interface\\AddOns\\" .. addonName .. "\\Assets\\HealthBars\\"
    local naturePrefix = directory .. "nature-"
    if texture:sub(1, #naturePrefix) == naturePrefix then return true end
    local classPrefix = directory .. "class-"
    if texture:sub(1, #classPrefix) == classPrefix then return true end
    local prefix = directory .. "astral-"
    return texture:sub(1, #prefix) == prefix
        and texture ~= prefix .. "center-glow.tga"
        and texture ~= prefix .. "star-glow.tga"
end

function FF:ConfigureHealthBarTextureTiling(healthBar, texture)
    local tiled = IsTiledHealthBarTexture(texture)
    if not tiled and not healthBar._ffOriginalTextureTiling then return true end
    local ok, err = pcall(function()
        local region = healthBar:GetStatusBarTexture()
        if tiled then
            if not healthBar._ffOriginalTextureTiling then
                healthBar._ffOriginalTextureTiling = { region:GetHorizTile(), region:GetVertTile() }
            end
            assert(region:SetTexture(texture, "MIRROR", "MIRROR") ~= false,
                "could not set repeating health bar texture")
            region:SetHorizTile(true)
            region:SetVertTile(true)
        else
            local original = healthBar._ffOriginalTextureTiling
            region:SetHorizTile(original[1])
            region:SetVertTile(original[2])
            region:SetTexCoord(0, 1, 0, 1)
            healthBar._ffOriginalTextureTiling = nil
        end
    end)
    if not ok then
        Utils:Log("ERROR: could not configure health bar texture tiling", err)
    end
    return ok
end

function FF:ApplyHealthBarTexture(healthBar, texture)
    if not IsTiledHealthBarTexture(texture) and not self:ConfigureHealthBarTextureTiling(healthBar, nil) then
        return false
    end
    local ok, applied = pcall(healthBar.SetStatusBarTexture, healthBar, texture)
    if not ok or applied == false then
        Utils:Log("ERROR: could not apply health bar texture", texture)
        return false
    end
    return self:ConfigureHealthBarTextureTiling(healthBar, texture)
end

function FF:UpdateHealthBarTexture(healthBar, unit)
    if not healthBar then
        Utils:Log("Health bar missing on frame")
        return
    end

    local classToken
    if DB:GetHealthBarTextureMode() == DB.HEALTH_BAR_TEXTURE_MODES.CLASS then
        classToken = Blizzard:GetClassTokenForUnit(unit)
    end
    local texture = DB:GetHealthBarTexture(classToken)
    if not texture then
        local originalTexture = healthBar._ffOriginalTexturePath
        if originalTexture then
            if self:ApplyHealthBarTexture(healthBar, originalTexture) then
                healthBar._ffOriginalTexturePath = nil
            end
        else
            self:ConfigureHealthBarTextureTiling(healthBar, nil)
        end
        return
    end

    if not healthBar._ffOriginalTexturePath then
        local currentTexture = Utils:EnsureTexturePath(healthBar)
        if currentTexture and currentTexture ~= texture then
            healthBar._ffOriginalTexturePath = currentTexture
        end
    end

    self:ApplyHealthBarTexture(healthBar, texture)
end

function FF:UpdateTextures(frame)
    self:UpdateHealthBarTexture(frame.healthBar, frame.unit or frame.displayedUnit)
end

local function GetTextElementSettings(path)
    local values = DB.storage and DB.storage:GetValuesTableAtPath(path)
    return type(values) == "table" and values or {}
end

local function ReportTextRestoreFailure(self, detail)
    Utils:Log("ERROR: restoring Blizzard text layout failed", detail)
    if not self._ffTextRestoreWarned then
        self._ffTextRestoreWarned = true
        self:Print("Could not restore Blizzard's text layout. Reload the UI to apply Follow Edit Mode.")
    end
end

local function IsReadable(value)
    return not (issecretvalue and issecretvalue(value))
end

function FF:GetStatusTextHorizontalPadding(anchor, value)
    local padding = Utils:ClampInteger(value, -10, 40, 2)
    if anchor and type(anchor.GetWidth) == "function" then
        local ok, width = pcall(anchor.GetWidth, anchor)
        if not ok then
            Utils:Log("Could not read status text anchor width", width)
        elseif IsReadable(width) and type(width) == "number" and width > 0 then
            padding = math.min(padding, math.max(0, (width - 1) / 2))
        end
    end
    return padding
end

local function UpdateTextAppearance(frame, element, elementName, settings)
    local scale = Utils:ClampNumber(settings.fontScale, 0.5, 2, 1)
    if element.GetFont and element.SetFont then
        local font, size, flags = element:GetFont()
        if IsReadable(font) and IsReadable(size) and IsReadable(flags)
            and type(font) == "string" and type(size) == "number" and size > 0 then
            if element._ffLastFontSize == nil or size ~= element._ffLastFontSize then
                element._ffBaseFontSize = size
            end
            if elementName == "statusText" and not frame._ffPositionEditorPreview
                and settings.previewBaseFontSize ~= element._ffBaseFontSize then
                DB:RememberStatusTextFontSize(element._ffBaseFontSize)
            end
            local newSize = element._ffBaseFontSize * scale
            if newSize ~= size then
                local ok = element:SetFont(font, newSize, flags)
                if ok == false then
                    Utils:Log("ERROR: could not scale text font", elementName)
                else
                    local _, appliedSize = element:GetFont()
                    element._ffLastFontSize = IsReadable(appliedSize) and type(appliedSize) == "number"
                        and appliedSize or newSize
                end
            else
                element._ffLastFontSize = size
            end
        else
            Utils:Log("Could not read Blizzard text font for scaling", elementName)
        end
    end

    local opacity = Utils:SanitizeOpacity(settings.opacity, 1)
    if element.SetAlpha and element.GetAlpha then
        if opacity ~= 1 then
            if not element._ffAlphaCustomized then
                element._ffOriginalAlpha = element:GetAlpha()
                element._ffAlphaCustomized = true
            end
            element:SetAlpha(opacity)
        elseif element._ffAlphaCustomized then
            element:SetAlpha(element._ffOriginalAlpha)
            element._ffOriginalAlpha = nil
            element._ffAlphaCustomized = nil
        end
    end

    local colorMode = Utils:SanitizeOption(settings.colorMode, DB.TEXT_COLOR_MODES) or "DEFAULT"
    local r, g, b
    if colorMode == "CUSTOM" then
        local color = Utils:SanitizeColor(settings.color, { r = 1, g = 1, b = 1 })
        r, g, b = color.r, color.g, color.b
    elseif colorMode == "CLASS" then
        r, g, b = Blizzard:GetClassColorForUnit(frame.unit)
        if not IsReadable(r) or not IsReadable(g) or not IsReadable(b) then
            r, g, b = nil, nil, nil
        end
        if r == nil then
            Utils:Log("Could not determine class color for text", elementName)
        end
    end
    if r ~= nil then
        if not Utils:SetRevertingTextColor(element, r, g, b) then
            Utils:Log("ERROR: could not set text color", elementName)
        end
    elseif element._ffFontColorCustomized then
        if Utils:RevertCustomFontColor(element) then
            element._ffSafeFontColorHooksInstalled = nil
            element._ffFontColorDefaults = nil
            local updateName = rawget(_G, "CompactUnitFrame_UpdateName")
            if elementName == "name" and not frame._ffPositionEditorPreview and type(updateName) == "function" then
                frame._ffRestoringTextColor = true
                local ok, err = pcall(updateName, frame)
                frame._ffRestoringTextColor = nil
                if not ok then Utils:Log("ERROR: restoring Blizzard name color failed", err) end
            end
        else
            Utils:Log("ERROR: could not restore text color", elementName)
        end
    end
end

local function ApplyTextAppearance(frame, element, elementName, settings)
    local ok, err = pcall(UpdateTextAppearance, frame, element, elementName, settings)
    if not ok then
        Utils:Log("ERROR: applying text appearance failed", err)
    end
end

local function RestoreStatusJustification(element)
    if element._ffStatusJustify then
        element:SetJustifyH(element._ffStatusJustify)
        element._ffStatusJustify = nil
    end
end

local function RestoreTextLayout(frame, element, elementName)
    if frame._ffPositionEditorPreview then
        frame.updateAllSetupFunc(frame, frame.updateAllSetupFuncArg)
    elseif elementName == "name" then
        local layoutElement = rawget(_G, "CompactUnitFrameLayoutTemplates_LayoutFrameElement")
        if type(layoutElement) ~= "function"
            or not (EditModeManagerFrame and EditModeManagerFrame.GetRaidFrameAuraOrganizationType) then
            error("Blizzard name layout is unavailable")
        end
        local layout = EditModeManagerFrame:GetRaidFrameAuraOrganizationType(frame.groupType)
        if not IsReadable(layout) then error("Blizzard name layout is secret") end
        layoutElement(frame, element, layout, "Name")
    else
        local height = frame:GetHeight()
        if not IsReadable(height) or type(height) ~= "number" or height <= 0 then
            error("Blizzard frame height is unavailable")
        end
        element:ClearAllPoints()
        element:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 3, height / 3 - 2)
        element:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, height / 3 - 2)
    end
end

local textPositions = { TOP = "TOP", MIDDLE = "MIDDLE", BOTTOM = "BOTTOM" }
local textAlignments = { START = "START", MIDDLE = "MIDDLE", END = "END" }

function FF:UpdateTextElement(frame, elementName, settingsPath)
    if not (frame and type(elementName) == "string")
        or frame._ffRestoringTextLayout or frame._ffRestoringTextColor then
        return
    end

    local element = frame[elementName]
    if not element or type(element.SetPoint) ~= "function" then
        return
    end

    local settings = GetTextElementSettings(settingsPath)
    local placementMode = settings.placementMode or "BLIZZARD"
    if placementMode ~= "CUSTOM" then
        if element._ffPointCustomized and not frame._ffPositionEditorPreview and InCombatLockdown and InCombatLockdown() then
            self._ffTextLayoutPending = true
            return
        end
        if elementName == "statusText" then RestoreStatusJustification(element) end
        if element._ffPointCustomized then
            frame._ffRestoringTextLayout = true
            -- Full Blizzard setup can taint optionTable and install a tainted OnUpdate handler.
            local ok, err = pcall(RestoreTextLayout, frame, element, elementName)
            frame._ffRestoringTextLayout = nil
            if not ok then
                ReportTextRestoreFailure(self, err)
                return
            end
            element._ffPointCustomized = false
            local otherName = elementName == "name" and "statusText" or "name"
            if frame._ffPositionEditorPreview then
                if frame[otherName] then frame[otherName]._ffPointCustomized = false end
            end
            self:UpdateTextElement(frame, otherName, "profile.partyFrame." .. otherName)
        end
        ApplyTextAppearance(frame, element, elementName, settings)
        return
    end

    local inside = type(settings.inside) == "table" and settings.inside or {}
    local position = textPositions[inside.position] or "MIDDLE"
    local verticalPadding = Utils:ClampInteger(inside.verticalPadding, -10, 40, 2)
    local horizontalPadding = Utils:ClampInteger(inside.horizontalPadding, -10, 40, 2)
    if elementName == "statusText" then
        local anchorTarget = Utils:SanitizeOption(settings.anchorTarget, DB.FRAME_ANCHOR_TARGETS)
            or DB.FRAME_ANCHOR_TARGETS.HEALTHBAR
        local anchor = anchorTarget == "HEALTHBAR" and frame.healthBar or frame
        if not anchor then anchor = frame end
        horizontalPadding = self:GetStatusTextHorizontalPadding(anchor, inside.horizontalPadding)
        local prefix = position == "MIDDLE" and "" or position
        local y = position == "TOP" and -verticalPadding or position == "BOTTOM" and verticalPadding or 0
        local ok, err = pcall(function()
            if not element._ffStatusJustify then
                local justify = element:GetJustifyH()
                if IsReadable(justify) and type(justify) == "string" then element._ffStatusJustify = justify end
            end
            element:ClearAllPoints()
            element._ffPointCustomized = true
            element:SetPoint(prefix .. "LEFT", anchor, prefix .. "LEFT", horizontalPadding, y)
            element:SetPoint(prefix .. "RIGHT", anchor, prefix .. "RIGHT", -horizontalPadding, y)
            element:SetJustifyH("CENTER")
            ApplyTextAppearance(frame, element, elementName, settings)
        end)
        if not ok then Utils:Log("ERROR: applying status text placement failed", err) end
        return
    end

    local anchorTarget = Utils:SanitizeOption(settings.anchorTarget, DB.FRAME_ANCHOR_TARGETS)
        or DB.FRAME_ANCHOR_TARGETS.FRAME
    local align = textAlignments[inside.align] or "MIDDLE"
    local anchor = anchorTarget == DB.FRAME_ANCHOR_TARGETS.HEALTHBAR and frame.healthBar or frame
    if not (anchor and type(anchor.SetPoint) == "function") then
        anchor = frame
    end

    local point
    if position == "TOP" then
        point = align == "START" and "TOPLEFT" or (align == "END" and "TOPRIGHT" or "TOP")
    elseif position == "BOTTOM" then
        point = align == "START" and "BOTTOMLEFT" or (align == "END" and "BOTTOMRIGHT" or "BOTTOM")
    else
        point = align == "START" and "LEFT" or (align == "END" and "RIGHT" or "CENTER")
    end
    local xOffset = align == "START" and horizontalPadding
        or align == "END" and -horizontalPadding or 0
    local yOffset = position == "TOP" and -verticalPadding
        or position == "BOTTOM" and verticalPadding or 0

    local ok, err = pcall(function()
        element:ClearAllPoints()
        element._ffPointCustomized = true
        element:SetPoint(point, anchor, point, xOffset, yOffset)

        ApplyTextAppearance(frame, element, elementName, settings)
    end)
    if not ok then
        Utils:Log("ERROR: applying text customization failed", err)
    end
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

    self:UpdateTextures(frame)
    self:UpdateTextElement(frame, "name", "profile.partyFrame.name")
    self:UpdateTextElement(frame, "statusText", "profile.partyFrame.statusText")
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
    if addon.PositionEditor and addon.PositionEditor.Frame and addon.PositionEditor.Frame:IsShown() then
        addon.PositionEditor:Refresh()
    end
end

function FF:SetupFrames(reason)
    Utils:Log("Setting up frames (" .. tostring(reason or "direct call") .. ")")
    self:SetAllowAnyAnchoring()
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
