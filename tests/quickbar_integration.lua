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
        Show = function(self)
            self.shown = true
            if self.onVisibility then self.onVisibility() end
        end,
        Hide = function(self)
            self.shown = false
            if self.onVisibility then self.onVisibility() end
        end,
    }
    local addon = {
        Utils = {},
        MinimapButton = {
            Initialize = function(self) self.initialized = true end,
            UpdateVisibility = function(self) self.updated = true end,
        },
        PositionEditor = {
            Frame = editorFrame,
            Open = function(self, selection)
                assert(selection == "name")
                self.activeTab = "positions"
                editorFrame:Show()
            end,
        },
    }
    assert(loadfile("Modules/Quickbar.lua"))(name, addon)
    editorFrame.onVisibility = function() addon.Quickbar:UpdateActive() end
    return addon, events, messages
end

local function newAPI(withGroups)
    local api = { version = 2, actions = {}, groups = {}, active = {} }
    function api:RegisterAction(provider, id, action)
        local key = provider .. ":" .. id
        assert(not self.actions[key], "duplicate action " .. key)
        assert(type(action.name) == "string" and action.name ~= "")
        assert(type(action.description) == "string")
        assert(type(action.onClick) == "function")
        assert(action.isAvailable == nil or type(action.isAvailable) == "function")
        assert(action.isActive == nil)
        assert((action.icon ~= nil) ~= (action.atlas ~= nil))
        self.actions[key] = action
    end
    function api:SetActionActive(provider, id, active)
        self.active[provider .. ":" .. id] = active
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
assert(not actions["FoxFrames:settings"], "the Settings shortcut must not be registered")
assert(actions["FoxFrames:editPositions"])
assert(not actions["FoxFrames:toolbarOrganizer"])
local count = 0
for _ in pairs(actions) do count = count + 1 end
assert(count == 1, "FoxFrames should register only the edit-position action")
assert(not next(_G.FoxBarAPI.groups), "FoxFrames should not register a Quickbar group")

local editPositions = actions["FoxFrames:editPositions"]
local active = _G.FoxBarAPI.active
assert(editPositions.name == "FoxFrames Editor", "the shortcut should use the editor name")
assert(editPositions.icon == "Interface\\AddOns\\FoxFrames\\Assets\\foxframes-health-mana-bars.png")
assert(not active["FoxFrames:editPositions"] and editPositions.isAvailable())
editPositions.onClick()
assert(active["FoxFrames:editPositions"], "the edit-position action should open the position editor")
addon.PositionEditor.activeTab = "settings"
addon.Quickbar:UpdateActive()
assert(not active["FoxFrames:editPositions"], "the settings tab must not mark the position editor action active")
editPositions.onClick()
assert(active["FoxFrames:editPositions"], "the action should switch from settings to the position editor")
editPositions.onClick()
assert(not active["FoxFrames:editPositions"], "the edit-position action should close the position editor")

combat = true
assert(not editPositions.isAvailable(), "the editor action must be unavailable during combat")
editPositions.onClick()
assert(not active["FoxFrames:editPositions"] and #messages == 1,
    "combat must block the editor shortcut and report why")
combat = false
rawset(_G, "SettingsPanel", nil)

rawset(_G, "FoxBarAPI", nil)
addon, events, messages = newAddon("FoxFramesDev")
addon:SetupQuickbar()
assert(events.ADDON_LOADED and #messages == 0, "Quickbar is optional")
addon.PositionEditor.activeTab = "positions"
addon.PositionEditor.Frame:Show()
events.ADDON_LOADED("ADDON_LOADED", "AnotherAddon")
assert(events.ADDON_LOADED, "unrelated addons must not trigger registration")
rawset(_G, "FoxBarAPI", newAPI(true))
events.ADDON_LOADED("ADDON_LOADED", "FoxBarDev")
assert(not events.ADDON_LOADED)
assert(addon.MinimapButton.initialized and addon.MinimapButton.updated,
    "late FoxBar loading should initialize and update minimap visibility")
assert(not _G.FoxBarAPI.actions["FoxFramesDev:settings"])
assert(_G.FoxBarAPI.actions["FoxFramesDev:editPositions"])
assert(_G.FoxBarAPI.active["FoxFramesDev:editPositions"],
    "late registration must report an already visible editor")
assert(_G.FoxBarAPI.actions["FoxFramesDev:editPositions"].icon
    == "Interface\\AddOns\\FoxFramesDev\\Assets\\foxframes-health-mana-bars.png")
assert(not _G.FoxBarAPI.actions["FoxFramesDev:toolbarOrganizer"])
assert(not next(_G.FoxBarAPI.groups), "late registration should remain standalone")

rawset(_G, "FoxBarAPI", newAPI(false))
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
assert(not _G.FoxBarAPI.actions["FoxFrames:settings"])
assert(_G.FoxBarAPI.actions["FoxFrames:editPositions"])
assert(not next(_G.FoxBarAPI.groups))
assert(#messages == 0 and not events.ADDON_LOADED, "older Quickbar versions must remain supported")

rawset(_G, "FoxBarAPI", { version = 1 })
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
assert(#messages == 1 and not events.ADDON_LOADED, "unsupported APIs must be reported")

rawset(_G, "FoxBarAPI", nil)
addon, events, messages = newAddon("FoxFrames")
addon:SetupQuickbar()
events.ADDON_LOADED("ADDON_LOADED", "FoxBar")
assert(#messages == 1 and not events.ADDON_LOADED, "a missing API after load must be reported")

print("Quickbar integration tests passed")
