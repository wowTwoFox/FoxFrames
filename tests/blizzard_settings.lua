local useRaidStylePartyFrames = false

rawset(_G, "EditModeManagerFrame", {
    UseRaidStylePartyFrames = function() return useRaidStylePartyFrames end,
})

assert(loadfile("Modules/BlizzardSettings.lua"))("FoxFrames", {})
assert(not BlizzardSettings:GetUseRaidStylePartyFrames())
useRaidStylePartyFrames = true
assert(BlizzardSettings:GetUseRaidStylePartyFrames(), "read the active Edit Mode setting")

local cvars = {
    raidFramesDisplayPowerBars = "1",
    raidFramesDisplayOnlyHealerPowerBars = "0",
}
local refuseWrites = false
rawset(_G, "C_CVar", {
    GetCVar = function(name) return cvars[name] end,
    SetCVar = function(name, value) if not refuseWrites then cvars[name] = value end end,
})
assert(BlizzardSettings:GetResourceBarSetting(false) and not BlizzardSettings:GetResourceBarSetting(true))
assert(BlizzardSettings:SetResourceBarSetting(true, true) and cvars.raidFramesDisplayOnlyHealerPowerBars == "1")
assert(BlizzardSettings:SetResourceBarSetting(false, false) and cvars.raidFramesDisplayPowerBars == "0"
    and cvars.raidFramesDisplayOnlyHealerPowerBars == "1", "turning bars off must preserve healer-only preference")
refuseWrites = true
assert(not BlizzardSettings:SetResourceBarSetting(false, true), "rejected Blizzard writes must be reported")
refuseWrites = false
rawset(_G, "InCombatLockdown", function() return true end)
assert(not BlizzardSettings:SetResourceBarSetting(false, true) and cvars.raidFramesDisplayPowerBars == "0",
    "resource bar changes must not run in combat")
rawset(_G, "InCombatLockdown", nil)
cvars.raidFramesDisplayPowerBars = nil
assert(BlizzardSettings:GetResourceBarSetting(false) == nil
    and not BlizzardSettings:CanSetResourceBarSetting(false)
    and not BlizzardSettings:SetResourceBarSetting(false, true), "unavailable settings must not be writable")
rawset(_G, "C_CVar", nil)
assert(not BlizzardSettings:CanSetResourceBarSetting(true), "missing CVar APIs must be reported as unavailable")

print("Blizzard settings tests passed")
