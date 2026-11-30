local combat = false
rawset(_G, "InCombatLockdown", function() return combat end)
rawset(_G, "ReloadUI", function() end)

local function newAddon(name)
    local messages, events = {}, {}
    FoxFrames = {
        Print = function(_, message) messages[#messages + 1] = message end,
        RegisterEvent = function(_, event, callback) events[event] = callback end,
        UnregisterEvent = function(_, event) events[event] = nil end,
    }
    local editorFrame = {
        shown = false,
        IsShown = function(self) return self.shown end,
        IsVisible = function(self) return self.shown end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
    }
    local addon = {
        Utils = {},
        MinimapButton = { UpdateVisibility = function(self) self.updated = true end },
        PositionEditor = {
            Frame = editorFrame,
            Open = function(_, selection)
                assert(selection == "name")
                editorFrame:Show()
            end,
        },
    }
    assert(loadfile("Modules/Quickbar.lua"))(name, addon)
    return addon, events, messages
end

local function newAPI(withGroups)
    local api = { version = 1, actions = {}, groups = {} }
    function api:RegisterAction(provider, id, action)
        local key = provider .. ":" .. id
        assert(not self.actions[key], "duplicate action " .. key)
        assert(type(action.name) == "string" and action.name ~= "")
        assert(type(action.description) == "string")
        assert(type(action.onClick) == "function")
        assert(action.isAvailable == nil or type(action.isAvailable) == "function")
        assert(type(action.isActive) == "function")
        assert((action.icon ~= nil) ~= (action.atlas ~= nil))
        self.actions[key] = action
    end
    if withGroups then
        function api:RegisterGroup(provider, id, group)
            local key = provider .. ":" .. id
            assert(not self.groups[key], "duplicate group " .. key)
            for _, member in ipairs(group.actions) do
                assert(self.actions[provider .. ":" .. member], "group member must be registered")
            end
            self.groups[key] = group
        end
    end
    return api
end

local addon, events, messages = newAddon("FoxFrames")
rawset(_G, "FoxBarAPI", newAPI(true))
addon:SetupQuickbar()
addon:SetupQuickbar()
assert(not events.ADDON_LOADED and #messages == 0)
local actions = _G.FoxBarAPI.actions
assert(actions["FoxFrames:settings"])
assert(actions["FoxFrames:editPositions"])
assert(not actions["FoxFrames:toolbarOrganizer"])
local count = 0
for _ in pairs(actions) do count = count + 1 end
assert(count == 2, "FoxFrames should register settings and edit-position actions")
assert(not next(_G.FoxBarAPI.groups), "FoxFrames should not register a Quickbar group")
assert(not actions["FoxFrames:settings"].isActive())

local settingsVisible = false
rawset(_G, "SettingsPanel", { IsVisible = function() return settingsVisible end })
assert(not actions["FoxFrames:settings"].isActive())
settingsVisible = true
assert(actions["FoxFrames:settings"].isActive())
settingsVisible = false
assert(not actions["FoxFrames:settings"].isActive())
rawset(_G, "SettingsPanel", nil)

local settingsOpened = 0
FoxFrames.OpenSettings = function() settingsOpened = settingsOpened + 1 end
actions["FoxFrames:settings"].onClick()
assert(settingsOpened == 1)

local editPositions = actions["FoxFrames:editPositions"]
assert(editPositions.icon == "Interface\\AddOns\\FoxFrames\\Assets\\foxframes-blue-gold-fox.png")
assert(not editPositions.isActive() and editPositions.isAvailable())
editPositions.onClick()
assert(editPositions.isActive(), "the edit-position action should open the position editor")
editPositions.onClick()
assert(not editPositions.isActive(), "the edit-position action should close the position editor")

local settingsClosed = 0
rawset(_G, "SettingsPanel", { IsShown = function() return true end })
rawset(_G, "HideUIPanel", function() settingsClosed = settingsClosed + 1 end)
actions["FoxFrames:settings"].onClick()
assert(settingsClosed == 1)
combat = true
actions["FoxFrames:settings"].onClick()
assert(settingsOpened == 1 and settingsClosed == 1 and #messages == 1,
    "combat must block the settings shortcut and report why")
assert(not editPositions.isAvailable(), "the editor action must be unavailable during combat")
editPositions.onClick()
assert(not editPositions.isActive() and #messages == 2,
    "combat must block the editor shortcut and report why")
combat = false
rawset(_G, "SettingsPanel", nil)

rawset(_G, "FoxBarAPI", nil)
addon, events, messages = newAddon("FoxFramesDev")
addon:SetupQuickbar()
assert(events.ADDON_LOADED and #messages == 0, "Quickbar is optional")
events.ADDON_LOADED("ADDON_LOADED", "AnotherAddon")
assert(events.ADDON_LOADED, "unrelated addons must not trigger registration")
rawset(_G, "FoxBarAPI", newAPI(true))
events.ADDON_LOADED("ADDON_LOADED", "FoxBar")
assert(not events.ADDON_LOADED)
assert(addon.MinimapButton.updated, "late FoxBar loading should update minimap visibility")
assert(_G.FoxBarAPI.actions["FoxFramesDev:settings"])
assert(_G.FoxBarAPI.actions["FoxFramesDev:editPositions"])
assert(_G.FoxBarAPI.actions["FoxFramesDev:editPositions"].icon
    == "Interface\\AddOns\\FoxFramesDev\\Assets\\foxframes-blue-gold-fox.png")
assert(not _G.FoxBarAPI.actions["FoxFramesDev:toolbarOrganizer"])
assert(not next(_G.FoxBarAPI.groups), "late registration should remain standalone")

rawset(_G, "FoxBarAPI", newAPI(false))
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
assert(_G.FoxBarAPI.actions["FoxFrames:settings"])
assert(_G.FoxBarAPI.actions["FoxFrames:editPositions"])
assert(not next(_G.FoxBarAPI.groups))
assert(#messages == 0 and not events.ADDON_LOADED, "older Quickbar versions must remain supported")

rawset(_G, "FoxBarAPI", { version = 2 })
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
assert(#messages == 1 and not events.ADDON_LOADED, "unsupported APIs must be reported")

rawset(_G, "FoxBarAPI", nil)
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
events.ADDON_LOADED("ADDON_LOADED", "FoxBar")
assert(#messages == 1 and not events.ADDON_LOADED, "a missing API after load must be reported")

print("Quickbar integration tests passed")
