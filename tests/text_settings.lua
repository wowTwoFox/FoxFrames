local controls, pickers, initializers, registrationOrder = {}, {}, {}, {}
local settingsLib = {}
function settingsLib.CreateDropdown(_, _, info)
    controls[info.key] = info
    registrationOrder[#registrationOrder + 1] = info.key
    local element = { AddShownPredicate = function(self, predicate) self.isShown = predicate end }
    initializers[info.key] = element
    return element
end
function settingsLib.CreateSlider(_, _, info)
    controls[info.key] = info
    registrationOrder[#registrationOrder + 1] = info.key
    local element = { AddShownPredicate = function(self, predicate) self.isShown = predicate end }
    initializers[info.key] = element
    return element
end
function settingsLib.CreateColorOverrides(_, _, info)
    local initializer = {
        AddShownPredicate = function(self, predicate) self.isShown = predicate end,
    }
    pickers[info.key] = { info = info, initializer = initializer }
    return initializer
end
rawset(_G, "LibStub", function() return settingsLib end)

local addon = {}
assert(loadfile("Modules/Constants.lua"))("FoxFrames", addon)
assert(loadfile("Modules/Utils.lua"))("FoxFrames", addon)
assert(loadfile("Modules/DB.lua"))("FoxFrames", addon)
local defaults = { profile = addon.DB.DEFAULT_SETTINGS }
local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, child in pairs(value) do copy[key] = Copy(child) end
    return copy
end
local values = Copy(defaults)
local function Lookup(root, path)
    for key in path:gmatch("[^.]+") do root = assert(root[key], path) end
    return root
end
addon.DB.storage = {
    ValidatePathExists = function(_, path) Lookup(defaults, path); return true end,
    GetValueAtPath = function(_, path) return Lookup(values, path) end,
    GetDefaultAtPath = function(_, path) return Lookup(defaults, path) end,
    GetValueAndDefaultAtPath = function(_, path) return Lookup(values, path), Lookup(defaults, path) end,
    GetOptionAtPath = function(_, path) return Lookup(values, path) end,
    SetValue = function(_, path, value)
        local parent, key = path:match("^(.*)%.([^%.]+)$")
        Lookup(values, parent)[key] = value
        return true
    end,
}
assert(loadfile("Settings/SettingsCommon.lua"))("FoxFrames", addon)
assert(loadfile("Settings/SettingsControls.lua"))("FoxFrames", addon)

local common = addon.SettingsCommon
local placement, text = {}, {}
local changed = 0
local function Changed() changed = changed + 1 end
for _, element in ipairs({ "name", "statusText" }) do
    local path = "profile.partyFrame." .. element
    common:AddInsidePlacementSettings({}, {
        path = path, prefix = element, expandWith = placement, onChanged = Changed,
        allowNameAnchor = element == "statusText",
    })
    local placementOrder = { "placementMode", "anchorTarget", "inside.position", "inside.align",
        "inside.verticalPadding", "inside.horizontalPadding" }
    if element == "statusText" then
        for _, suffix in ipairs({ "outside.position", "outside.align", "outside.verticalPadding", "outside.horizontalPadding" }) do
            placementOrder[#placementOrder + 1] = suffix
        end
    end
    local start = #registrationOrder - #placementOrder
    for index, suffix in ipairs(placementOrder) do
        assert(registrationOrder[start + index] == path .. "." .. suffix, "padding must follow placement controls")
    end
    common:AddTextSettings({}, { path = path, prefix = element, expandWith = text, onChanged = Changed })
    common:AddColorSettings({}, {
        path = path, modePath = path .. ".colorMode", prefix = element,
        modeValues = { DEFAULT = "Default", CLASS = "Class Color", CUSTOM = "Custom" },
        modeOrder = { "DEFAULT", "CLASS", "CUSTOM" }, modeEnum = addon.DB.TEXT_COLOR_MODES,
        expandWith = text, onChanged = Changed,
    })

    for _, suffix in ipairs({ "placementMode", "anchorTarget", "inside.position", "inside.align",
        "inside.verticalPadding", "inside.horizontalPadding" }) do
        assert(controls[path .. "." .. suffix].expandWith == placement)
    end
    local scale = controls[path .. ".fontScale"]
    assert(scale.expandWith == text and scale.min == 0.5 and scale.max == 2)
    scale.set(1.5)
    assert(scale.get() == 1.5 and scale.formatter(scale.get()) == "150%")

    local mode, picker = controls[path .. ".colorMode"], pickers[path .. ".color"]
    assert(mode.expandWith == text and picker.info.expandWith == text)
    assert(not picker.initializer.isShown() and not picker.info.parentCheck())
    mode.set("CUSTOM")
    assert(picker.initializer.isShown() and picker.info.parentCheck())
    picker.info.setColor(path, 0.3, 0.6, 0.9)
    local r, g, b = picker.info.getColor(path)
    assert(r == 0.3 and g == 0.6 and b == 0.9)
    mode.set("CLASS")
    assert(not picker.initializer.isShown() and not picker.info.parentCheck())
end
assert(changed == 8, "each scale, mode, and color change must refresh frames")
local status = "profile.partyFrame.statusText"
local name = "profile.partyFrame.name"
for _, path in ipairs({ name .. ".inside", status .. ".inside", status .. ".outside" }) do
    for _, axis in ipairs({ "verticalPadding", "horizontalPadding" }) do
        local slider = controls[path .. "." .. axis]
        assert(slider.min == -10 and slider.max == 40)
        slider.set(-7)
        assert(slider.get() == -7 and slider.formatter(-7) == "-7px")
        slider.set(-11)
        assert(slider.get() == -10, "padding must clamp at -10")
        slider.set(41)
        assert(slider.get() == 40, "padding must clamp at 40")
        slider.set(2)
    end
end
assert(not controls[name .. ".anchorTarget"].values.NAME and not controls[name .. ".outside.position"],
    "only status can anchor to the name")
assert(controls[status .. ".anchorTarget"].values.NAME == "Player Name")
assert(initializers[status .. ".inside.position"].isShown()
    and not initializers[status .. ".outside.position"].isShown())
controls[status .. ".placementMode"].set("CUSTOM")
controls[status .. ".anchorTarget"].set("NAME")
assert(not initializers[status .. ".inside.position"].isShown()
    and initializers[status .. ".outside.position"].isShown()
    and initializers[status .. ".outside.align"].isShown()
    and initializers[status .. ".outside.verticalPadding"].isShown()
    and initializers[status .. ".outside.horizontalPadding"].isShown())
controls[status .. ".outside.position"].set("LEFT")
controls[status .. ".outside.align"].set("END")
controls[status .. ".outside.verticalPadding"].set(7)
controls[status .. ".outside.horizontalPadding"].set(9)
controls[status .. ".anchorTarget"].set("HEALTHBAR")
assert(initializers[status .. ".inside.position"].isShown()
    and not initializers[status .. ".outside.position"].isShown())
controls[status .. ".anchorTarget"].set("NAME")
assert(controls[status .. ".outside.position"].get() == "LEFT"
    and controls[status .. ".outside.align"].get() == "END"
    and controls[status .. ".outside.verticalPadding"].get() == 7
    and controls[status .. ".outside.horizontalPadding"].get() == 9,
    "inside and outside settings must remain independent when changing anchors")
print("Text settings tests passed")
