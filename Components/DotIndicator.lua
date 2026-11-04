local _, addon = ...

local DotIndicator = {}
addon.DotIndicator = DotIndicator

local DOT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local DOT_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local function CreateLayer(parent, layer, size, grow)
    local texture = parent:CreateTexture(nil, layer, nil, grow > 0 and 0 or 1)
    texture:SetSize(size + grow * 2, size + grow * 2)
    texture:SetPoint("CENTER")
    texture:SetTexture(DOT_TEXTURE)

    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture(DOT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)
    return texture
end

function DotIndicator:Create(parent, size)
    local indicator = {
        Border = CreateLayer(parent, "ARTWORK", size, 1),
        Fill = CreateLayer(parent, "OVERLAY", size, 0),
        Sheen = CreateLayer(parent, "OVERLAY", size, 0),
    }
    indicator.Border:SetVertexColor(0, 0, 0, 0.5)
    indicator.Sheen:SetDrawLayer("OVERLAY", 2)
    indicator.Sheen:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.35), CreateColor(1, 1, 1, 0.35))
    return indicator
end

function DotIndicator:SetColor(indicator, r, g, b)
    indicator.Fill:SetVertexColor(r, g, b, 1)
end
