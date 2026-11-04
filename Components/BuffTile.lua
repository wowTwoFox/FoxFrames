local _, addon = ...

-- A Cooldown Manager style icon tile with a colored dot underneath and an animated selection glow.
-- Callers own the data: they set tile.Icon's texture, the dot color and the selected state.
local BuffTile = {
    SIZE = 38,
    DOT_SIZE = 8,
    DOT_GAP = 2,
}

function BuffTile:Create(parent)
    local size = self.SIZE
    local tile = CreateFrame("Frame", nil, parent, "CooldownViewerSettingsItemTemplate")
    tile:SetSize(size, size)

    tile.SelectionGlow = tile:CreateTexture(nil, "OVERLAY", nil, 7)
    tile.HasSelectionGlow = pcall(tile.SelectionGlow.SetAtlas, tile.SelectionGlow,
        "UI-HUD-ActionBar-Proc-Loop-Flipbook")
    if tile.HasSelectionGlow then
        tile.SelectionGlow:SetPoint("CENTER", tile.Icon, "CENTER")
        tile.SelectionGlow:SetSize(size * 1.5, size * 1.5)
        tile.SelectionGlow:SetBlendMode("ADD")
        tile.SelectionGlow:SetVertexColor(0.35, 0.75, 1, 0.65)

        tile.SelectionGlowAnimation = tile.SelectionGlow:CreateAnimationGroup()
        tile.SelectionGlowAnimation:SetLooping("REPEAT")
        local flipbook = tile.SelectionGlowAnimation:CreateAnimation("FlipBook")
        flipbook:SetFlipBookRows(6)
        flipbook:SetFlipBookColumns(5)
        flipbook:SetFlipBookFrames(30)
        flipbook:SetDuration(1)
    else
        tile.SelectionGlow:Hide()
    end

    tile.Dot = CreateFrame("Frame", nil, tile)
    tile.Dot:SetSize(self.DOT_SIZE, self.DOT_SIZE)
    tile.Dot:SetPoint("TOP", tile, "BOTTOM", 0, -self.DOT_GAP)
    tile.Dot.Indicator = addon.DotIndicator:Create(tile.Dot, self.DOT_SIZE)
    return tile
end

function BuffTile:SetDotColor(tile, r, g, b)
    addon.DotIndicator:SetColor(tile.Dot.Indicator, r, g, b)
end

function BuffTile:SetSelected(tile, selected)
    if not tile.HasSelectionGlow then
        return
    end
    if selected then
        tile.SelectionGlow:Show()
        if tile.SelectionGlowAnimation and not tile.SelectionGlowAnimation:IsPlaying() then
            tile.SelectionGlowAnimation:Play()
        end
    else
        if tile.SelectionGlowAnimation then
            tile.SelectionGlowAnimation:Stop()
        end
        tile.SelectionGlow:Hide()
    end
end

addon.BuffTile = BuffTile
