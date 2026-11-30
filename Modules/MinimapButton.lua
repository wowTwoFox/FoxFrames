local addonName, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")
local MinimapButton = {}
addon.MinimapButton = MinimapButton

function MinimapButton:Initialize()
    if self.dbIcon or addon.Quickbar:IsAvailable() then return end

    local broker = LibStub:GetLibrary("LibDataBroker-1.1")
    local dbIcon = LibStub:GetLibrary("LibDBIcon-1.0")
    local global = addon.GlobalsDB.db.global
    global.minimap.hide = not (FF:IsEnabled() and global.showMinimapButton)
    local dataObject = broker:NewDataObject(addonName, {
        type = "launcher",
        text = "FoxFrames",
        icon = "Interface\\AddOns\\" .. addonName .. "\\Assets\\foxframes-blue-gold-fox.png",
        OnClick = function(_, button)
            if button == "LeftButton" then addon.Quickbar:ToggleSettings() end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:SetText("FoxFrames")
            tooltip:AddLine("Click to toggle Settings. Drag to move.", 1, 1, 1)
        end,
    })
    dbIcon:Register(addonName, dataObject, global.minimap)
    self.dbIcon = dbIcon
end

function MinimapButton:UpdateVisibility()
    if not self.dbIcon then return end
    local global = addon.GlobalsDB.db.global
    local shouldShow = FF:IsEnabled() and global.showMinimapButton and not addon.Quickbar:IsAvailable()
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
