rawset(_G, "unpack", unpack or rawget(table, "unpack"))

local combat = false
rawset(_G, "InCombatLockdown", function() return combat end)
FoxFrames = {}
rawset(_G, "LibStub", function()
    return { NewAddon = function() return FoxFrames end }
end)

local addon = { Constants = {}, Blizzard = {
    GetClassColorForUnit = function(_, unit)
        if unit == "player" then return 0.2, 0.4, 0.8 end
    end,
} }
assert(loadfile("Modules/Utils.lua"))("FoxFrames", addon)
local logs = {}
addon.Utils.Log = function(_, message) logs[#logs + 1] = message end
assert(loadfile("Modules/UtilsReverting.lua"))("FoxFrames", addon)
assert(loadfile("Modules/DB.lua"))("FoxFrames", addon)

local nameSettings = {
    placementMode = "BLIZZARD", anchorTarget = "FRAME",
    inside = { position = "TOP", align = "START", verticalPadding = 2, horizontalPadding = 3 },
    fontScale = 1, opacity = 1, colorMode = "DEFAULT",
}
local statusSettings = {
    placementMode = "BLIZZARD", anchorTarget = "HEALTHBAR",
    inside = { position = "BOTTOM", align = "END", verticalPadding = 4, horizontalPadding = 5 },
    fontScale = 1, opacity = 1, colorMode = "DEFAULT",
}
local statusSettingsReads = 0
addon.DB.storage = {
    GetValuesTableAtPath = function(_, path)
        if path == "profile.partyFrame.name" then return nameSettings end
        if path == "profile.partyFrame.statusText" then
            statusSettingsReads = statusSettingsReads + 1
            return statusSettings
        end
        error("unexpected path: " .. path)
    end,
    SetValue = function(_, path, value)
        assert(path == "profile.partyFrame.statusText.previewBaseFontSize")
        statusSettings.previewBaseFontSize = value
        return true
    end,
}
assert(loadfile("Modules/FoxFrames.lua"))("FoxFrames", addon)
local warnings = {}
FoxFrames.Print = function(_, message) warnings[#warnings + 1] = message end

local function Text()
    local text = { points = {}, alpha = 0.8, size = 10, height = 10, color = { 0.7, 0.7, 0.7, 1 }, mutations = 0 }
    function text:ClearAllPoints() self.points = {}; self.mutations = self.mutations + 1 end
    function text:SetPoint(point, ...) self.points[point] = { ... }; self.mutations = self.mutations + 1 end
    function text:GetNumPoints() return 0 end
    function text:GetPoint() return nil end
    function text:GetFont() return "font", self.size, "" end
    function text:SetFont(_, size) self.size = size end
    function text:GetHeight() return self.height end
    function text:SetHeight(height) self.height = height end
    function text:GetAlpha() return self.alpha end
    function text:SetAlpha(alpha) self.alpha = alpha; self.mutations = self.mutations + 1 end
    function text:GetTextColor() return unpack(self.color) end
    function text:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
    function text:GetJustifyH() return self.justify or "CENTER" end
    function text:SetJustifyH(justify) self.justify = justify end
    return text
end

local frame = { name = Text(), statusText = Text(), roleIcon = {}, healthBar = {}, layout = "legacy",
    unit = "player", height = 36 }
function frame:GetHeight() return self.height end
rawset(_G, "EditModeManagerFrame", {
    GetRaidFrameAuraOrganizationType = function() return frame.layout end,
})
rawset(_G, "CompactUnitFrameLayoutTemplates_LayoutFrameElement", function(current, element, layout, key)
    assert(element == current.name and key == "Name")
    element:ClearAllPoints()
    if layout == "legacy" then
        element:SetPoint("TOPLEFT", current.roleIcon, "TOPRIGHT", 0, -1)
        element:SetPoint("TOPRIGHT", current, "TOPRIGHT", -3, -3)
    else
        element:SetPoint("CENTER", current, "CENTER", 0, 0)
    end
end)
local setupCalls = 0
frame.updateAllSetupFunc = function(self)
    setupCalls = setupCalls + 1
    self.name:ClearAllPoints()
    if self.layout == "legacy" then
        self.name:SetPoint("TOPLEFT", self.roleIcon, "TOPRIGHT", 0, -1)
        self.name:SetPoint("TOPRIGHT", self, "TOPRIGHT", -3, -3)
    else
        self.name:SetPoint("CENTER", self, "CENTER", 0, 0)
    end
    self.statusText:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 3, 10)
    self.statusText:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -3, 10)
    self.statusText.size = 17
    self.statusText.height = 17
    FoxFrames:UpdateTextElement(self, "name", "profile.partyFrame.name")
end
frame.updateAllSetupFunc(frame)

local function Update(name)
    FoxFrames:UpdateTextElement(frame, name, "profile.partyFrame." .. name)
end

local nameMutations, statusMutations = frame.name.mutations, frame.statusText.mutations
Update("name")
Update("statusText")
assert(statusSettings.previewBaseFontSize == 17, "save the unscaled Blizzard status font size")
assert(frame.name.mutations == nameMutations and frame.statusText.mutations == statusMutations,
    "following Edit Mode must not touch Blizzard's text")

statusSettingsReads = 0
Update("statusText")
assert(statusSettingsReads == 1, "unchanged status font size must not trigger a second settings lookup")
statusSettings.previewBaseFontSize = 12
Update("statusText")
assert(statusSettings.previewBaseFontSize == 17, "a changed preview font size must still be refreshed")

nameSettings.placementMode = "CUSTOM"
statusSettings.placementMode = "CUSTOM"
nameSettings.fontScale = 1.4
nameSettings.opacity = 0.5
Update("name")
Update("statusText")
assert(frame.name.points.TOPLEFT and not frame.name.points.TOPRIGHT)
assert(frame.statusText.points.BOTTOMRIGHT and frame.statusText.points.BOTTOMLEFT)

frame.layout = "center"
nameSettings.placementMode = "BLIZZARD"
local originalSetup = frame.updateAllSetupFunc
frame.updateAllSetupFunc = function() error("text restoration must not run Blizzard's full setup") end
local optionTable, onUpdate = {}, function() end
frame.optionTable, frame.OnUpdate = optionTable, onUpdate
frame.healPredictionDirty, frame.needsUpdate = true, true
Update("name")
assert(setupCalls == 1 and frame.name.points.CENTER and not frame.name.points.TOPLEFT,
    "switching back must use Blizzard's current layout, not a stale captured position")
assert(frame.statusText.points.BOTTOMRIGHT and frame.statusText.points.BOTTOMLEFT,
    "restoring the name must reapply an independently customized status")
assert(frame.name.size == 14 and frame.name.alpha == 0.5,
    "following Blizzard's placement must retain independent text appearance")
Update("name")
assert(frame.name.size == 14 and frame.name.height == 10, "font scaling must not compound or change frame height")
frame.name.size, frame.name.height = 20, 20
Update("name")
assert(frame.name.size == 28 and frame.name.height == 20, "scale the current Blizzard font after it changes")
nameSettings.fontScale, nameSettings.opacity = 1, 1
Update("name")
assert(frame.name.size == 20 and frame.name.height == 20 and frame.name.alpha == 0.8,
    "100% restores the latest Blizzard font and original opacity")

local roundedFrame = { name = Text(), statusText = Text() }
for _, text in ipairs({ roundedFrame.name, roundedFrame.statusText }) do
    function text:SetFont(_, size) self.size = math.floor(size) end
    function text:SetHeight(height) self.height = height; self.heightChanges = (self.heightChanges or 0) + 1 end
end
for _, entry in ipairs({ { "name", nameSettings }, { "statusText", statusSettings } }) do
    local elementName, settings = entry[1], entry[2]
    for _, step in ipairs({
        { 0.95, 9 }, { 0.95, 9 }, { 1.05, 10 }, { 1.2, 12 }, { 0.75, 7 }, { 1, 10 },
    }) do
        settings.fontScale = step[1]
        FoxFrames:UpdateTextElement(roundedFrame, elementName, "profile.partyFrame." .. elementName)
        local text = roundedFrame[elementName]
        assert(text.size == step[2] and text.height == 10 and not text.heightChanges,
            elementName .. " must scale from Blizzard's baseline despite rounded font sizes")
    end
    roundedFrame[elementName].size = 20
    roundedFrame[elementName].height = 20
    settings.fontScale = 1.25
    FoxFrames:UpdateTextElement(roundedFrame, elementName, "profile.partyFrame." .. elementName)
    assert(roundedFrame[elementName].size == 25 and roundedFrame[elementName].height == 20,
        elementName .. " must adopt an externally updated Blizzard baseline")
    if elementName == "statusText" then
        assert(statusSettings.previewBaseFontSize == 20, "persist the new unscaled status font size")
    end
    settings.fontScale = 1
end

statusSettings.placementMode = "BLIZZARD"
combat = true
Update("statusText")
assert(setupCalls == 1 and FoxFrames._ffTextLayoutPending, "combat must defer layout restoration")
combat = false
frame.height = 60
Update("statusText")
assert(setupCalls == 1 and frame.statusText.points.BOTTOMLEFT and frame.statusText.points.BOTTOMRIGHT,
    "returning status to Follow must remove custom anchors and use Blizzard's layout")
assert(frame.statusText.points.BOTTOMLEFT[4] == 18 and frame.statusText.points.BOTTOMRIGHT[4] == 18,
    "status restoration must use the current frame height without touching unit-update state")
assert(frame.optionTable == optionTable and frame.OnUpdate == onUpdate
    and frame.healPredictionDirty == true and frame.needsUpdate == true,
    "restoring either text must preserve Blizzard's heal-prediction update state")
statusSettings.placementMode = "CUSTOM"
Update("statusText")
statusSettings.placementMode = "BLIZZARD"
rawset(_G, "issecretvalue", function(value) return value == "<secret>" end)
frame.height = "<secret>"
Update("statusText")
assert(frame.statusText._ffPointCustomized and not frame._ffRestoringTextLayout and #warnings == 1,
    "secret geometry must report restoration failure and leave it retryable")
rawset(_G, "issecretvalue", nil)
frame.height = 60
Update("statusText")
assert(not frame.statusText._ffPointCustomized and frame.statusText.points.BOTTOMLEFT[4] == 18,
    "restoration must recover when frame geometry becomes readable")
frame.layout = "legacy"
originalSetup(frame)
nameMutations = frame.name.mutations
Update("name")
assert(frame.name.mutations == nameMutations and frame.name.points.TOPLEFT[1] == frame.roleIcon,
    "later Blizzard layout changes and role-icon anchors must remain untouched")

nameSettings.placementMode = "CUSTOM"
statusSettings.placementMode = "CUSTOM"
Update("name")
Update("statusText")
nameSettings.placementMode = "BLIZZARD"
statusSettings.placementMode = "BLIZZARD"
Update("name")
Update("statusText")
assert(frame.statusText.size == 17 and frame.statusText.points.BOTTOMLEFT and frame.statusText.points.BOTTOMRIGHT,
    "returning both texts to Follow must retain Blizzard's freshly scaled status text")

nameSettings.colorMode = "CLASS"
statusSettings.colorMode = "CUSTOM"
statusSettings.color = { r = 1, g = 0.3, b = 0.1 }
Update("name")
Update("statusText")
assert(frame.name.color[1] == 0.2 and frame.name.color[2] == 0.4 and frame.name.color[3] == 0.8)
assert(frame.statusText.color[1] == 1 and frame.statusText.color[2] == 0.3)
statusSettings.colorMode = "CLASS"
Update("statusText")
assert(frame.statusText.color[1] == 0.2 and frame.statusText.color[3] == 0.8)
frame.statusText:SetTextColor(0.7, 0.7, 0.7)
Update("statusText")
assert(frame.statusText.color[1] == 0.2, "class color must be reapplied after Blizzard updates")
frame.unit = "unavailable"
Update("statusText")
assert(frame.statusText.color[1] == 0.7 and #logs > 0,
    "unavailable class colors must not retain an earlier unit's color")
frame.unit = "player"
Update("statusText")
nameSettings.colorMode = "CUSTOM"
nameSettings.color = { r = 0.3, g = 0.5, b = 0.9 }
Update("name")
assert(frame.name.color[1] == 0.3 and frame.name.color[3] == 0.9)
nameSettings.colorMode, statusSettings.colorMode = "DEFAULT", "DEFAULT"
rawset(_G, "CompactUnitFrame_UpdateName", function(current)
    current.name:SetTextColor(0.9, 0.8, 0.7)
    FoxFrames:UpdateTextElement(current, "name", "profile.partyFrame.name")
end)
Update("name")
Update("statusText")
assert(frame.name.color[1] == 0.9 and frame.statusText.color[1] == 0.7,
    "default color must restore Blizzard's current name color and status color")

statusSettings.placementMode = "CUSTOM"
statusSettings.inside.verticalPadding, statusSettings.inside.horizontalPadding = 4, 7
frame.statusText.justify = "LEFT"
for _, example in ipairs({
    { "TOP", "TOPLEFT", "TOPRIGHT", -4 },
    { "MIDDLE", "LEFT", "RIGHT", 0 },
    { "BOTTOM", "BOTTOMLEFT", "BOTTOMRIGHT", 4 },
}) do
    statusSettings.inside.position = example[1]
    Update("statusText")
    local left, right = assert(frame.statusText.points[example[2]]), assert(frame.statusText.points[example[3]])
    assert(left[1] == frame.healthBar and right[1] == frame.healthBar
        and left[3] == 7 and right[3] == -7 and left[4] == example[4] and right[4] == example[4]
        and frame.statusText.justify == "CENTER",
        "status text must span the health bar at " .. example[1])
end
statusSettings.anchorTarget = "FRAME"
Update("statusText")
assert(frame.statusText.points.BOTTOMLEFT[1] == frame and frame.statusText.points.BOTTOMRIGHT[1] == frame,
    "status text must also support anchoring to the unit frame")
statusSettings.anchorTarget = "HEALTHBAR"
statusSettings.inside.verticalPadding, statusSettings.inside.horizontalPadding = -11, -11
statusSettings.inside.position = "BOTTOM"
Update("statusText")
assert(frame.statusText.points.BOTTOMLEFT[3] == -10 and frame.statusText.points.BOTTOMLEFT[4] == -10,
    "status padding must clamp to -10")
function frame.healthBar:GetWidth() return 50 end
statusSettings.inside.horizontalPadding = 40
Update("statusText")
assert(frame.statusText.points.BOTTOMLEFT[3] == 24.5 and frame.statusText.points.BOTTOMRIGHT[3] == -24.5,
    "horizontal padding must leave the status container a usable width on narrow frames")
statusSettings.placementMode = "BLIZZARD"
Update("statusText")
assert(frame.statusText.justify == "LEFT" and frame.statusText.points.BOTTOMLEFT[1] == frame,
    "Follow Edit Mode must restore Blizzard's status anchors and justification")

local previousInside, previousMode = nameSettings.inside, nameSettings.placementMode
nameSettings.inside = { position = "TOP", align = "START", verticalPadding = -3, horizontalPadding = -4 }
nameSettings.placementMode = "CUSTOM"
Update("name")
assert(frame.name.points.TOPLEFT[3] == -4 and frame.name.points.TOPLEFT[4] == 3,
    "negative inside padding must move beyond the top left")
nameSettings.inside = { position = "BOTTOM", align = "END", verticalPadding = -11, horizontalPadding = -11 }
Update("name")
assert(frame.name.points.BOTTOMRIGHT[3] == 10 and frame.name.points.BOTTOMRIGHT[4] == -10,
    "inside padding must clamp to -10 when applied")
nameSettings.inside, nameSettings.placementMode = previousInside, previousMode

local unreadable = Text()
unreadable.GetTextColor = nil
statusSettings.colorMode = "CUSTOM"
FoxFrames:UpdateTextElement({ statusText = unreadable }, "statusText", "profile.partyFrame.statusText")
assert(unreadable.color[1] == 0.7 and not unreadable._ffFontColorCustomized,
    "do not override a color that cannot be restored")
statusSettings.colorMode = "DEFAULT"

assert(loadfile("Modules/Blizzard.lua"))("FoxFrames", addon)
rawset(_G, "issecretvalue", function(value) return value == "<secret>" end)
rawset(_G, "IsInRaid", function() return false end)
local secretFrame = { unit = "<secret>" }
rawset(_G, "CompactPartyFrame", { memberUnitFrames = { secretFrame } })
rawset(_G, "UnitClass", function() return nil, "<secret>" end)
assert(addon.Blizzard:GetFrames()[1] == secretFrame, "secret unit tokens must remain managed")
assert(addon.Blizzard:IsManagedFrame(secretFrame) and not addon.Blizzard:IsManagedFrame({}),
    "text hooks must target only managed frames")
assert(addon.Blizzard:GetClassColorForUnit("<secret>") == nil
    and addon.Blizzard:GetClassColorForUnit("player") == nil,
    "restricted unit or class tokens must not be used as class-color lookup keys")
rawset(_G, "C_ClassColor", nil)
rawset(_G, "RAID_CLASS_COLORS", { MAGE = { r = 0.2, g = 0.4, b = 0.8 } })
rawset(_G, "UnitClass", function(unit)
    if unit == "player" then return "Mage", "MAGE" end
end)
local r, g, b = addon.Blizzard:GetClassColorForClassToken("MAGE")
assert(r == 0.2 and g == 0.4 and b == 0.8
    and addon.Blizzard:GetClassTokenForUnit("player") == "MAGE"
    and addon.Blizzard:GetClassColorForUnit("player") == 0.2
    and addon.Blizzard:GetClassColorForClassToken("<secret>") == nil,
    "preview class color lookup must support known classes and reject restricted tokens")

print("Text Follow Edit Mode tests passed")
