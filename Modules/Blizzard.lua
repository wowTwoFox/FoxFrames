local addonName, addon = ...

local Utils = addon.Utils

local Object = {}
Object.__index = Object

function Object:New()
    local instance = setmetatable({}, Object)
    return instance
end

local function IsManagedUnitFrame(frame)
    if frame == nil or type(frame) == "string" then
        return false
    end

    if type(frame.unit) == "string" then
        if (issecretvalue and issecretvalue(frame.unit)) or frame.unit ~= "" then
            return true
        end
    end

    if frame.frameType == "raid" then
        return true
    end

    return type(frame.GetObjectType) == "function"
end

local function NormalizeMemberUnitFrames(frames)
    if type(frames) ~= "table" then
        return {}
    end

    local normalized = {}

    -- Most Blizzard unit frame containers use a 1-indexed array. Preserve order
    -- for those containers but still filter out non-frame sentinel entries.
    if rawget(frames, 1) ~= nil then
        for _, frame in ipairs(frames) do
            if IsManagedUnitFrame(frame) then
                normalized[#normalized + 1] = frame
            end
        end
        return normalized
    end

    for _, frame in pairs(frames) do
        if IsManagedUnitFrame(frame) then
            normalized[#normalized + 1] = frame
        end
    end
    return normalized
end

local function GetPartyMemberUnitFrames()
    if not (CompactPartyFrame and CompactPartyFrame.memberUnitFrames) then
        Utils:Log("ERROR: Party frames not found", CompactPartyFrame)
        return {}
    end

    return NormalizeMemberUnitFrames(CompactPartyFrame.memberUnitFrames)
end

local function GetRaidMemberUnitFrames()
    if not (CompactRaidFrameContainer and CompactRaidFrameContainer.flowFrames) then
        Utils:Log("ERROR: Raid frames not found", CompactRaidFrameContainer)
        return {}
    end

    return NormalizeMemberUnitFrames(CompactRaidFrameContainer.flowFrames)
end

function Object:GetFrames()
    if self:InRaidGroup() then
        return GetRaidMemberUnitFrames()
    end

    return GetPartyMemberUnitFrames()
end

function Object:IsManagedFrame(frame)
    if not frame then return false end
    local frames
    if self:InRaidGroup() then
        frames = CompactRaidFrameContainer and CompactRaidFrameContainer.flowFrames
    else
        frames = CompactPartyFrame and CompactPartyFrame.memberUnitFrames
    end
    if type(frames) ~= "table" then return false end
    for _, managed in pairs(frames) do
        if managed == frame then return true end
    end
    return false
end

function Object:InRaidGroup()
    return IsInRaid()
end

function Object:InPartyGroup()
    return IsInGroup() and (not IsInRaid())
end

function Object:InSoloMode()
    return not IsInGroup()
end

function Object:GetClassTokenForUnit(unit)
    if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) or unit == "" then
        return nil
    end

    if type(UnitClass) ~= "function" then
        return nil
    end

    local _, classToken = UnitClass(unit)
    if (issecretvalue and issecretvalue(classToken)) or not classToken then
        return nil
    end
    return classToken
end

function Object:GetClassColorForClassToken(classToken)
    if type(classToken) ~= "string" or (issecretvalue and issecretvalue(classToken)) then
        return nil
    end

    if C_ClassColor and C_ClassColor.GetClassColor then
        local color = C_ClassColor.GetClassColor(classToken)
        if color then
            return color.r, color.g, color.b
        end
    end

    if RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken] then
        local color = RAID_CLASS_COLORS[classToken]
        return color.r, color.g, color.b
    end

    return nil
end

function Object:GetClassColorForUnit(unit)
    return self:GetClassColorForClassToken(self:GetClassTokenForUnit(unit))
end

local function GetBuiltInEditModeLayoutName(layoutIndex)
    if layoutIndex == 1 then
        return rawget(_G, "LAYOUT_STYLE_MODERN") or "Modern"
    end
    if layoutIndex == 2 then
        return rawget(_G, "LAYOUT_STYLE_CLASSIC") or "Classic"
    end
    return nil
end

function Object:GetCurrentEditModeLayout()
    if not (C_EditMode and C_EditMode.GetLayouts) then
        return nil
    end

    local ok, layouts = pcall(C_EditMode.GetLayouts)
    if not ok or type(layouts) ~= "table" then
        return nil
    end

    if type(layouts.activeLayout) ~= "number" then
        return nil
    end

    local builtInName = GetBuiltInEditModeLayoutName(layouts.activeLayout)
    if builtInName then
        return {
            layoutIndex = layouts.activeLayout,
            layoutName = builtInName,
        }
    end

    local customIndex = layouts.activeLayout - 2
    return layouts.layouts and layouts.layouts[customIndex]
end

addon.Blizzard = Object:New()