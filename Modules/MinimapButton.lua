local addonName, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local MinimapButton = {}
addon.MinimapButton = MinimapButton

function MinimapButton:Initialize()
    local global = addon.GlobalsDB.db.global
    if self.dbIcon then return end

    local broker = LibStub:GetLibrary("LibDataBroker-1.1")
    local dbIcon = LibStub:GetLibrary("LibDBIcon-1.0")
    global.minimap.hide = not (FF:IsEnabled() and self:GetShowPreference())
    local dataObject = broker:NewDataObject(addonName, {
        type = "launcher",
        text = "FoxFrames",
        icon = "Interface\\AddOns\\" .. addonName .. "\\Assets\\foxframes-minimap.png",
        OnClick = function(_, button)
            if button == "LeftButton" then addon.Quickbar:TogglePositionEditor() end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:SetText("FoxFrames")
            tooltip:AddLine("Click to toggle Edit Positions. Drag to move.", 1, 1, 1)
        end,
    })
    dbIcon:Register(addonName, dataObject, global.minimap)
    self.dbIcon = dbIcon
end

function MinimapButton:GetShowPreference()
    local value = rawget(addon.GlobalsDB.db.global, "showMinimapButton")
    if value == nil then return not addon.Quickbar:IsAvailable() end
    return value
end

function MinimapButton:UpdateVisibility()
    if not self.dbIcon then return end
    local global = addon.GlobalsDB.db.global
    local shouldShow = FF:IsEnabled() and self:GetShowPreference()
    global.minimap.hide = not shouldShow
    if shouldShow then
        self.dbIcon:Show(addonName)
    else
        self.dbIcon:Hide(addonName)
    end
end

function MinimapButton:Hide()
    if self.dbIcon then
        addon.GlobalsDB.db.global.minimap.hide = true
        self.dbIcon:Hide(addonName)
    end
end
