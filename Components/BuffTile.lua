local _, addon = ...

-- An IconTile with a colored dot underneath.
local IconTile = assert(addon.IconTile, "FoxFrames: IconTile missing (load order issue)")

local BuffTile = {
    SIZE = IconTile.SIZE,
    DOT_SIZE = 8,
    DOT_GAP = 2,
}

function BuffTile:Create(parent)
    local tile = IconTile:Create(parent, self.SIZE)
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
    IconTile:SetSelected(tile, selected)
end

addon.BuffTile = BuffTile
