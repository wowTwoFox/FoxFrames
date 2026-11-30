local addonName, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local registered = false
local Quickbar = {}
addon.Quickbar = Quickbar

function Quickbar:IsAvailable()
    local api = _G.FoxBarAPI
    return type(api) == "table" and api.version == 1
        and type(api.RegisterAction) == "function"
end

function Quickbar:ToggleSettings()
    if InCombatLockdown() then
        FF:Print("FoxFrames settings cannot be opened or closed during combat.")
    elseif SettingsPanel and SettingsPanel:IsShown() then
        HideUIPanel(SettingsPanel)
    else
        FF:OpenSettings()
    end
end

local actionNames = {
    {
        id = "settings",
        name = "FoxFrames Settings",
        description = "Open or close the FoxFrames settings.",
        icon = "Interface\\Icons\\INV_Misc_Gear_02",
        onClick = function() Quickbar:ToggleSettings() end,
        isActive = function() return SettingsPanel and SettingsPanel:IsVisible() end,
    },
    {
        id = "editPositions",
        name = "FoxFrames Edit Positions",
        description = "Open or close the FoxFrames position editor.",
        icon = "Interface\\AddOns\\" .. addonName .. "\\Assets\\foxframes-blue-gold-fox.png",
        onClick = function()
            if InCombatLockdown() then
                FF:Print("FoxFrames position editor cannot be opened or closed during combat.")
            elseif addon.PositionEditor and type(addon.PositionEditor.Open) == "function" then
                if addon.PositionEditor.Frame and addon.PositionEditor.Frame:IsShown() then
                    addon.PositionEditor.Frame:Hide()
                else
                    addon.PositionEditor:Open("name")
                end
            else
                FF:Print("FoxFrames position editor is unavailable.")
            end
        end,
        isAvailable = function() return not InCombatLockdown() end,
        isActive = function()
            return addon.PositionEditor and addon.PositionEditor.Frame
                and addon.PositionEditor.Frame:IsVisible()
        end,
    },
}

local function RegisterActions()
    if registered then return true end

    local api = _G.FoxBarAPI
    if not api then return false end
    if not Quickbar:IsAvailable() then
        FF:Print("FoxBar has an unsupported API version; shortcuts were not registered.")
        return true
    end

    for _, definition in ipairs(actionNames) do
        api:RegisterAction(addonName, definition.id, {
            name = definition.name,
            description = definition.description,
            icon = definition.icon,
            onClick = definition.onClick,
            isAvailable = definition.isAvailable,
            isActive = definition.isActive,
        })
    end
    registered = true
    return true
end

function addon:SetupQuickbar()
    if RegisterActions() then return end
    FF:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
        if loadedAddon == "FoxBar" then
            FF:UnregisterEvent("ADDON_LOADED")
            if not RegisterActions() then
                FF:Print("FoxBar loaded without its API; shortcuts were not registered.")
            end
            addon.MinimapButton:UpdateVisibility()
        end
    end)
end
