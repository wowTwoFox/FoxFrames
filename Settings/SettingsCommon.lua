local _, addon = ...

local SettingsCommon = {}
addon.SettingsCommon = SettingsCommon

function SettingsCommon:GetTextures()
    return {{
        path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
        name = "Raid",
    }, {
        path = "Interface\\Buttons\\WHITE8X8",
        name = "Flat",
    }}
end

function SettingsCommon:RefreshSettingsLayout()
    if SettingsInbound and SettingsInbound.RepairDisplay then
        SettingsInbound.RepairDisplay()
        return
    end
    if SettingsPanel and SettingsPanel.RepairDisplay then
        SettingsPanel:RepairDisplay()
        return
    end
end

return SettingsCommon
