local _, addon = ...

-- A Blizzard ButtonFrameTemplate panel styled like Cooldown Manager's settings window: portrait, no
-- button bar, the character-panel background behind the inset, and a toolbar band under the title.
local Panel = {}

-- Returns the frame and its toolbar. Callers place the frame and fill the toolbar.
function Panel:Create(parent, title, portrait, name)
    local frame = CreateFrame("Frame", name, parent, "ButtonFrameTemplate")
    frame:SetTitle(title)
    frame:SetPortraitToAsset(portrait)
    ButtonFrameTemplate_HideButtonBar(frame)

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("character-panel-background")
    background:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT")
    background:SetPoint("BOTTOMRIGHT", frame.Inset, "BOTTOMRIGHT")

    local toolbar = addon.FormRows:CreateToolbar(frame)
    toolbar:SetPoint("TOPLEFT", frame.TitleContainer, "BOTTOMLEFT", 8, -3)
    toolbar:SetPoint("BOTTOMRIGHT", frame.Inset, "TOPRIGHT", -8, -3)
    frame.Toolbar = toolbar
    return frame, toolbar
end

addon.Panel = Panel
