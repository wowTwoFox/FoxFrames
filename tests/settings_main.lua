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

rawset(_G, "LibStub", function() error("texture choices must not use a shared media library") end)
assert(loadfile("Settings/SettingsCommon.lua"))("FoxFrames", addon)
local textures = addon.SettingsCommon:GetTextures()
assert(#textures == 53 and textures[1].name == "Raid" and textures[2].name == "Flat",
    "texture choices must retain the built-in textures and include the Fox textures")
local gradientTextures = {
    ["satin.tga"] = true, ["glow.tga"] = true, ["soft-edge.tga"] = true,
    ["silk.tga"] = true, ["grain.tga"] = true, ["glass.tga"] = true,
    ["astral-center-glow.tga"] = true, ["astral-star-glow.tga"] = true,
}
for i = 3, #textures do
    local filename = textures[i].path:match("HealthBars\\([^\\]+)$")
    assert(filename, "bundled texture path must use the stable FoxFrames asset directory")
    local file = assert(io.open("Assets/HealthBars/" .. filename, "rb"))
    local header = file:read(18)
    file:close()
    assert(header and #header == 18, "bundled texture must have a complete TGA header")
    local width = header:byte(13) + header:byte(14) * 256
    local height = header:byte(15) + header:byte(16) * 256
    local expectedHeight = gradientTextures[filename] and 128 or 64
    assert(width == 256 and height == expectedHeight,
        filename .. " must be 256x" .. expectedHeight)
end
local foreverClasses = {
    druid = true, hunter = true, mage = true, paladin = true, priest = true,
    rogue = true, shaman = true, warlock = true, warrior = true,
}
for _, class in ipairs({
    "death-knight", "demon-hunter", "druid", "evoker", "hunter", "mage", "monk",
    "paladin", "priest", "rogue", "shaman", "warlock", "warrior",
}) do
    local original, portrait, iconInspired
    for _, texture in ipairs(textures) do
        local filename = texture.path:match("HealthBars\\([^\\]+)$")
        if filename == "class-" .. class .. ".tga" then original = texture end
        if filename == "class-" .. class .. "-portrait.tga" then portrait = texture end
        if filename == "class-" .. class .. "-icon-inspired.tga" then iconInspired = texture end
    end
    assert(original, class .. " must retain its original texture")
    if foreverClasses[class] then
        assert(portrait and original.name ~= portrait.name,
            class .. " must have a selectable portrait-inspired variant")
        assert(iconInspired and iconInspired.name ~= portrait.name and iconInspired.name ~= original.name,
            class .. " must have a distinct selectable icon-inspired variant")
        assert(not iconInspired.name:lower():find("icon[%s%-]+inspired"),
            class .. " texture label must not say icon-inspired")
    else
        assert(not portrait and not iconInspired, class .. " must not yet have new variants")
    end
end
local devAddon = { Utils = {}, Constants = {}, ClientFlavor = { isForever = false } }
assert(loadfile("Modules/DB.lua"))("FoxFramesDev", devAddon)
local retailClassTextures = devAddon.DB.DEFAULT_SETTINGS.partyFrame.healthBar.classTextures
local foreverAddon = { Utils = {}, Constants = {}, ClientFlavor = { isForever = true } }
assert(loadfile("Modules/DB.lua"))("FoxFramesForever", foreverAddon)
local foreverClassTextures = foreverAddon.DB.DEFAULT_SETTINGS.partyFrame.healthBar.classTextures
for _, class in ipairs(devAddon.DB.CLASS_TEXTURES) do
    local expected = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-" .. class.suffix .. ".tga"
    assert(retailClassTextures[class.token] == expected
        and foreverClassTextures[class.token] == expected,
        class.name .. " must use its base pattern on both clients")
end
local foreverClassCount = 0
for _, class in ipairs(devAddon.DB.CLASS_TEXTURES) do
    if class.availableOnForever then foreverClassCount = foreverClassCount + 1 end
end
assert(foreverClassCount == 9,
    "class option metadata must exclude Retail-only classes from Forever pickers")
local devTextureMode
local devCustomTexture = textures[3].path
local legacyCustomTexture = true
local devClassTextures = {}
devAddon.DB.storage = {
    GetBooleanAtPath = function(_, path)
        if path == "profile.partyFrame.healthBar.useCustomTexture" then return legacyCustomTexture end
    end,
    GetStringAtPath = function(_, path)
        if path == "profile.partyFrame.healthBar.textureMode" then return devTextureMode or "" end
        if path == "profile.partyFrame.healthBar.texture" then return devCustomTexture end
        local classToken = path:match("^profile%.partyFrame%.healthBar%.classTextures%.([A-Z]+)$")
        if classToken then
            return devClassTextures[classToken]
                or devAddon.DB.DEFAULT_SETTINGS.partyFrame.healthBar.classTextures[classToken]
        end
    end,
}
assert(devAddon.DB.DEFAULT_SETTINGS.partyFrame.healthBar.textureMode == ""
    and devAddon.DB:GetHealthBarTextureMode() == "CUSTOM",
    "the default mode must preserve profiles that used the old custom-texture toggle")
assert(devAddon.DB:GetHealthBarTexture()
    == devCustomTexture:gsub("AddOns\\FoxFrames\\", "AddOns\\FoxFramesDev\\"),
    "bundled textures must resolve in the Dev addon directory")
legacyCustomTexture = false
assert(devAddon.DB:GetHealthBarTextureMode() == "BLIZZARD",
    "the old disabled toggle must migrate to Blizzard mode")
legacyCustomTexture = true
devTextureMode = "CLASS"
assert(devAddon.DB:GetHealthBarTexture("MAGE")
    == "Interface\\AddOns\\FoxFramesDev\\Assets\\HealthBars\\class-mage.tga"
    and devAddon.DB:GetHealthBarTexture(nil)
    == "Interface\\AddOns\\FoxFramesDev\\Assets\\HealthBars\\grain.tga",
    "class textures must resolve by class and use the generic Fox pattern when class is unknown")
devClassTextures.MAGE = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage-portrait.tga"
assert(devAddon.DB:GetHealthBarTexture("MAGE")
    == "Interface\\AddOns\\FoxFramesDev\\Assets\\HealthBars\\class-mage-portrait.tga",
    "class mode must apply the saved per-class texture choice")
devTextureMode = "BLIZZARD"
assert(devAddon.DB:GetHealthBarTexture("MAGE") == nil,
    "Blizzard mode must leave the native health-bar texture unchanged")
devTextureMode = "CUSTOM"
assert(devAddon.DB:GetHealthBarTexture()
    == devCustomTexture:gsub("AddOns\\FoxFrames\\", "AddOns\\FoxFramesDev\\"),
    "custom mode must keep the selected texture")

assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:OpenSettings()
assert(calls.open)
addon.FramesSettings:Create(Widget())
assert(sections.General and sections["Player Frame"] and sections["Party Frames"]
    and not sections["Raid Frames"] and sections["Manage Profiles"])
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
assert(not controls["Use Class Colors"] and not controls["Health Bar Texture"]
    and not controls["Show Tank Role Icon"], "raid controls must be available only in the editor")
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
