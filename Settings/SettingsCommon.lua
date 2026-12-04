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
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\satin.tga",
        name = "Fox Satin",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\glow.tga",
        name = "Fox Glow",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\soft-edge.tga",
        name = "Fox Soft Edge",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\silk.tga",
        name = "Fox Silk",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\grain.tga",
        name = "Fox Grain",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\glass.tga",
        name = "Fox Glass",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-center-glow.tga",
        name = "Fox Center Glow",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-starfield.tga",
        name = "Fox Astral Starfield",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-nebula.tga",
        name = "Fox Astral Nebula",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-stardust.tga",
        name = "Fox Astral Stardust",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-milky-way.tga",
        name = "Fox Astral Milky Way",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-streaks.tga",
        name = "Fox Astral Streaks",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-clouds.tga",
        name = "Fox Astral Clouds",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\astral-star-glow.tga",
        name = "Fox Astral Star Glow",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-canopy.tga",
        name = "Fox Nature Canopy",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-water.tga",
        name = "Fox Nature Water",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-moss.tga",
        name = "Fox Nature Moss",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-wood.tga",
        name = "Fox Nature Wood Grain",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-vines.tga",
        name = "Fox Nature Vines",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\nature-fern.tga",
        name = "Fox Nature Fern",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-death-knight.tga",
        name = "Fox Class Death Knight",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-demon-hunter.tga",
        name = "Fox Class Demon Hunter",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-druid.tga",
        name = "Fox Class Druid",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-evoker.tga",
        name = "Fox Class Evoker",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-hunter.tga",
        name = "Fox Class Hunter",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-mage.tga",
        name = "Fox Class Mage",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-monk.tga",
        name = "Fox Class Monk",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-paladin.tga",
        name = "Fox Class Paladin",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-priest.tga",
        name = "Fox Class Priest",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-rogue.tga",
        name = "Fox Class Rogue",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-shaman.tga",
        name = "Fox Class Shaman",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-warlock.tga",
        name = "Fox Class Warlock",
    }, {
        path = "Interface\\AddOns\\FoxFrames\\Assets\\HealthBars\\class-warrior.tga",
        name = "Fox Class Warrior",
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
