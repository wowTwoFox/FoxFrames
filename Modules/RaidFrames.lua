local addonName, addon = ...

local FF = assert(FoxFrames, "FoxFrames: global FoxFrames missing (load order issue)")

local Utils = addon.Utils
local Blizzard = addon.Blizzard
local DB = addon.DB

-- Each styled text element: DB element key plus the CompactUnitFrame field holding its FontString.
local ELEMENTS = {
    NAME = { key = DB.ELEMENTS.NAME, field = "name" },
    STATUS = { key = DB.ELEMENTS.STATUS, field = "statusText" },
}

local function ApplyAnchor(frame, element, isRaid)
    local fontString = Utils:EnsureFontString(frame and frame[element.field])
    if not (fontString and fontString.ClearAllPoints and fontString.SetPoint) then
        return
    end

    if not DB:IsElementFrameCustomized(element.key, isRaid) then
        if fontString._ffPointCustomized then
            Utils:RevertCustomPoint(fontString)
        end
        return
    end

    local point, relativePoint, target, offsetX, offsetY = DB:GetElementAnchors(element.key, isRaid)
    local relativeTo = frame
    if target == DB.FRAME_ANCHOR_TARGETS.HEALTHBAR and frame.healthBar then
        relativeTo = frame.healthBar
    end

    Utils:RevertingClearAllPoints(fontString)
    Utils:SetRevertingPoint(fontString, point, relativeTo, relativePoint, offsetX, offsetY)
end

local function ApplyColor(frame, element, isRaid)
    local fontString = Utils:EnsureFontString(frame and frame[element.field])
    if not (fontString and fontString.SetTextColor) then
        return
    end

    local colorMode = DB:GetElementColorMode(element.key, isRaid)
    if colorMode == DB.COLOR_MODES.DEFAULT then
        if fontString._ffFontColorCustomized then
            Utils:RevertCustomFontColor(fontString)
        end
        return
    end

    local r, g, b, a = DB:GetElementColor(element.key, isRaid)
    if colorMode == DB.COLOR_MODES.CLASS then
        local classR, classG, classB = Blizzard:GetClassColorForUnit(frame.unit)
        if classR and classG and classB then
            r, g, b = classR, classG, classB
        end
    end
    Utils:SetRevertingTextColor(fontString, r, g, b, a)
end

local function ApplyFontSize(frame, element, isRaid)
    local fontString = Utils:EnsureFontString(frame and frame[element.field])
    if not (fontString and fontString.GetFont and fontString.SetFont) then
        return
    end

    if not DB:IsElementTextCustomized(element.key, isRaid) then
        if fontString._ffFontCustomized then
            Utils:RevertCustomFont(fontString)
        end
        return
    end

    local size = DB:GetElementFontSize(element.key, isRaid)
    local fontFile, _, flags = fontString:GetFont()
    if flags ~= nil then
        Utils:SetRevertingFont(fontString, fontFile, size, flags)
    else
        Utils:SetRevertingFont(fontString, fontFile, size)
    end
end

local APPLIERS = { ApplyAnchor, ApplyColor, ApplyFontSize }

-- A failure on one frame or element must not stop the others from being styled.
local function ApplyElement(frame, element, isRaid)
    for _, apply in ipairs(APPLIERS) do
        local ok, err = pcall(apply, frame, element, isRaid)
        if not ok then
            Utils:Log("ERROR: applying", element.key, "failed:", err)
        end
    end
end

local function ApplyElementToAllFrames(element)
    local isRaid = Blizzard:InRaidGroup() == true
    for _, frame in ipairs(Blizzard:GetFrames()) do
        ApplyElement(frame, element, isRaid)
    end
end

function FF:ApplyPlayerNameSettingsForFrame(frame)
    ApplyElement(frame, ELEMENTS.NAME, Blizzard:InRaidGroup() == true)
end

function FF:ApplyPlayerStatusSettingsForFrame(frame)
    ApplyElement(frame, ELEMENTS.STATUS, Blizzard:InRaidGroup() == true)
end

function FF:ApplyPlayerNameSettings()
    ApplyElementToAllFrames(ELEMENTS.NAME)
end

function FF:ApplyPlayerStatusSettings()
    ApplyElementToAllFrames(ELEMENTS.STATUS)
end
