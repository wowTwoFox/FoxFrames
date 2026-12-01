local _, addon = ...
local FF, DB = FoxFrames, addon.DB
local FormRows, ScrollContent = addon.FormRows, addon.ScrollContent
local CollapsibleSection = addon.CollapsibleSection

local Page = {}
addon.FramesSettings = Page

function FF:OpenSettings()
    addon.PositionEditor:OpenSettings()
end

function Page:Create(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "ScrollFrameTemplate")
    ScrollContent:Layout(scroll, parent)
    local content = ScrollContent:Create(scroll, 320, 1)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(frame, delta)
        frame:SetVerticalScroll(math.max(0, math.min(frame:GetVerticalScrollRange(),
            frame:GetVerticalScroll() - delta * 40)))
    end)
    self.Scroll, self.Content, self.sections = scroll, content, {}

    local function Section(title)
        local section = CollapsibleSection:Create(content, title, function() self:Layout() end)
        section.rows = {}
        self.sections[#self.sections + 1] = section
        return section
    end
    local function Row(section, label, description)
        local row, _, column = FormRows:CreateSettingsRow(section.Content, label, 0, 0, 160, description)
        section.rows[#section.rows + 1] = row
        return row, column
    end
    self.updates = {}
    local function Checkbox(section, label, get, set, description)
        local _, column = Row(section, label, description)
        local update = FormRows:CreateCheckbox(column, function(value)
            set(value)
            self:Refresh()
        end)
        self.updates[#self.updates + 1] = function() update(get()) end
    end
    local function Dropdown(section, label, choices, get, set, description)
        local row, column = Row(section, label, description)
        local update, button = FormRows:CreateSingleSelectDropdown(column, choices,
            function(value) return get() == value end, function(value)
                set(value)
                self:Refresh()
            end)
        self.updates[#self.updates + 1] = function() update(get()) end
        return row, button
    end
    local function Write(path, value, changed)
        if not DB.storage:SetValue(path, value) then
            FF:Print("Could not save " .. path .. ".")
            return
        end
        changed()
    end
    local function StoredCheckbox(section, label, path, changed, description)
        Checkbox(section, label, function() return DB.storage:GetValueAtPath(path) == true end,
            function(value) Write(path, value, changed) end, description)
    end

    local general = Section("General")
    Checkbox(general, "Show Minimap Button", function() return addon.MinimapButton:GetShowPreference() end,
        function(value)
            addon.GlobalsDB.db.global.showMinimapButton = value
            addon.MinimapButton:UpdateVisibility()
        end, "Show the FoxFrames Edit Positions button on the minimap.")

    local player = Section("Player Frame")
    Dropdown(player, "Show Player Frame", {
        values = { DB.PLAYER_FRAME_SHOW_TYPES.ALWAYS, DB.PLAYER_FRAME_SHOW_TYPES.SOLO, DB.PLAYER_FRAME_SHOW_TYPES.NEVER },
        labels = {
            [DB.PLAYER_FRAME_SHOW_TYPES.ALWAYS] = "Always",
            [DB.PLAYER_FRAME_SHOW_TYPES.SOLO] = "Solo",
            [DB.PLAYER_FRAME_SHOW_TYPES.NEVER] = "Never",
        },
    }, function() return DB.storage:GetValueAtPath("profile.playerFrame.showType") end,
        function(value) Write("profile.playerFrame.showType", value, function() FF:ShowPlayerFrameIfNeeded() end) end,
        "Control when the player frame is shown.")

    local party = Section("Party Frames")
    local warning = party.Content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    warning:SetJustifyH("LEFT")
    warning:SetWordWrap(true)
    warning:SetText("Warning: Enable Use Raid-Style Party Frames in Edit Mode to apply FoxFrames settings in a party. Show In Solo still works.")
    warning:SetHeight(42)
    party.rows[#party.rows + 1] = warning
    self.warning = warning
    StoredCheckbox(party, "Show In Solo", "profile.partyFrame.showInSolo",
        function() FF:ShowPartyFrameIfNeeded() end, "Show the compact party frame while solo.")
    StoredCheckbox(party, "Show Title", "profile.partyFrame.showTitle",
        function() FF:ShowPartyFrameTitleIfNeeded() end, "Toggle the party frame title.")
    StoredCheckbox(party, "Allow Any Anchoring", "profile.partyFrame.allowAnyAnchoring",
        function() FF:SetAllowAnyAnchoring() end,
        "Allows other anchor points. Re-anchor the party frames after changing this setting.")

    local raid = Section("Raid Frames")
    Checkbox(raid, "Use Class Colors", function() return BlizzardSettings:GetClassColorSetting() end,
        function(value) BlizzardSettings:SetClassColorSetting(value) end,
        "Use class colors on health bars in raids and raid-style parties.")
    local texturePath = "profile.partyFrame.healthBar.texture"
    local customPath = "profile.partyFrame.healthBar.useCustomTexture"
    local textures = addon.SettingsCommon:GetTextures()
    StoredCheckbox(raid, "Use Custom Health Bar Texture", customPath, function()
        local path = DB.storage:GetValueAtPath(texturePath)
        if DB.storage:GetValueAtPath(customPath) and (type(path) ~= "string" or path == "") then
            if not DB.storage:SetValue(texturePath, textures[1].path) then
                FF:Print("Could not save " .. texturePath .. ".")
            end
        end
        FF:UpdateFrames()
    end, "Use a custom health bar texture in raids and raid-style parties.")
    local textureChoices = { values = {}, labels = {} }
    for _, texture in ipairs(textures) do
        textureChoices.values[#textureChoices.values + 1] = texture.path
        textureChoices.labels[texture.path] = texture.name
    end
    local textureRow, textureButton = Dropdown(raid, "Health Bar Texture", textureChoices,
        function()
            local path = DB.storage:GetValueAtPath(texturePath)
            return type(path) == "string" and path ~= "" and path or textures[1].path
        end, function(value) Write(texturePath, value, function() FF:UpdateFrames() end) end)
    self.updates[#self.updates + 1] = function()
        local enabled = DB.storage:GetValueAtPath(customPath) == true
        textureButton:SetEnabled(enabled)
        textureRow:SetAlpha(enabled and 1 or 0.4)
    end
    for _, role in ipairs({
        { "Tank", "showTankRoleIcon" }, { "Healer", "showHealerRoleIcon" }, { "DPS", "showDPSRoleIcon" },
    }) do
        StoredCheckbox(raid, "Show " .. role[1] .. " Role Icon", "profile.partyFrame.roleIcons." .. role[2],
            function() FF:UpdateFrames() end, "Show this role icon in raids and raid-style parties.")
    end

    local profiles = Section("Manage Profiles")
    local profileChoices = { values = {}, labels = {} }
    local selectedProfile
    profileChoices.refresh = function()
        local names = DB.db:GetProfiles()
        table.sort(names)
        profileChoices.values, profileChoices.labels = names, {}
        for _, name in ipairs(names) do profileChoices.labels[name] = name end
    end
    local function CurrentProfile() return selectedProfile or DB.storage:GetCurrentProfile() end
    profileChoices.refresh()
    self.updates[#self.updates + 1] = function()
        profileChoices.refresh()
        if selectedProfile and not profileChoices.labels[selectedProfile] then selectedProfile = nil end
    end
    Dropdown(profiles, "Copy From Profile", profileChoices, CurrentProfile,
        function(value) selectedProfile = value end,
        "Profiles follow Edit Mode layouts. Copy another layout's settings into the current profile.")
    local _, column = Row(profiles, "Actions")
    local copy = CreateFrame("Button", nil, column, "UIPanelButtonTemplate")
    copy:SetSize(100, 24)
    copy:SetPoint("RIGHT", column, "RIGHT")
    copy:SetText("Copy")
    copy:SetScript("OnClick", function()
        local source = CurrentProfile()
        if source == DB.storage:GetCurrentProfile() then return end
        DB:CopyProfile(source, { silent = true })
        FF:SetupFrames()
        self:Refresh()
    end)
    self.updates[#self.updates + 1] = function()
        copy:SetEnabled(CurrentProfile() ~= DB.storage:GetCurrentProfile())
    end

    local lastWidth = content:GetWidth()
    content:HookScript("OnSizeChanged", function(_, width)
        if width ~= lastWidth then
            lastWidth = width
            self:Layout()
        end
    end)
    self:Refresh()
end

function Page:Layout()
    local content, scroll = self.Content, self.Scroll
    local padding = ScrollContent:GetContentPadding()
    local width = ScrollContent:GetContentWidth(content:GetWidth())
    local y = padding
    for _, section in ipairs(self.sections) do
        local sectionY = 0
        for _, row in ipairs(section.rows) do
            local shown = row ~= self.warning or not BlizzardSettings:GetUseRaidStylePartyFrames()
            row:SetShown(shown)
            if shown then
                if row.SetRowOffset then
                    row:SetRowOffset(sectionY)
                else
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", section.Content, "TOPLEFT", 12, -sectionY)
                    row:SetPoint("TOPRIGHT", section.Content, "TOPRIGHT", 0, -sectionY)
                end
                sectionY = sectionY + row:GetHeight()
            end
        end
        y = y + section:Layout(content, y, width, sectionY, padding)
    end
    content:SetHeight(y + padding)
    scroll:UpdateScrollChildRect()
    if scroll:GetVerticalScroll() > scroll:GetVerticalScrollRange() then
        scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    end
end

function Page:Refresh()
    if not self.Content then return end
    for _, update in ipairs(self.updates) do update() end
    self:Layout()
end
