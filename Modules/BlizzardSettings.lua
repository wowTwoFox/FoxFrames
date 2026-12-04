local Object = {}
Object.__index = Object -- When a key is missing, look in BlizzardSettings

function Object:New()
    local instance = setmetatable({}, Object)
    return instance
end

function Object:GetUseRaidStylePartyFrames()
    if not (EditModeManagerFrame and type(EditModeManagerFrame.UseRaidStylePartyFrames) == "function") then
        return false
    end
    return EditModeManagerFrame:UseRaidStylePartyFrames() == true
end

function Object:IsEditModeActive()
    return EditModeManagerFrame and EditModeManagerFrame.editModeActive == true
end

function Object:OpenRaidStylePartyFramesSetup()
    if InCombatLockdown and InCombatLockdown() then
        FoxFrames:Print("Leave combat before opening Edit Mode to enable raid-style party frames.")
    elseif not EditModeManagerFrame then
        FoxFrames:Print("Edit Mode is unavailable.")
    else
        ShowUIPanel(EditModeManagerFrame)
    end
end

function Object:GetClassColorSetting()
    -- Check if the CompactRaidFrame setting exists
    if CompactRaidFrameManager and CompactRaidFrameManager.displayClassColor ~= nil then
        return CompactRaidFrameManager.displayClassColor
    end

    -- Fallback to CVar if available
    local cvar = GetCVar("raidFramesDisplayClassColor")
    if cvar then
        return cvar == "1"
    end

    return false
end

-- Set the built-in class color setting
function Object:SetClassColorSetting(enabled)
    -- Set through the manager if possible
    if CompactRaidFrameManager then
        CompactRaidFrameManager_SetSetting("DisplayClassColor", enabled and "1" or "0")
    end

    -- Also try setting the CVar
    if GetCVar("raidFramesDisplayClassColor") then
        SetCVar("raidFramesDisplayClassColor", enabled and "1" or "0")
    end
end

local function ResourceBarCVar(healersOnly)
    return healersOnly and "raidFramesDisplayOnlyHealerPowerBars" or "raidFramesDisplayPowerBars"
end

function Object:GetResourceBarSetting(healersOnly)
    if not C_CVar or type(C_CVar.GetCVar) ~= "function" then return nil end
    local value = C_CVar.GetCVar(ResourceBarCVar(healersOnly))
    if value == "1" then return true end
    if value == "0" then return false end
    return nil
end

function Object:CanSetResourceBarSetting(healersOnly)
    return C_CVar and type(C_CVar.SetCVar) == "function" and self:GetResourceBarSetting(healersOnly) ~= nil
end

function Object:SetResourceBarSetting(healersOnly, enabled)
    if type(enabled) ~= "boolean" or (InCombatLockdown and InCombatLockdown())
        or not self:CanSetResourceBarSetting(healersOnly) then return false end
    C_CVar.SetCVar(ResourceBarCVar(healersOnly), enabled and "1" or "0")
    return self:GetResourceBarSetting(healersOnly) == enabled
end

BlizzardSettings = Object:New()
