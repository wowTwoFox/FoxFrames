local addonName, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local registered = false
local actionNames = {
    {
        id = "settings",
        name = "FoxFrames Settings",
        description = "Open or close the FoxFrames settings.",
        icon = "Interface\\Icons\\INV_Misc_Gear_02",
        onClick = function()
            if InCombatLockdown() then
                FF:Print("FoxFrames settings cannot be opened or closed during combat.")
            elseif SettingsPanel and SettingsPanel:IsShown() then
                HideUIPanel(SettingsPanel)
            else
                FF:OpenSettings()
            end
        end,
        isActive = function() return SettingsPanel and SettingsPanel:IsVisible() end,
    },
}

local function RegisterActions()
    if registered then return true end

    local api = _G.FoxFramesQuickbarAPI
    if not api then return false end
    if api.version ~= 1 or type(api.RegisterAction) ~= "function" then
        FF:Print("FoxFrames Quickbar has an unsupported API version; shortcuts were not registered.")
        return true
    end

    for _, definition in ipairs(actionNames) do
        api:RegisterAction(addonName, definition.id, {
            name = definition.name,
            description = definition.description,
            icon = definition.icon,
            onClick = definition.onClick,
            isActive = definition.isActive,
        })
    end
    registered = true
    return true
end

function addon:SetupQuickbar()
    if RegisterActions() then return end
    FF:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
        if loadedAddon == "FoxFramesQuickbar" then
            FF:UnregisterEvent("ADDON_LOADED")
            if not RegisterActions() then
                FF:Print("FoxFrames Quickbar loaded without its API; shortcuts were not registered.")
            end
        end
    end)
end
