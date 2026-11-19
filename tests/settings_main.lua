local buttons, checkboxes = {}, {}
local categories, buffSettings, rows = {}, {}, {}
local showBuffs = false
local warnings = {}
local function AddRow(category, key)
    rows[category] = rows[category] or {}
    table.insert(rows[category], key)
end

local textureToggle, textureDropdown
local customTextureEnabled = false
local settingsLib = {
    CreateRootCategory = function(_, name)
        assert(name == "Fox Frames")
        return {}
    end,
    CreateCategory = function(_, parent, name)
        local category = { parent = parent, name = name }
        categories[#categories + 1] = category
        return category
    end,
    CreateHeader = function(_, category, info) AddRow(category, info.name) end,
    CreateText = function() end,
    CreateExpandableSection = function() return {} end,
    CreateButton = function(_, _, info) buttons[info.text] = info end,
    CreateCheckbox = function(_, category, info)
        checkboxes[info.key] = info
        AddRow(category, info.key)
    end,
    CreateScrollDropdown = function(_, category, info)
        AddRow(category, info.key)
        textureDropdown = info
    end,
}
rawset(_G, "LibStub", function() return settingsLib end)
FoxFrames = { AreExperimentalBuffSettingsShown = function() return showBuffs end }
local addon = {
    Utils = {},
    DB = {
        PLAYER_FRAME_SHOW_TYPES = { ALWAYS = "always", SOLO = "solo", NEVER = "never" },
        DEFAULT_SETTINGS = { partyFrame = {} },
        storage = {
            GetBooleanAtPath = function(_, path)
                assert(path == "profile.partyFrame.healthBar.useCustomTexture")
                return customTextureEnabled
            end,
        },
    },
    SettingsCommon = {
        GetTextures = function() return { { path = "texture" } } end,
        AddFrameSettings = function() end,
        AddTextSettings = function() end,
        CreateCheckbox = function(_, category, info)
            AddRow(category, info.path)
            if info.path == "profile.partyFrame.healthBar.useCustomTexture" then
                textureToggle = {}
                return textureToggle
            end
        end,
        CreateDropdown = function(_, category, info) AddRow(category, info.path) end,
        CreateSlider = function() end,
    },
    ProfileSettings = { CreateProfilesSettings = function() end },
    FrameSettings = { CreatePartySettings = function() end, CreateRaidSettings = function() end },
    BuffSettings = { CreateBuffSettings = function(_, category, options)
        buffSettings[#buffSettings + 1] = { category = category, prefix = options.prefix }
    end },
}
assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:SetupOptions()
local expectedRows = {
    "Player Frame",
    "profile.playerFrame.showType",
    "Raid Frames",
    "UseClassColors",
    "profile.partyFrame.healthBar.useCustomTexture",
    "HealthBarTexture",
    "profile.partyFrame.roleIcons.showTankRoleIcon",
    "profile.partyFrame.roleIcons.showHealerRoleIcon",
    "profile.partyFrame.roleIcons.showDPSRoleIcon",
}
local rootRows = rows[FoxFrames._rootCategory]
assert(#rootRows == #expectedRows, "only show Player Frame and Raid Frames settings on the root page")
for index, expected in ipairs(expectedRows) do
    assert(rootRows[index] == expected, "expected " .. expected .. " at root row " .. index)
end
assert(textureToggle and textureDropdown.parent == textureToggle and not textureDropdown.parentCheck())
customTextureEnabled = true
assert(textureDropdown.parentCheck(), "the texture picker should require the custom texture toggle")
assert(not buttons["Open Dot Buff Organizer"])
assert(not buttons["Open Toolbar Organizer"] and not checkboxes.ShowToolbar)
assert(#categories == 0 and #buffSettings == 0, "hidden buffs must not create an empty settings category")
showBuffs = true
FoxFrames:SetupOptions()
assert(#categories == 1 and categories[1].name == "Buffs (Experimental)")
assert(categories[1].parent == FoxFrames._rootCategory)
assert(#buffSettings == 1 and buffSettings[1].category == categories[1]
    and buffSettings[1].prefix == "FoxFrames_ExperimentalBuffs_",
    "buff controls must be registered under their own category")

local usesRaidStyle = false
BlizzardSettings = { GetUseRaidStylePartyFrames = function() return usesRaidStyle end }
addon.DB.storage = {
    ValidatePathExists = function() end,
    GetDefaultAtPath = function() return false end,
}
addon.SettingsCommon.GROWTH_DIRECTION_LABELS = {}
addon.SettingsCommon.AddColorSettings = function() end
local partyControls = {}
addon.SettingsCommon.CreateCheckbox = function(_, _, info) partyControls[info.path] = info end
rawset(_G, "CreateFromMixins", function() return {} end)
rawset(_G, "Settings", {
    CreateElementInitializer = function(template, data)
        return {
            template = template,
            data = data,
            AddShownPredicate = function(self, predicate) self.isShown = predicate end,
        }
    end,
    RegisterInitializer = function(category, initializer)
        warnings[#warnings + 1] = { category = category, initializer = initializer }
        AddRow(category, initializer.template)
    end,
})
assert(loadfile("Components/Settings/SettingsRow.lua"))("FoxFrames", addon)
assert(loadfile("Settings/FrameSettings.lua"))("FoxFrames", addon)
addon.FrameSettings:CreatePartySettings(FoxFrames._rootCategory, { prefix = "FoxFrames_PartyFrame_" })

assert(#warnings == 1 and warnings[1].category.name == "Party")
local warning = warnings[1].initializer
assert(warning.template == "FoxFrames_SettingsWarningTemplate")
local partyRows = rows[warnings[1].category]
assert(partyRows[1] == warning.template and partyRows[2] == "Frame Settings",
    "show the warning above the first Party section")
local function FontString()
    return {
        SetText = function(self, text) self.text = text end,
        GetText = function(self) return self.text end,
        SetPoint = function(self, ...) self.point = { ... } end,
        SetWidth = function(self, width) self.width = width end,
        SetWordWrap = function(self, enabled) self.wrap = enabled end,
    }
end
local row = setmetatable({
    Title = FontString(),
    Body = FontString(),
    width = 1,
    GetWidth = function(self) return self.width end,
}, { __index = FoxFrames_SettingsWarningMixin })
row:Init(warning)
assert(row.Title.text:find("^Warning:") and row.Body.wrap)
assert(row.Title.point[1] == "TOPLEFT" and row.Title.point[2] == row and row.Title.point[3] == "TOPLEFT"
    and row.Title.point[4] == 7 and row.Title.point[5] == -8,
    "align with section titles without changing the vertical spacing")
assert(row.Body.width == nil, "ignore the template's placeholder width")
row.width = 600
row:UpdateTextWidth()
assert(row.Title.width == 593 and row.Body.width == 593, "use the full width after the section title inset")
row.width = 300
row:UpdateTextWidth()
assert(row.Title.width == 293 and row.Body.width == 293, "wrap within the resized row")
assert(row:NarrationGetName():find("Show In Solo still works", 1, true))
assert(warning.isShown(), "warn when the active layout uses standard party frames")
usesRaidStyle = true
assert(not warning.isShown(), "hide the warning when the active layout uses raid-style party frames")
for _, key in ipairs({ "showInSolo", "showTitle", "allowAnyAnchoring" }) do
    local control = assert(partyControls["profile.partyFrame." .. key])
    assert(not control.isEnabled and not control.parentCheck, "do not gate Party controls on the layout")
end
print("Main settings tests passed")
