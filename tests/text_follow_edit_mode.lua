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
    placementMode = "BLIZZARD", anchorTarget = "FRAME",
    inside = { position = "BOTTOM", align = "END", verticalPadding = 4, horizontalPadding = 5 },
    fontScale = 1, opacity = 1, colorMode = "DEFAULT",
}
addon.DB.storage = {
    GetValuesTableAtPath = function(_, path)
        if path == "profile.partyFrame.name" then return nameSettings end
        if path == "profile.partyFrame.statusText" then return statusSettings end
        error("unexpected path: " .. path)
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

local frame = { name = Text(), statusText = Text(), roleIcon = {}, layout = "legacy", unit = "player", height = 36 }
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
assert(frame.name.mutations == nameMutations and frame.statusText.mutations == statusMutations,
    "following Edit Mode must not touch Blizzard's text")

nameSettings.placementMode = "CUSTOM"
statusSettings.placementMode = "CUSTOM"
nameSettings.fontScale = 1.4
nameSettings.opacity = 0.5
Update("name")
Update("statusText")
assert(frame.name.points.TOPLEFT and not frame.name.points.TOPRIGHT)
assert(frame.statusText.points.BOTTOMRIGHT and not frame.statusText.points.BOTTOMLEFT)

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
assert(frame.statusText.points.BOTTOMRIGHT and not frame.statusText.points.BOTTOMLEFT,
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
statusSettings.anchorTarget = "NAME"
statusSettings.outside = { verticalPadding = 4, horizontalPadding = 7 }
for _, example in ipairs({
    { "TOP", "START", "BOTTOMLEFT", "TOPLEFT", 7, 4 },
    { "TOP", "MIDDLE", "BOTTOM", "TOP", 0, 4 },
    { "TOP", "END", "BOTTOMRIGHT", "TOPRIGHT", -7, 4 },
    { "BOTTOM", "START", "TOPLEFT", "BOTTOMLEFT", 7, -4 },
    { "BOTTOM", "MIDDLE", "TOP", "BOTTOM", 0, -4 },
    { "BOTTOM", "END", "TOPRIGHT", "BOTTOMRIGHT", -7, -4 },
    { "LEFT", "START", "TOPRIGHT", "TOPLEFT", -7, -4 },
    { "LEFT", "MIDDLE", "RIGHT", "LEFT", -7, 0 },
    { "LEFT", "END", "BOTTOMRIGHT", "BOTTOMLEFT", -7, 4 },
    { "RIGHT", "START", "TOPLEFT", "TOPRIGHT", 7, -4 },
    { "RIGHT", "MIDDLE", "LEFT", "RIGHT", 7, 0 },
    { "RIGHT", "END", "BOTTOMLEFT", "BOTTOMRIGHT", 7, 4 },
}) do
    statusSettings.outside.position, statusSettings.outside.align = example[1], example[2]
    Update("statusText")
    local point = assert(frame.statusText.points[example[3]])
    assert(point[1] == frame.name and point[2] == example[4]
        and point[3] == example[5] and point[4] == example[6],
        "status outside anchor must match FoxAuras for " .. example[1] .. "/" .. example[2])
end
statusSettings.outside.verticalPadding, statusSettings.outside.horizontalPadding = -3, -4
for _, example in ipairs({
    { "TOP", "START", "BOTTOMLEFT", -4, -3 },
    { "BOTTOM", "END", "TOPRIGHT", 4, 3 },
    { "LEFT", "START", "TOPRIGHT", 4, 3 },
    { "RIGHT", "END", "BOTTOMLEFT", -4, -3 },
}) do
    statusSettings.outside.position, statusSettings.outside.align = example[1], example[2]
    Update("statusText")
    local point = assert(frame.statusText.points[example[3]])
    assert(point[3] == example[4] and point[4] == example[5],
        "negative outside padding must move toward the opposite edge")
end
statusSettings.outside.verticalPadding, statusSettings.outside.horizontalPadding = -11, -11
statusSettings.outside.position, statusSettings.outside.align = "BOTTOM", "START"
Update("statusText")
assert(frame.statusText.points.TOPLEFT[3] == -10 and frame.statusText.points.TOPLEFT[4] == 10,
    "outside padding must clamp to -10 when applied")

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

local alignedFrame = { name = Text(), statusText = Text(), GetHeight = function() return 36 end }
alignedFrame.name.width, alignedFrame.name.textWidth = 100, 40
function alignedFrame.name:GetWidth() return self.width end
function alignedFrame.name:GetStringWidth() return self.textWidth end
statusSettings.outside = { position = "BOTTOM", align = "START", verticalPadding = 0, horizontalPadding = 0 }
local function AlignedStatus()
    FoxFrames:UpdateTextElement(alignedFrame, "statusText", "profile.partyFrame.statusText")
    return alignedFrame.statusText.points
end
assert(AlignedStatus().TOPLEFT[3] == 30 and alignedFrame.statusText.justify == "LEFT",
    "left alignment must start at the visible centered name, not the name box")
alignedFrame.name.justify = "LEFT"
assert(AlignedStatus().TOPLEFT[3] == 0, "left-justified names start at the left edge")
alignedFrame.name.justify = "RIGHT"
assert(AlignedStatus().TOPLEFT[3] == 60, "right-justified names start at the right side of the name box")
alignedFrame.name.justify = "CENTER"
statusSettings.outside.align = "END"
assert(AlignedStatus().TOPRIGHT[3] == -30 and alignedFrame.statusText.justify == "RIGHT",
    "right alignment must end at the visible name")
statusSettings.outside.align = "MIDDLE"
assert(AlignedStatus().TOP[3] == 0 and alignedFrame.statusText.justify == "CENTER")
alignedFrame.name.justify = "LEFT"
assert(AlignedStatus().TOP[3] == -30, "middle alignment must use the visible name center")
alignedFrame.name.justify = "CENTER"
statusSettings.outside.position = "LEFT"
assert(AlignedStatus().RIGHT[3] == 30 and alignedFrame.statusText.justify == "RIGHT",
    "a status to the left must end at the visible name")
statusSettings.outside.position = "RIGHT"
assert(AlignedStatus().LEFT[3] == -30 and alignedFrame.statusText.justify == "LEFT",
    "a status to the right must start at the visible name")
statusSettings.anchorTarget = "FRAME"
AlignedStatus()
assert(alignedFrame.statusText.justify == "CENTER", "leaving the name anchor restores status justification")
statusSettings.anchorTarget = "NAME"
statusSettings.outside.position, statusSettings.outside.align = "BOTTOM", "START"
alignedFrame.name.textWidth = 0
assert(AlignedStatus().TOPLEFT[3] == 0 and logs[#logs]:find("name text bounds", 1, true),
    "unavailable measurements must use the name frame and report the fallback")
rawset(_G, "issecretvalue", function(value) return value == "<secret>" end)
alignedFrame.name.textWidth = "<secret>"
assert(AlignedStatus().TOPLEFT[3] == 0, "restricted measurements must not be used in arithmetic")
rawset(_G, "issecretvalue", nil)
alignedFrame.name.textWidth = 40
AlignedStatus()
statusSettings.placementMode = "BLIZZARD"
AlignedStatus()
assert(alignedFrame.statusText.justify == "CENTER"
    and alignedFrame.statusText.points.BOTTOMLEFT and alignedFrame.statusText.points.BOTTOMRIGHT,
    "following Edit Mode restores status justification and Blizzard placement")
statusSettings.placementMode = "CUSTOM"
statusSettings.outside = { verticalPadding = 4, horizontalPadding = 7 }
local pinnedFrame = { name = Text(), statusText = Text() }
pinnedFrame.statusText.size, pinnedFrame.statusText.height = 12, 0
statusSettings.outside.position, statusSettings.outside.align = "BOTTOM", "MIDDLE"
statusSettings.fontScale = 0.5
FoxFrames:UpdateTextElement(pinnedFrame, "statusText", "profile.partyFrame.statusText")
assert(pinnedFrame.statusText.size == 6 and pinnedFrame.statusText.height == 0
    and pinnedFrame.statusText.points.TOP[1] == pinnedFrame.name
    and pinnedFrame.statusText.points.TOP[4] == -4,
    "font scaling must leave status height untouched and preserve name padding")
statusSettings.fontScale = 1
FoxFrames:UpdateTextElement(pinnedFrame, "statusText", "profile.partyFrame.statusText")
assert(pinnedFrame.statusText.height == 0 and pinnedFrame.statusText.points.TOP[4] == -4,
    "restoring the font must leave automatic height and name padding unchanged")
statusSettings.outside.position, statusSettings.outside.align = "RIGHT", "END"
nameSettings.placementMode = "CUSTOM"
Update("name")
Update("statusText")
nameSettings.placementMode = "BLIZZARD"
Update("name")
assert(frame.statusText.points.BOTTOMLEFT and frame.statusText.points.BOTTOMLEFT[1] == frame.name,
    "restoring the name's Blizzard layout must preserve status anchoring to it")
statusSettings.placementMode = "BLIZZARD"
Update("statusText")
assert(frame.statusText.points.BOTTOMLEFT and frame.statusText.points.BOTTOMRIGHT
    and frame.statusText.points.BOTTOMLEFT[1] == frame,
    "Follow Edit Mode must restore Blizzard's status anchors")
local statusOnly = Text()
statusSettings.placementMode = "CUSTOM"
FoxFrames:UpdateTextElement({ statusText = statusOnly }, "statusText", "profile.partyFrame.statusText")
assert(not next(statusOnly.points) and logs[#logs]:find("player name is unavailable", 1, true),
    "missing name must be reported without inventing another anchor")
statusSettings.placementMode = "BLIZZARD"
statusSettings.anchorTarget = "FRAME"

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

print("Text Follow Edit Mode tests passed")
