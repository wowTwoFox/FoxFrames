local useRaidStylePartyFrames = false

rawset(_G, "EditModeManagerFrame", {
    UseRaidStylePartyFrames = function() return useRaidStylePartyFrames end,
})

assert(loadfile("Modules/BlizzardSettings.lua"))("FoxFrames", {})
assert(not BlizzardSettings:GetUseRaidStylePartyFrames())
useRaidStylePartyFrames = true
assert(BlizzardSettings:GetUseRaidStylePartyFrames(), "read the active Edit Mode setting")

print("Blizzard settings tests passed")
