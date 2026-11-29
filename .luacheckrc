std = "lua51"
unused_args = false
max_line_length = false
exclude_files = { "Libs/**" }

-- Unused `self` and the unused addon name from `local addonName, addon = ...` are common and harmless.
ignore = { "212/self", "211/addonName" }

globals = {
    "FoxFrames",
    "BlizzardSettings",
    "StaticPopupDialogs",
    "FoxFramesDB",
    "FoxFramesGlobalsDB",
    "PartyFrame",
    "CompactRaidFrameContainer",
    "FoxFrames_SettingsFlowMixin",
    "FoxFrames_SettingsRowMixin",
    "FoxFrames_SettingsWarningMixin",
}

read_globals = {
    "FoxAuras",
    "issecretvalue",
    "C_UnitAuras",
    "C_CurveUtil",
    "C_StringUtil",
    "C_Secrets",
    "C_SpellBook",
    "GetSpecialization",
    "GetSpecializationInfo",
    "GetCursorPosition",
    "CooldownViewerDraggedItem_Pickup",
    "CooldownViewerDraggedItem_Clear",
    "ButtonFrameTemplate_HideButtonBar",
    "IsPlayerSpell",
    "AnchorUtil",
    "C_Spell",
    "ColorPickerFrame",
    "MenuUtil",
    "UIParent",
    "NUM_CHAT_WINDOWS",
    "GetChatWindowInfo",
    "ChatFontNormal",
    "LibStub",
    "C_AddOns", "C_ClassColor", "C_EditMode", "C_PvP", "C_Timer", "C_UnitAuras",
    "CompactPartyFrame", "CompactRaidFrameManager", "CompactRaidFrameManager_SetSetting",
    "DEFAULT_CHAT_FRAME", "EditModeManagerFrame", "Enum", "EventRegistry", "PlayerFrame", "RAID_CLASS_COLORS",
    "Settings", "SettingsInbound", "SettingsPanel", "HideUIPanel", "ShowUIPanel",
    "StaticPopup_Show",
    "CreateMinimalSliderFormatter", "MinimalSliderWithSteppersMixin",
    "GetAddOnMetadata", "GetBuildInfo", "GetCVar", "GetTime", "SetCVar",
    "InCombatLockdown", "IsInGroup", "IsInRaid",
    "UnitClass", "UnitGroupRolesAssigned", "UnitIsUnit", "UnitName", "UnitNameUnmodified",
    "GetMicroIconForRole", "GetTexCoordsForRole",
    "CreateColor", "STANDARD_TEXT_FONT", "CreateFrame", "CreateFromMixins", "GameTooltip", "Mixin", "SettingsListElementMixin", "date",
    "debugstack", "hooksecurefunc", "issecretvalue", "securecallfunction", "wipe",
}
