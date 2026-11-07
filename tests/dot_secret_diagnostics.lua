local logs = {}
local debugEnabled = true
local flashSetupFails = false
local buttons = {}
local formatters = {}
local messages = {}
local lastText
local lastAnimation
local dotSize = 10
local secret = setmetatable({}, {
    __tostring = function() error("secret value was converted to a string") end,
})

FoxFrames = {}
rawset(_G, "issecretvalue", function(value) return rawequal(value, secret) end)
local interface = 120105
rawset(_G, "GetBuildInfo", function() return "test", "test", nil, interface end)
rawset(_G, "WOW_PROJECT_ID", 1)
rawset(_G, "STANDARD_TEXT_FONT", "font")
rawset(_G, "Enum", {
    NumericRuleFormatRounding = { Up = 1, Down = 2 },
    LuaCurveType = { Linear = 1 },
    DurationTextBindingProperty = { RemainingPercent = 1 },
})
rawset(_G, "CreateColor", function(r, g, b) return { r, g, b } end)
rawset(_G, "C_CurveUtil", {
    CreateColorCurve = function()
        local curve = { points = {} }
        function curve:SetType(value) self.curveType = value end
        function curve:AddPoint(position, color) self.points[#self.points + 1] = { position, color } end
        return curve
    end,
})
rawset(_G, "C_StringUtil", {
    CreateNumericRuleFormatter = function()
        local formatter = { rules = {} }
        function formatter:AddBreakpoint(rule) self.rules[#self.rules + 1] = rule end
        formatters[#formatters + 1] = formatter
        return formatter
    end,
})

local function frame(parent)
    local f = { parent = parent }
    function f:RegisterEvent() end
    function f:SetScript() end
    function f:SetSize() end
    function f:SetPoint() end
    function f:SetAllPoints(target) self.allPoints = target end
    function f:ClearAllPoints() end
    function f:SetFrameLevel() end
    function f:GetFrameLevel() return 140 end
    function f:Show() end
    function f:Hide() end
    function f:SetUnit() end
    function f:SetEnabled() end
    function f:SetIcon(texture) self.icon = texture end
    function f:SetDurationText(text, options)
        self.durationText, self.durationOptions = text, options
    end
    function f:CreateFontString()
        local text = { parent = self }
        text.SetPoint = function(_, ...) text.point = { ... } end
        text.SetSize = function(_, width, height) text.width, text.height = width, height end
        text.SetFont = function(_, font, size, flags) text.font, text.size, text.flags = font, size, flags end
        text.SetJustifyH = function(_, value) text.justifyH = value end
        text.SetJustifyV = function(_, value) text.justifyV = value end
        text.SetText = function(_, value) text.text = value end
        text.SetTextColor = function(_, r, g, b) text.color = { r, g, b } end
        lastText = text
        return text
    end
    function f:GetObjectType() return "Frame" end
    function f:AddPandemicActiveAnimation(group)
        if flashSetupFails then error("animation registration failed") end
        self.pandemicAnimation = group
    end
    function f:AddAuraShownAnimation(group) self.shownAnimation = group end
    function f:CreateTexture()
        return {
            parent = self,
            SetPoint = function() end,
            SetAllPoints = function() end,
            SetAlpha = function() end,
            SetTexture = function() end,
            SetVertexColor = function() end,
        }
    end
    function f:CreateAnimationGroup()
        local group = { parent = self }
        lastAnimation = group
        group.SetLooping = function(_, loop) group.loop = loop end
        group.Play = function() group.played = true end
        group.SetScript = function(_, event, callback)
            group.scripts = group.scripts or {}
            group.scripts[event] = callback
        end
        group.CreateAnimation = function()
            local animation = {
                SetFromAlpha = function(anim, value) anim.from = value end,
                SetToAlpha = function(anim, value) anim.to = value end,
                SetDuration = function(anim, value) anim.duration = value end,
                SetSmoothing = function() end,
            }
            group.animation = animation
            return animation
        end
        return group
    end
    function f:AddAuraGroup(_, _, options)
        local button = frame(self)
        buttons[#buttons + 1] = button
        options.initializeFrame(button)
    end
    return f
end
rawset(_G, "CreateFrame", function(_, _, parent) return frame(parent) end)
rawset(_G, "C_Timer", {
    NewTicker = function() error("dot logger must not create a ticker") end,
})

local profile = {}
local addon = {
    Blizzard = { InRaidGroup = function() return false end },
    GlobalsDB = { GetDBProfile = function() return profile end },
    Utils = {
        IsDebugEnabled = function() return debugEnabled end,
        Log = function(_, ...)
            local args = { ... }
            for _, value in ipairs(args) do
                assert(not rawequal(value, secret), "secret was passed to logging")
            end
            logs[#logs + 1] = args
        end,
    },
    DB = {
        FRAME_ANCHOR_TARGETS = {},
        DOT_DIRECTIONS = { AUTO = "AUTO" },
        DOT_STYLES = { DOT = "DOT", ICON = "ICON" },
        GetDotAnchors = function() return "TOPLEFT", "TOPLEFT", nil, 0, 0 end,
        GetDotDirection = function() return "RIGHT" end,
        GetDotSize = function() return dotSize end,
        GetDotSpacing = function() return 1 end,
        ResetDotSettings = function() end,
    },
}
local loadFlavor = assert(loadfile("Modules/ClientFlavor.lua"))
for _, example in ipairs({
    { 15999, false }, { 16000, true }, { 16001, true }, { 19999, true },
    { 20000, false }, { 120001, false }, { 120105, false },
}) do
    interface = example[1]
    loadFlavor("FoxFrames", addon)
    assert(addon.ClientFlavor.interface == interface and addon.ClientFlavor.isForever == example[2])
end
interface = nil
assert(not pcall(loadFlavor, "FoxFrames", addon), "missing interface version must be reported")
interface = 120105
loadFlavor("FoxFrames", addon)
assert(loadfile("Components/DotIndicator.lua"))("FoxFrames", addon)
addon.DotIndicator.Create = function(_, parent) return { parent = parent } end
addon.DotIndicator.SetColor = function(_, indicator) indicator.colored = true end

assert(loadfile("Modules/Dots.lua"))("FoxFrames", addon)
function FoxFrames:GetDotList(group) return group == "primary" and { "Buff" } or {} end
function FoxFrames:ResolveTrackedSpell() return 1 end
function FoxFrames:GetDotColor() return 1, 1, 1 end
function FoxFrames:Print(message) messages[#messages + 1] = message end
profile.dots = { showCountdown = true, primary = { style = "ICON" }, specs = { [0] = {} } }
local spec = profile.dots.specs[0]
assert(FoxFrames:GetDotStyle("Buff") == "DOT", "old group styles must not affect buff defaults")
spec.styles = { Buff = "ICON" }
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0, "legacy global setting must not enable per-buff countdowns")
spec.countdowns = { LegacyDefault = true, LegacyCustom = true }
spec.countdownThresholds = { LegacyCustom = 30, LegacyDisabled = 12 }
assert(FoxFrames:GetDotCountdownThreshold("LegacyDefault") == 5)
assert(FoxFrames:GetDotCountdownThreshold("LegacyCustom") == 30)
assert(FoxFrames:GetDotCountdownThreshold("LegacyDisabled") == 0)

FoxFrames:UpdateDots({ unit = "player" })
local iconButton = buttons[#buttons]
local iconHolder = iconButton.icon.parent
assert(iconHolder.parent == iconButton and iconHolder.allPoints == iconButton)
assert(iconButton.pandemicAnimation.parent == iconHolder)
assert(iconButton.pandemicAnimation.loop == "BOUNCE")
assert(iconButton.pandemicAnimation.animation.from == 1)
assert(iconButton.pandemicAnimation.animation.to == 0)
assert(iconButton.pandemicAnimation.animation.duration == 0.5)
assert(not iconButton.pandemicAnimation.scripts, "flash should not install logging callbacks")

spec.noFlash = { Buff = true }
FoxFrames:UpdateDots({ unit = "player" })
local steadyButton = buttons[#buttons]
assert(steadyButton.icon.parent.parent == steadyButton)
assert(not steadyButton.pandemicAnimation, "disabled flash registered an animation")

spec.noFlash = nil
spec.styles.Buff = nil
local indicatorHolder
addon.DotIndicator.Create = function(_, parent)
    indicatorHolder = parent
    return {}
end
FoxFrames:UpdateDots({ unit = "player" })
local dotButton = buttons[#buttons]
assert(indicatorHolder.parent == dotButton and indicatorHolder.allPoints == dotButton)
assert(dotButton.pandemicAnimation.parent == indicatorHolder)
assert(dotButton.icon.parent == dotButton, "hidden aura icon should stay on the button")
assert(not dotButton.durationText, "expiry overlay should be disabled by default")

addon.ClientFlavor.isForever = true
assert(not FoxFrames:IsDotFlashAvailable() and not FoxFrames:GetDotFlash("Buff"))
FoxFrames:UpdateDots({ unit = "player" })
assert(not buttons[#buttons].pandemicAnimation, "Forever must not register the pandemic flash")
addon.ClientFlavor.isForever = false
assert(FoxFrames:IsDotFlashAvailable() and FoxFrames:GetDotFlash("Buff"))
spec.noFlash = { Buff = true }
addon.ClientFlavor.isForever = true
assert(not FoxFrames:GetDotFlash("Buff") and spec.noFlash.Buff)
addon.ClientFlavor.isForever = false
assert(not FoxFrames:GetDotFlash("Buff"), "saved Retail preference must be preserved")
spec.noFlash = nil

flashSetupFails = true
FoxFrames:UpdateDots({ unit = "player" })
local failedButton = buttons[#buttons]
assert(not failedButton.pandemicAnimation)
local foundError = false
for _, args in ipairs(logs) do
    if args[1] == "ERROR: Dot flash setup failed" then foundError = true end
end
assert(foundError, "flash registration failure was not logged")
flashSetupFails = false

local rebuilds = 0
FoxFrames.RebuildDots = function() rebuilds = rebuilds + 1 end
FoxFrames:SetDotCountdownThreshold("Buff", 5)
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 5 and FoxFrames:GetDotCountdownThreshold("Other") == 0 and rebuilds == 1)
FoxFrames:UpdateDots({ unit = "player" })
local countdownButton = buttons[#buttons]
local countdownText = countdownButton.durationText
local countdownFormatter = countdownButton.durationOptions.textFormatter
assert(countdownText.size == 8 and not countdownButton.shownAnimation)
assert(countdownText.point[1] == "CENTER" and countdownText.point[2] == countdownText.parent
    and countdownText.point[3] == "CENTER")
assert(countdownText.width == 20 and countdownText.height == 20)
assert(countdownText.justifyH == "CENTER" and countdownText.justifyV == "MIDDLE")
dotSize = 4
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons].durationText.width == 16 and buttons[#buttons].durationText.height == 16,
    "small dots must leave room for the minimum font size")
dotSize = 10
assert(countdownButton.durationOptions.textColor.property == Enum.DurationTextBindingProperty.RemainingPercent)
assert(countdownButton.durationOptions.textColor.curve.curveType == Enum.LuaCurveType.Linear)
assert(#countdownButton.durationOptions.textColor.curve.points == 3)
assert(#countdownFormatter.rules == 2 and countdownFormatter.rules[1].threshold == 0)
assert(countdownFormatter.rules[2].threshold == 5 and countdownFormatter.rules[2].format == "")
assert(countdownFormatter.rules[1].format == "%d" and countdownFormatter.rules[1].rounding == Enum.NumericRuleFormatRounding.Down)
addon.ClientFlavor.isForever = true
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons].durationOptions.textFormatter == countdownFormatter)
assert(not buttons[#buttons].pandemicAnimation, "Forever countdown must not enable the pandemic flash")
addon.ClientFlavor.isForever = false
local function formatCountdown(seconds)
    if seconds >= countdownFormatter.rules[2].threshold then return countdownFormatter.rules[2].format end
    local rule = countdownFormatter.rules[1]
    return string.format(rule.format, math.max(math.floor(seconds), rule.min))
end
assert(formatCountdown(0) == "0" and formatCountdown(0.1) == "0" and formatCountdown(0.99) == "0")
assert(formatCountdown(1) == "1" and formatCountdown(1.01) == "1" and formatCountdown(4.9) == "4")
assert(formatCountdown(5) == "" and formatCountdown(5.1) == "")
for seconds = 4, 0, -1 do
    assert(formatCountdown(seconds + 0.5) == tostring(seconds))
end

debugEnabled = false
assert(not FoxFrames:SetDotDebugExpiryPulse(true))
assert(not FoxFrames:GetDotDebugExpiryPulse() and rebuilds == 1)
debugEnabled = true
assert(FoxFrames:SetDotDebugExpiryPulse(true) and rebuilds == 2)
FoxFrames:UpdateDots({ unit = "player" })
local overlayButton = buttons[#buttons]
local overlayText = overlayButton.durationText
assert(overlayText and overlayText.parent.parent == overlayButton)
assert(overlayText.font == "font" and overlayText.size == 10 and overlayText.flags == "OUTLINE")
local animation = overlayButton.shownAnimation
assert(animation.parent == overlayText.parent and animation.loop == "BOUNCE")
assert(animation.animation.from == 0.8 and animation.animation.to == 0.2)
assert(animation.animation.duration == 0.5)
local formatter = overlayButton.durationOptions.textFormatter
assert(formatter == formatters[2] and #formatter.rules == 2)
local image = formatter.rules[1].format
assert(image:find("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", 1, true))
assert(image:find(":10:10:0:0:1:1:0:1:0:1:255:255:255|t", 1, true))
local function formatDuration(seconds)
    local rule
    for _, candidate in ipairs(formatter.rules) do
        if seconds >= candidate.threshold then rule = candidate end
    end
    local value = rule.rounding == Enum.NumericRuleFormatRounding.Up and math.ceil(seconds) or math.floor(seconds)
    if rule.min then value = math.max(value, rule.min) end
    if rule.components then
        value = math.ceil(value / rule.components[1].div)
    end
    return string.format(rule.format, value)
end
assert(formatDuration(0.1) == image and formatDuration(1.1) == image)
assert(formatDuration(2.9) == image and formatDuration(3) == image)
assert(formatDuration(4.9) == image and formatDuration(5) == "")
assert(formatDuration(5.1) == "" and formatDuration(91) == "")

spec.styles.Buff = "ICON"
FoxFrames:UpdateDots({ unit = "player" })
local iconFormatter = buttons[#buttons].durationOptions.textFormatter
assert(iconFormatter ~= formatter and iconFormatter.rules[1].format:find("WHITE8X8", 1, true))
assert(iconFormatter.rules[1].format:find(":10:10:0:0:1:1:0:1:0:1:255:30:30|t", 1, true))
assert(buttons[#buttons].shownAnimation.animation.from == 0.8)
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons].durationOptions.textFormatter == iconFormatter and #formatters == 3)
dotSize = 24
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons].durationText.size == 24)
assert(buttons[#buttons].durationOptions.textFormatter.rules[1].format:find(":24:24:", 1, true))
spec.styles.Buff = nil
FoxFrames:UpdateDots({ unit = "player" })
local largeDotImage = buttons[#buttons].durationOptions.textFormatter.rules[1].format
assert(largeDotImage:find("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", 1, true))
assert(largeDotImage:find(":24:24:0:0:1:1:0:1:0:1:255:255:255|t", 1, true))
dotSize = 10

local previewButton
local function previewContainer(parent)
    local container = frame(parent)
    function container:AddAuraGroup(_, _, options)
        previewButton = frame(self)
        previewButton._ffDotPreview = true
        options.initializeFrame(previewButton)
    end
    return container
end
spec.styles.Buff = "ICON"
FoxFrames:UpdateDots({ unit = "player" }, previewContainer)
assert(not previewButton.durationText, "preview must not bind real aura durations")
assert(lastText.text:find("WHITE8X8", 1, true))
assert(lastAnimation.played and lastAnimation.parent == lastText.parent)

spec.styles.Buff = nil
FoxFrames:UpdateDots({ unit = "player" }, previewContainer)
assert(not previewButton.durationText, "preview must not bind real aura durations")
assert(lastText.text == image and lastAnimation.played and lastAnimation.parent == lastText.parent)

assert(FoxFrames:SetDotDebugExpiryPulse(false) and rebuilds == 3)
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons].durationOptions.textFormatter == countdownFormatter)
assert(not buttons[#buttons].shownAnimation)
FoxFrames:UpdateDots({ unit = "player" }, previewContainer)
assert(lastText.text == "2" and lastText.color[1] == 1)
assert(lastText.point[2] == lastText.parent and lastText.width == 20 and lastText.justifyH == "CENTER")

spec.noFlash = { Buff = true }
FoxFrames:UpdateDots({ unit = "player" })
assert(not buttons[#buttons].pandemicAnimation and buttons[#buttons].durationText,
    "countdown should work independently of the pandemic flash")
spec.noFlash = nil

FoxFrames:SetDotCountdownThreshold("Buff", 0)
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0 and rebuilds == 4)
FoxFrames:UpdateDots({ unit = "player" })
assert(not buttons[#buttons].durationText)

FoxFrames:SetDotCountdownThreshold("Buff", 5)
rawset(_G, "C_StringUtil", nil)
FoxFrames:UpdateDots({ unit = "player" })
assert(#messages == 1 and messages[1]:find("Dot countdown could not be enabled", 1, true))
FoxFrames:UpdateDots({ unit = "player" })
assert(#messages == 1, "setup errors should not spam chat")
FoxFrames:SetDotCountdownThreshold("Buff", 0)

FoxFrames:SetDotCountdownThreshold("Buff", 5)
FoxFrames:ResetDots()
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0, "reset should disable the specialization's countdowns")

local specID = 101
rawset(_G, "GetSpecialization", function() return 1 end)
rawset(_G, "GetSpecializationInfo", function() return specID end)
assert(FoxFrames:GetDotStyle("Buff") == "DOT" and FoxFrames:GetDotStyle("Other") == "DOT")
assert(not pcall(FoxFrames.SetDotStyle, FoxFrames, "Buff", "INVALID"))
FoxFrames:SetDotStyle("Buff", "ICON")
assert(FoxFrames:GetDotStyle("Buff") == "ICON" and FoxFrames:GetDotStyle("Other") == "DOT")
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0)
assert(not pcall(FoxFrames.SetDotCountdownThreshold, FoxFrames, "Buff", -1))
assert(not pcall(FoxFrames.SetDotCountdownThreshold, FoxFrames, "Buff", 61))
assert(not pcall(FoxFrames.SetDotCountdownThreshold, FoxFrames, "Buff", 1.5))
FoxFrames:SetDotCountdownThreshold("Buff", 60)
FoxFrames:SetDotCountdownThreshold("Other", 1)
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 60 and FoxFrames:GetDotCountdownThreshold("Other") == 1)
local originalGetDotList = FoxFrames.GetDotList
function FoxFrames:GetDotList(group) return group == "primary" and { "Buff", "Other" } or {} end
rawset(_G, "C_StringUtil", {
    CreateNumericRuleFormatter = function()
        local newFormatter = { rules = {} }
        function newFormatter:AddBreakpoint(rule) self.rules[#self.rules + 1] = rule end
        return newFormatter
    end,
})
local firstButton = #buttons + 1
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[firstButton].durationOptions.textFormatter.rules[2].threshold == 60)
assert(buttons[firstButton + 1].durationOptions.textFormatter.rules[2].threshold == 1)
assert(buttons[firstButton].icon.parent ~= buttons[firstButton], "icon-style buff must display its icon")
assert(buttons[firstButton + 1].icon.parent == buttons[firstButton + 1], "dot-style buff must hide its icon")
assert(buttons[firstButton].durationOptions.textFormatter ~= buttons[firstButton + 1].durationOptions.textFormatter)
local sixtyFormatter = buttons[firstButton].durationOptions.textFormatter
local oneFormatter = buttons[firstButton + 1].durationOptions.textFormatter
for _, example in ipairs({ { sixtyFormatter, 60 }, { oneFormatter, 1 } }) do
    local rules, threshold = example[1].rules, example[2]
    assert(rules[1].rounding == Enum.NumericRuleFormatRounding.Down and rules[1].min == 0)
    assert(rules[2].threshold == threshold and rules[2].format == "")
    assert(string.format(rules[1].format, math.floor(threshold - 0.1)) == tostring(threshold - 1))
end
FoxFrames:UpdateDots({ unit = "player" })
assert(buttons[#buttons - 1].durationOptions.textFormatter == sixtyFormatter)
assert(buttons[#buttons].durationOptions.textFormatter == oneFormatter)
specID = 102
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0, "other specializations start with countdowns disabled")
assert(FoxFrames:GetDotStyle("Buff") == "DOT", "buff style must be independent across specializations")
FoxFrames:SetDotStyle("Other", "ICON")
FoxFrames:SetDotCountdownThreshold("Other", 5)
specID = 101
assert(FoxFrames:GetDotStyle("Buff") == "ICON" and FoxFrames:GetDotStyle("Other") == "DOT")
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 60 and FoxFrames:GetDotCountdownThreshold("Other") == 1)
local currentSpec = profile.dots.specs[101]
currentSpec.countdowns = { Legacy = true }
currentSpec.countdownThresholds = { Legacy = 30, PreviouslyOff = 20 }
assert(FoxFrames:GetDotCountdownThreshold("Legacy") == 30)
assert(FoxFrames:GetDotCountdownThreshold("PreviouslyOff") == 0)
FoxFrames:SetDotCountdownThreshold("Legacy", 0)
assert(FoxFrames:GetDotCountdownThreshold("Legacy") == 0, "zero must override a previously enabled countdown")
FoxFrames:SetDotCountdownThreshold("PreviouslyOff", 5)
assert(FoxFrames:GetDotCountdownThreshold("PreviouslyOff") == 5, "setting a threshold must enable a previously disabled countdown")
FoxFrames:SetDotCountdownThreshold("Buff", 0)
firstButton = #buttons + 1
FoxFrames:UpdateDots({ unit = "player" })
assert(not buttons[firstButton].durationText and buttons[firstButton + 1].durationText,
    "zero must suppress only the selected buff countdown")
FoxFrames:ResetDots()
assert(FoxFrames:GetDotCountdownThreshold("Buff") == 0)
assert(FoxFrames:GetDotStyle("Buff") == "DOT", "reset should restore the default buff style")
specID = 102
assert(FoxFrames:GetDotCountdownThreshold("Other") == 5, "reset must not clear other specializations")
assert(FoxFrames:GetDotStyle("Other") == "ICON", "reset must not clear other specialization styles")
FoxFrames.GetDotList = originalGetDotList

rawset(string, "trim", function(value) return value:match("^%s*(.-)%s*$") end)
rawset(_G, "LibStub", function()
    return { NewAddon = function() return FoxFrames end }
end)
addon.Utils.GetLogChatFrame = function() return nil end
addon.Utils.SetDebugEnabled = function(_, enabled) debugEnabled = enabled end
assert(loadfile("Modules/FoxFrames.lua"))("FoxFrames", addon)
function FoxFrames:UpdateToolbar() end
debugEnabled = false
FoxFrames:SlashCommand("debug dots pulse on")
assert(not FoxFrames:GetDotDebugExpiryPulse())
assert(messages[#messages]:find("Enable debug logging", 1, true))
FoxFrames:SlashCommand("debug on")
FoxFrames:SlashCommand("debug dots pulse on")
assert(FoxFrames:GetDotDebugExpiryPulse())
FoxFrames:SlashCommand("debug dots always")
assert(FoxFrames:GetDotDebugExpiryPulse() and debugEnabled, "removed log mode must not toggle debug logging")
assert(messages[#messages]:find("Usage:", 1, true))
FoxFrames:SlashCommand("debug dots pulse invalid")
assert(FoxFrames:GetDotDebugExpiryPulse())
assert(messages[#messages]:find("Usage:", 1, true))
FoxFrames:SlashCommand("debug off")
assert(not FoxFrames:GetDotDebugExpiryPulse())
FoxFrames:SlashCommand("debug on")
assert(not FoxFrames:GetDotDebugExpiryPulse(), "debug pulse must not reactivate when logging is re-enabled")
FoxFrames:SlashCommand("debug dots pulse on")
FoxFrames:SlashCommand("debug dots pulse off")
assert(not FoxFrames:GetDotDebugExpiryPulse())

print("Dot behavior tests passed")
