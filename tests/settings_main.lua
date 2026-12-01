local buttons, checkboxes = {}, {}
local categories, rows, sections = {}, {}, {}
local warnings = {}
local partyControls = {}
local function AddRow(category, key)
    rows[category] = rows[category] or {}
    table.insert(rows[category], key)
end

local textureToggle, textureDropdown
local customTextureEnabled = false
local quickbarAvailable = false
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
    CreateExpandableSection = function(_, category, info)
        AddRow(category, "Section: " .. info.name)
        local section = { name = info.name, expanded = info.expanded }
        sections[#sections + 1] = section
        return section
    end,
    CreateButton = function(_, category, info)
        buttons[info.text] = info
        AddRow(category, info.text)
    end,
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
FoxFrames = {}
local addon
addon = {
    Utils = {},
    Quickbar = { IsAvailable = function() return quickbarAvailable end },
    GlobalsDB = { db = { global = { showMinimapButton = true } } },
    MinimapButton = {
        GetShowPreference = function()
            local value = rawget(addon.GlobalsDB.db.global, "showMinimapButton")
            if value == nil then return not quickbarAvailable end
            return value
        end,
        UpdateVisibility = function(self) self.updated = true end,
    },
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
        AddFrameSettings = function(_, category, info)
            for _, key in ipairs({ "anchorTarget", "position", "positionOffset", "align", "alignOffset" }) do
                AddRow(category, info.path .. "." .. key)
            end
        end,
        AddInsidePlacementSettings = function(_, category, info)
            assert(info.expandWith.name == "Placement")
            assert((info.allowNameAnchor == true) == (info.path == "profile.partyFrame.statusText"))
            AddRow(category, info.path .. ".placementMode")
            AddRow(category, info.path .. ".anchorTarget")
            AddRow(category, info.path .. ".inside.position")
            AddRow(category, info.path .. ".inside.align")
            AddRow(category, info.path .. ".inside.verticalPadding")
            AddRow(category, info.path .. ".inside.horizontalPadding")
            if info.allowNameAnchor then
                AddRow(category, info.path .. ".outside.position")
                AddRow(category, info.path .. ".outside.align")
                AddRow(category, info.path .. ".outside.verticalPadding")
                AddRow(category, info.path .. ".outside.horizontalPadding")
            end
        end,
        AddTextSettings = function(_, category, info)
            assert(info.expandWith.name == "Text")
            AddRow(category, info.path .. ".fontScale")
            AddRow(category, info.path .. ".opacity")
        end,
        AddColorSettings = function(_, category, info)
            assert(info.expandWith.name == "Text")
            assert(info.modeValues.DEFAULT == "Default" and info.modeValues.CLASS == "Class Color"
                and info.modeValues.CUSTOM == "Custom")
            AddRow(category, info.modePath)
        end,
        CreateCheckbox = function(_, category, info)
            AddRow(category, info.path)
            if info.path:match("^profile%.partyFrame%.") then partyControls[info.path] = info end
            if info.path == "profile.partyFrame.healthBar.useCustomTexture" then
                textureToggle = {}
                return textureToggle
            end
        end,
        CreateDropdown = function(_, category, info) AddRow(category, info.path) end,
        CreateSlider = function() end,
    },
    ProfileSettings = { CreateProfilesSettings = function() end },
}
addon.PositionEditor = {
    Open = function(_, selection) addon.positionEditorSelection = selection end,
}
local usesRaidStyle = false
BlizzardSettings = { GetUseRaidStylePartyFrames = function() return usesRaidStyle end }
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
assert(loadfile("Settings/Settings.lua"))("FoxFrames", addon)
FoxFrames:SetupOptions()
local expectedRows = {
    "General",
    "ShowMinimapButton",
    "Player Frame",
    "profile.playerFrame.showType",
    "Party Frames",
    "FoxFrames_SettingsWarningTemplate",
    "profile.partyFrame.showInSolo",
    "profile.partyFrame.showTitle",
    "profile.partyFrame.allowAnyAnchoring",
    "Edit Positions",
    "Name Text",
    "Section: Placement",
    "profile.partyFrame.name.placementMode",
    "profile.partyFrame.name.anchorTarget",
    "profile.partyFrame.name.inside.position",
    "profile.partyFrame.name.inside.align",
    "profile.partyFrame.name.inside.verticalPadding",
    "profile.partyFrame.name.inside.horizontalPadding",
    "Section: Text",
    "profile.partyFrame.name.fontScale",
    "profile.partyFrame.name.opacity",
    "profile.partyFrame.name.colorMode",
    "Status Text",
    "Section: Placement",
    "profile.partyFrame.statusText.placementMode",
    "profile.partyFrame.statusText.anchorTarget",
    "profile.partyFrame.statusText.inside.position",
    "profile.partyFrame.statusText.inside.align",
    "profile.partyFrame.statusText.inside.verticalPadding",
    "profile.partyFrame.statusText.inside.horizontalPadding",
    "profile.partyFrame.statusText.outside.position",
    "profile.partyFrame.statusText.outside.align",
    "profile.partyFrame.statusText.outside.verticalPadding",
    "profile.partyFrame.statusText.outside.horizontalPadding",
    "Section: Text",
    "profile.partyFrame.statusText.fontScale",
    "profile.partyFrame.statusText.opacity",
    "profile.partyFrame.statusText.colorMode",
    "Raid Frames",
    "UseClassColors",
    "profile.partyFrame.healthBar.useCustomTexture",
    "HealthBarTexture",
    "profile.partyFrame.roleIcons.showTankRoleIcon",
    "profile.partyFrame.roleIcons.showHealerRoleIcon",
    "profile.partyFrame.roleIcons.showDPSRoleIcon",
}
local rootRows = rows[FoxFrames._rootCategory]
assert(#rootRows == #expectedRows, "party controls must appear on the main settings page")
for index, expected in ipairs(expectedRows) do
    assert(rootRows[index] == expected, "expected " .. expected .. " at root row " .. index)
end
assert(#sections == 4 and sections[1].expanded == false and sections[2].expanded == false
    and sections[3].expanded == false and sections[4].expanded == false)
assert(textureToggle and textureDropdown.parent == textureToggle and not textureDropdown.parentCheck())
customTextureEnabled = true
assert(textureDropdown.parentCheck(), "the texture picker should require the custom texture toggle")
assert(not buttons["Open Aura Buff Organizer"])
assert(not buttons["Open Toolbar Organizer"] and not checkboxes.ShowToolbar)
local minimapSetting = assert(checkboxes.ShowMinimapButton)
assert(minimapSetting.get())
minimapSetting.set(false)
assert(not minimapSetting.get() and addon.MinimapButton.updated)
assert(#categories == 0, "party and experimental buffs must not create separate categories")
assert(#warnings == 1 and warnings[1].category == FoxFrames._rootCategory)
buttons["Edit Positions"].click()
assert(addon.positionEditorSelection == "name", "the settings button must open the position editor")
local warning = warnings[1].initializer
assert(warning.template == "FoxFrames_SettingsWarningTemplate")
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
local invoked = {}
FoxFrames.ShowPartyFrameIfNeeded = function() invoked.showInSolo = true end
FoxFrames.ShowPartyFrameTitleIfNeeded = function() invoked.showTitle = true end
FoxFrames.SetAllowAnyAnchoring = function() invoked.allowAnyAnchoring = true end
for _, key in ipairs({ "showInSolo", "showTitle", "allowAnyAnchoring" }) do
    local control = assert(partyControls["profile.partyFrame." .. key])
    assert(not control.isEnabled and not control.parentCheck, "do not gate Party controls on the layout")
    assert(control.prefix == "FoxFrames_PartyFrame_", "moving the controls must preserve their setting identifiers")
    control.onChanged()
    assert(invoked[key], "the moved control must retain its update callback")
end
checkboxes.ShowMinimapButton = nil
quickbarAvailable = true
FoxFrames:SetupOptions()
local foxBarMinimapSetting = assert(checkboxes.ShowMinimapButton,
    "FoxBar should not suppress the minimap setting")
assert(not foxBarMinimapSetting.default and not foxBarMinimapSetting.get(),
    "FoxBar should default the minimap setting off without overriding the saved preference")
foxBarMinimapSetting.set(true)
assert(foxBarMinimapSetting.get() and addon.MinimapButton.updated,
    "the minimap setting should remain usable when FoxBar is available")
print("Main settings tests passed")
