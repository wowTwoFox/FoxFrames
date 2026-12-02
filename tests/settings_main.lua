FoxFrames = {}
local calls, controls, sections = {}, {}, {}
local values = {
    ["profile.playerFrame.showType"] = "always",
    ["profile.partyFrame.showInSolo"] = false,
    ["profile.partyFrame.showTitle"] = true,
    ["profile.partyFrame.allowAnyAnchoring"] = false,
    ["profile.partyFrame.healthBar.useCustomTexture"] = false,
    ["profile.partyFrame.healthBar.texture"] = "",
    ["profile.partyFrame.roleIcons.showTankRoleIcon"] = true,
    ["profile.partyFrame.roleIcons.showHealerRoleIcon"] = true,
    ["profile.partyFrame.roleIcons.showDPSRoleIcon"] = true,
}
local currentProfile, failPath, raidStyle = "Layout: One", nil, false
local function Widget()
    local w = { height = 32, width = 700, shown = true, scripts = {} }
    function w:SetPoint() end
    function w:ClearAllPoints() end
    function w:SetSize(width, height) self.width, self.height = width, height end
    function w:SetHeight(height) self.height = height end
    function w:GetHeight() return self.height end
    function w:GetWidth() return self.width end
    function w:SetShown(shown) self.shown = shown end
    function w:SetAlpha(alpha) self.alpha = alpha end
    function w:SetEnabled(enabled) self.enabled = enabled end
    function w:SetText(text) self.text = text end
    function w:SetJustifyH() end
    function w:SetWordWrap() end
    function w:SetScript(name, callback) self.scripts[name] = callback end
    function w:HookScript(name, callback) self.scripts[name] = callback end
    function w:EnableMouseWheel() end
    function w:UpdateScrollChildRect() end
    function w:GetVerticalScroll() return 0 end
    function w:GetVerticalScrollRange() return 0 end
    function w:CreateFontString() return Widget() end
    return w
end
rawset(_G, "CreateFrame", function(kind)
    local w = Widget()
    if kind == "Button" then calls.copyButton = w end
    return w
end)
local addon = {
    DB = {
        PLAYER_FRAME_SHOW_TYPES = { ALWAYS = "always", SOLO = "solo", NEVER = "never" },
        db = { GetProfiles = function() return { "Layout: Two", "Layout: One" } end },
        storage = {
            GetValueAtPath = function(_, path) return values[path] end,
            SetValue = function(_, path, value)
                if path == failPath then return false end
                values[path] = value
                return true
            end,
            GetCurrentProfile = function() return currentProfile end,
        },
        CopyProfile = function(_, profile) calls.copied = profile end,
    },
    FormRows = {
        CreateSettingsRow = function(_, _, label)
            local row = Widget()
            function row:SetRowOffset(y) self.offset = y end
            controls[label] = { row = row }
            return row, nil, controls[label]
        end,
        CreateCheckbox = function(_, column, onToggle)
            column.change = onToggle
            return function(value) column.value = value end
        end,
        CreateSingleSelectDropdown = function(_, column, choices, _, onSelect)
            column.choices, column.change = choices, onSelect
            column.button = Widget()
            return function(value) column.value = value end, column.button
        end,
    },
    ScrollContent = {
        Layout = function() end,
        Create = function() return Widget() end,
        GetContentPadding = function() return 12 end,
        GetContentWidth = function(_, width) return width - 20 end,
    },
    CollapsibleSection = {
        Create = function(_, _, title, toggle)
            local section = { Content = Widget(), title = title, toggle = toggle }
            function section:Layout(_, _, _, height) return height + 32 end
            sections[title] = section
            return section
        end,
    },
    GlobalsDB = { db = { global = {} } },
    MinimapButton = { UpdateVisibility = function() calls.minimap = true end },
    PositionEditor = { OpenSettings = function() calls.open = true end },
}
addon.MinimapButton.GetShowPreference = function() return addon.GlobalsDB.db.global.showMinimapButton ~= false end
BlizzardSettings = {
    GetUseRaidStylePartyFrames = function() return raidStyle end,
    GetClassColorSetting = function() return calls.classColor == true end,
    SetClassColorSetting = function(_, value) calls.classColor = value end,
}
FoxFrames.Print = function(_, message) calls.error = message end
FoxFrames.ShowPlayerFrameIfNeeded = function() calls.player = true end
FoxFrames.ShowPartyFrameIfNeeded = function() calls.solo = true end
FoxFrames.ShowPartyFrameTitleIfNeeded = function() calls.title = true end
FoxFrames.SetAllowAnyAnchoring = function() calls.anchor = true end
FoxFrames.UpdateFrames = function() calls.frames = (calls.frames or 0) + 1 end
FoxFrames.SetupFrames = function() calls.setup = true end

rawset(_G, "LibStub", function(name, optional)
    assert(name == "LibSharedMedia-3.0" and optional, "settings must not require LibEQOL")
    return {
        List = function() return { "Duplicate", "Custom" } end,
        Fetch = function(_, _, textureName)
            return textureName == "Duplicate" and "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" or "custom"
        end,
    }
end)
assert(loadfile("Settings/SettingsCommon.lua"))("FoxFrames", addon)
local textures = addon.SettingsCommon:GetTextures()
assert(#textures == 3 and textures[3].path == "custom", "shared media textures must be deduplicated")

assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:OpenSettings()
assert(calls.open)
addon.FramesSettings:Create(Widget())
assert(sections.General and sections["Player Frame"] and sections["Party Frames"]
    and sections["Raid Frames"] and sections["Manage Profiles"])
controls["Show Minimap Button"].change(false)
assert(calls.minimap and not addon.GlobalsDB.db.global.showMinimapButton)
controls["Show Player Frame"].change("solo")
assert(values["profile.playerFrame.showType"] == "solo" and calls.player)
for _, item in ipairs({
    { "Show In Solo", "profile.partyFrame.showInSolo", "solo" },
    { "Show Title", "profile.partyFrame.showTitle", "title" },
    { "Allow Any Anchoring", "profile.partyFrame.allowAnyAnchoring", "anchor" },
}) do
    controls[item[1]].change(true)
    assert(values[item[2]] and calls[item[3]])
end
assert(addon.FramesSettings.warning.shown)
raidStyle = true
addon.FramesSettings:Refresh()
assert(not addon.FramesSettings.warning.shown)
controls["Use Class Colors"].change(true)
assert(calls.classColor)
assert(not controls["Health Bar Texture"].button.enabled)
controls["Use Custom Health Bar Texture"].change(true)
assert(values["profile.partyFrame.healthBar.texture"] == "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"
    and controls["Health Bar Texture"].button.enabled)
controls["Health Bar Texture"].change("custom")
assert(values["profile.partyFrame.healthBar.texture"] == "custom")
controls["Show Tank Role Icon"].change(false)
assert(not values["profile.partyFrame.roleIcons.showTankRoleIcon"] and calls.frames)
failPath = "profile.partyFrame.showInSolo"
controls["Show In Solo"].change(false)
assert(values[failPath] and calls.error and controls["Show In Solo"].value)
controls["Copy From Profile"].choices.refresh()
assert(controls["Copy From Profile"].choices.values[1] == "Layout: One")
assert(not calls.copyButton.enabled)
controls["Copy From Profile"].change("Layout: Two")
assert(calls.copyButton.enabled)
calls.copyButton.scripts.OnClick()
assert(calls.copied == "Layout: Two" and calls.setup)
currentProfile = "Layout: Two"
addon.FramesSettings:Refresh()
assert(not calls.copyButton.enabled)
print("Main settings tests passed")
