local profile = { hideBlizzardBuffs = true }
local value, combat, fail, writes = "1", false, false, 0
local events, messages, errors = {}, {}, {}
FoxFrames = { Print = function(_, message) messages[#messages + 1] = message end }
local addon = {
    GlobalsDB = { GetDBProfile = function() return profile end },
    Blizzard = { GetFrames = function() return {} end },
    Utils = { Log = function(_, ...) errors[#errors + 1] = { ... } end },
    DB = {},
    ClientFlavor = { isForever = true },
}
InCombatLockdown = function() return combat end
C_CVar = {
    GetCVar = function(name) assert(name == "raidFramesDisplayBuffs"); return value end,
    SetCVar = function(name, newValue)
        assert(name == "raidFramesDisplayBuffs" and not combat)
        writes = writes + 1
        if fail then error("blocked") end
        value = newValue
    end,
}
CompactUnitFrame_SetMaxBuffs = function() error("must not modify Blizzard frame fields") end
hooksecurefunc = function() error("must not hook Blizzard buff setters") end
CreateFrame = function()
    return {
        RegisterEvent = function(self, name) events[name] = self end,
        SetScript = function(self, _, callback) self.callback = callback end,
    }
end
assert(loadfile("Modules/AuraContainerPrototype.lua"))("FoxFrames", addon)
events.PLAYER_ENTERING_WORLD:callback("PLAYER_ENTERING_WORLD")
assert(writes == 0 and not FoxFrames:GetHideBlizzardBuffs(),
    "startup must preserve native preference and ignore legacy profile")
FoxFrames:SetAuraContainerSetting("hideBlizzardBuffs", true)
assert(value == "0" and FoxFrames:GetAuraContainerSetting("hideBlizzardBuffs"))
combat = true
FoxFrames:SetHideBlizzardBuffs(false)
assert(value == "0" and messages[#messages]:find("after combat", 1, true))
combat = false
events.PLAYER_REGEN_ENABLED:callback("PLAYER_REGEN_ENABLED")
assert(value == "1", "deferred false choice must restore native buff visibility")
fail = true
FoxFrames:SetHideBlizzardBuffs(true)
assert(#errors == 1 and value == "1")
fail, value = false, nil
FoxFrames:SetHideBlizzardBuffs(true)
assert(#errors == 2, "unavailable CVar must log explicitly")

local checkboxes = {}
local settings = {
    CreateHeader = function() end, CreateText = function() end,
    CreateButton = function() end, CreateDropdown = function() return {} end,
    CreateSlider = function() end,
    CreateCheckbox = function(_, _, info) checkboxes[info.key] = info end,
    CreateExpandableSection = function() return {} end,
}
LibStub = function() return settings end
addon.SettingsCommon = { AddFrameSettings = function() end }
assert(loadfile("Settings/BuffSettings.lua"))("FoxFrames", addon)
addon.BuffSettings:CreateBuffSettings({}, { prefix = "test" })
assert(next(checkboxes) == nil, "experimental settings must be hidden by default")
profile.showExperimentalBuffSettings = true
addon.BuffSettings:CreateBuffSettings({}, { prefix = "test" })
local checkbox = assert(checkboxes.Buffs_hideBlizzardBuffs)
value = "0"
assert(checkbox.get() and not checkbox.parent)
checkbox.set(false)
assert(value == "1" and not checkbox.get())
print("Blizzard buff visibility tests passed")
