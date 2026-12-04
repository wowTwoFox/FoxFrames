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

function Quickbar:TogglePositionEditor()
    if InCombatLockdown() then
        FF:Print("FoxFrames position editor cannot be opened or closed during combat.")
    elseif addon.PositionEditor and type(addon.PositionEditor.Open) == "function" then
        if addon.PositionEditor.Frame and addon.PositionEditor.Frame:IsShown()
            and addon.PositionEditor.activeTab == "positions" then
            addon.PositionEditor.Frame:Hide()
        else
            addon.PositionEditor:Open("name")
        end
    else
        FF:Print("FoxFrames position editor is unavailable.")
    end
end

local actionNames = {
    {
        id = "editPositions",
        name = "FoxFrames Edit Positions",
        description = "Open or close the FoxFrames position editor.",
        icon = "Interface\\AddOns\\" .. addonName .. "\\Assets\\foxframes-health-mana-bars.png",
        onClick = function() Quickbar:TogglePositionEditor() end,
        isAvailable = function() return not InCombatLockdown() end,
        isActive = function()
            return addon.PositionEditor and addon.PositionEditor.Frame
                and addon.PositionEditor.Frame:IsVisible() and addon.PositionEditor.activeTab == "positions"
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
        if loadedAddon == "FoxBar" or loadedAddon == "FoxBarDev" then
            FF:UnregisterEvent("ADDON_LOADED")
            if not RegisterActions() then
                FF:Print("FoxBar loaded without its API; shortcuts were not registered.")
            end
            addon.MinimapButton:Initialize()
            addon.MinimapButton:UpdateVisibility()
        end
    end)
end
