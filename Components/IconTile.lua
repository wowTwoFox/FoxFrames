local _, addon = ...

-- A Cooldown Manager style icon tile with an animated selection glow. Callers own the data: they set
-- tile.Icon's texture and the selected state, and the mouse scripts.
local IconTile = {
    SIZE = 38,
}

function IconTile:Create(parent, size)
    size = size or self.SIZE
    local tile = CreateFrame("Frame", nil, parent, "CooldownViewerSettingsItemTemplate")
    tile:SetSize(size, size)
    if tile.Highlight then
        tile.Highlight:Hide()
    end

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
    end
    tile.SelectionGlow:Hide()
    return tile
end

function IconTile:SetSize(tile, size)
    tile:SetSize(size, size)
    if tile.HasSelectionGlow then
        tile.SelectionGlow:SetSize(size * 1.5, size * 1.5)
    end
end

function IconTile:SetSelected(tile, selected)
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

addon.IconTile = IconTile
