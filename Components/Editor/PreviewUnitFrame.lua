local _, addon = ...

local Blizzard = assert(addon.Blizzard, "FoxFrames: Blizzard missing (load order issue)")
local PreviewUnitFrame = { BORDER_OUTSET = 3 }
addon.PreviewUnitFrame = PreviewUnitFrame

local DEFAULT_WIDTH, DEFAULT_HEIGHT = 110, 46
local MAX_WIDTH, MAX_HEIGHT = 220, 72
local DEFAULT_POWER_HEIGHT = 6
local BORDER_OUTSET = PreviewUnitFrame.BORDER_OUTSET
local DEFAULT_BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local ROLE_TEXTURE = "Interface\\LFGFrame\\UI-LFG-ICON-ROLES"

local function IsUsableSize(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number" and value > 0
end

local function GetPlayerClassColor()
    local _, classToken = UnitClass("player")
    local color
    if C_ClassColor and C_ClassColor.GetClassColor then
        color = C_ClassColor.GetClassColor(classToken)
    end
    if not color and RAID_CLASS_COLORS then
        color = RAID_CLASS_COLORS[classToken]
    end
    return assert(color, "FoxFrames: player class color unavailable")
end

local function GetPlayerName()
    if addon.ClientFlavor.isForever then
        local firstName, lastName = UnitNameUnmodified("player")
        assert(firstName, "FoxFrames: player name unavailable")
        if lastName and lastName ~= "" then
            return firstName .. " " .. lastName
        end
        return firstName
    end
    return assert(UnitName("player"), "FoxFrames: player name unavailable")
end

local function CreateBar(parent, r, g, b, value, texture)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(texture)
    bar:SetStatusBarColor(r, g, b)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(value)
    bar.Background = bar:CreateTexture(nil, "BACKGROUND")
    bar.Background:SetAllPoints(bar)
    bar.Background:SetColorTexture(r * 0.25, g * 0.25, b * 0.25, 1)
    return bar
end

function PreviewUnitFrame:Create(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(DEFAULT_WIDTH, DEFAULT_HEIGHT)
    frame.unit = "player"
    frame.Background = frame:CreateTexture(nil, "BACKGROUND")
    frame.Background:SetAllPoints(frame)
    frame.Background:SetColorTexture(0, 0, 0, 1)

    local classColor = GetPlayerClassColor()
    frame.healthBar = CreateBar(frame, classColor.r, classColor.g, classColor.b, 0.82, DEFAULT_BAR_TEXTURE)
    frame.powerBar = CreateBar(frame, 0, 0, 0.75, 0.64, "Interface\\Buttons\\WHITE8X8")
    frame.name = frame.healthBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.name:SetText(GetPlayerName())

    -- Use Blizzard's group border artwork with compact, symmetric padding for a single unit.
    frame.Border = CreateFrame("Frame", nil, frame)
    frame.Border:SetPoint("TOPLEFT", frame, "TOPLEFT", -BORDER_OUTSET, BORDER_OUTSET)
    frame.Border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", BORDER_OUTSET, -BORDER_OUTSET)
    frame.Border:SetFrameLevel(frame:GetFrameLevel())
    frame.Border.Background = frame.Border:CreateTexture(nil, "ARTWORK")
    frame.Border.Background:SetAllPoints(frame.Border)
    frame.Border.Background:SetAtlas("options_frame_child")

    frame.roleIcon = CreateFrame("Frame", nil, frame)
    frame.roleIcon:SetSize(14, 14)
    frame.roleIcon:SetFrameLevel(frame:GetFrameLevel() + 10)
    frame.roleIcon.Texture = frame.roleIcon:CreateTexture(nil, "OVERLAY")
    frame.roleIcon.Texture:SetSize(18, 18)
    frame.roleIcon.Texture:SetPoint("CENTER", frame.roleIcon, "CENTER", 1, -1)
    frame.roleIcon.Texture:Show()
    if not addon.ClientFlavor.isForever then
        frame.roleIcon.Texture:SetAtlas(GetMicroIconForRole("HEALER"))
    else
        local left, right, top, bottom
        if GetTexCoordsForRole then
            left, right, top, bottom = GetTexCoordsForRole("HEALER")
        end
        if left and right and top and bottom then
            frame.roleIcon.Texture:SetTexture(ROLE_TEXTURE)
            frame.roleIcon.Texture:SetTexCoord(left, right, top, bottom)
        else
            frame.roleIcon.Texture:SetAtlas("roleicon-tiny-healer")
        end
    end

    function frame.GetPowerBarUsedHeight(target)
        return target.powerBarUsedHeight
    end
    self:MatchRealFrame(frame)
    return frame
end

-- Only layout and texture come from live frames; the bars always show sample values.
function PreviewUnitFrame:MatchRealFrame(frame, showPowerBar)
    local width, height, texture = DEFAULT_WIDTH, DEFAULT_HEIGHT, DEFAULT_BAR_TEXTURE
    local real = Blizzard:GetFrames()[1]
    frame.layoutSource = real
    local powerHeight = frame.lastPowerBarHeight or DEFAULT_POWER_HEIGHT
    if real then
        local ok, realWidth, realHeight = pcall(function()
            return real:GetWidth(), real:GetHeight()
        end)
        if ok and IsUsableSize(realWidth) and IsUsableSize(realHeight) then
            width = math.min(realWidth, MAX_WIDTH)
            height = math.min(realHeight, MAX_HEIGHT)
        end
        local barOk, barTexture = pcall(function()
            return real.healthBar:GetStatusBarTexture():GetTexture()
        end)
        if barOk and not (issecretvalue and issecretvalue(barTexture)) and barTexture then
            texture = barTexture
        end
        if real.GetPowerBarUsedHeight then
            local powerOk, realPowerHeight = pcall(real.GetPowerBarUsedHeight, real)
            if powerOk and IsUsableSize(realPowerHeight) then
                powerHeight = realPowerHeight
                if realPowerHeight > 1 then frame.lastPowerBarHeight = realPowerHeight end
            elseif powerOk and not (issecretvalue and issecretvalue(realPowerHeight)) and realPowerHeight == 0 then
                powerHeight = 0
            end
        end
    end
    if showPowerBar == false then
        powerHeight = 0
    elseif showPowerBar == true and powerHeight <= 1 then
        powerHeight = frame.lastPowerBarHeight or DEFAULT_POWER_HEIGHT
    end
    powerHeight = math.min(math.max(powerHeight, 0), math.max(height - 3, 0))
    frame.powerBarUsedHeight = powerHeight
    frame:SetSize(width, height)
    FoxFrames:ApplyHealthBarTexture(frame.healthBar, texture)
    frame.healthBar:ClearAllPoints()
    frame.healthBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    frame.healthBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1 + powerHeight)
    frame.powerBar:ClearAllPoints()
    frame.powerBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    frame.powerBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    frame.powerBar:SetHeight(math.max(powerHeight - 1, 0))
    frame.powerBar:SetShown(powerHeight > 1)

    local modes = Enum and Enum.RaidAuraOrganizationType
    local layout
    if real and real.GetAuraOrganizationType then
        local ok, value = pcall(real.GetAuraOrganizationType, real)
        if ok and not (issecretvalue and issecretvalue(value)) then layout = value end
    end
    local legacy = modes and modes.Legacy ~= nil and layout == modes.Legacy
    local buffsRight = modes and modes.BuffsRightDebuffsLeft ~= nil
        and layout == modes.BuffsRightDebuffsLeft
    frame.roleIcon:ClearAllPoints()
    frame.roleIcon:SetPoint(buffsRight and "TOPRIGHT" or "TOPLEFT", frame,
        buffsRight and "TOPRIGHT" or "TOPLEFT", buffsRight and -3 or 3, -2)
    frame.name:ClearAllPoints()
    if legacy or buffsRight then
        local roleWidth = frame.roleIcon:GetWidth()
        frame.name:SetPoint("TOPLEFT", frame, "TOPLEFT", roleWidth + 3, -3)
        frame.name:SetPoint("TOPRIGHT", frame, "TOPRIGHT", buffsRight and -roleWidth - 3 or -3, -3)
        frame.name:SetJustifyH(legacy and "LEFT" or "CENTER")
    else
        frame.name:SetPoint("CENTER", frame, "CENTER")
        frame.name:SetJustifyH("CENTER")
    end
end
