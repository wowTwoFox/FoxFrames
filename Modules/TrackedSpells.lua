local FF = FoxFrames

-- Helpful buffs worth tracking on party and raid frames, by class. Names are for display and lookup only.
local SPELLS = {
    { "Priest", {
        { "Atonement", 194384 }, { "Guardian Spirit", 47788 }, { "Pain Suppression", 33206 },
        { "Power Infusion", 10060 }, { "Power Word: Fortitude", 21562 }, { "Power Word: Shield", 17 },
        { "Prayer of Mending", 41635 }, { "Renew", 139 },
    } },
    { "Druid", {
        { "Cenarion Ward", 102351 }, { "Germination", 155777, 155675 }, { "Innervate", 29166 }, { "Ironbark", 102342 },
        { "Lifebloom", 33763 }, { "Mark of the Wild", 1126 }, { "Regrowth", 8936 }, { "Rejuvenation", 774 },
        { "Wild Growth", 48438 },
    } },
    { "Shaman", {
        { "Earth Shield", 974 }, { "Riptide", 61295 },
    } },
    { "Monk", {
        { "Enveloping Mist", 124682 }, { "Life Cocoon", 116849 }, { "Renewing Mist", 119611 },
        { "Soothing Mist", 115175 },
    } },
    { "Paladin", {
        { "Beacon of Faith", 156910 }, { "Beacon of Light", 53563 }, { "Beacon of Virtue", 200025 },
        { "Blessing of Freedom", 1044 }, { "Blessing of Protection", 1022 }, { "Blessing of Sacrifice", 6940 },
    } },
    { "Evoker", {
        { "Blistering Scales", 360827 }, { "Dream Breath", 355941 }, { "Ebon Might", 395152 }, { "Echo", 364343 },
        { "Lifebind", 373267, 373270 }, { "Prescience", 410089 }, { "Reversion", 366155 }, { "Source of Magic", 369459 },
        { "Time Dilation", 357170 },
    } },
    { "Other", {
        { "Arcane Intellect", 1459 }, { "Battle Shout", 6673 },
    } },
}

local byName = {}
local flat = {}
for _, group in ipairs(SPELLS) do
    for _, spell in ipairs(group[2]) do
        flat[#flat + 1] = { class = group[1], name = spell[1], id = spell[2] }
        byName[spell[1]:lower()] = spell[2]
    end
end

-- Class groups as { className, { { name, id }, ... } }, for building menus.
function FF:GetTrackedSpellGroups()
    return SPELLS
end

-- Spell names sorted alphabetically, for dropdowns.
function FF:GetTrackedSpellNames()
    local names = {}
    for _, spell in ipairs(flat) do
        names[#names + 1] = spell.name
    end
    table.sort(names)
    return names
end

-- Accepts a spell ID or a name from the list above (case-insensitive).
function FF:ResolveTrackedSpell(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local id = tonumber(text)
    if id then
        return id
    end
    return byName[text:lower()] or (FF.GetSeenSpellID and FF:GetSeenSpellID(text))
end

-- Prints the list, optionally limited to names or classes containing `filter`.
function FF:PrintTrackedSpells(filter)
    filter = (filter or ""):lower()
    local currentClass
    local shown = 0
    for _, spell in ipairs(flat) do
        if filter == "" or spell.name:lower():find(filter, 1, true) or spell.class:lower():find(filter, 1, true) then
            if spell.class ~= currentClass then
                currentClass = spell.class
                self:Print(currentClass)
            end
            self:Print(("  %s = %d"):format(spell.name, spell.id))
            shown = shown + 1
        end
    end
    if shown == 0 then
        self:Print("No spells match \"" .. filter .. "\"")
    end
end

-- Names of the spells in the player's current spellbook (the active specialization's, including talents).
local function GetKnownSpellNames()
    local known = {}
    local book = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if not (book and book.GetNumSpellBookSkillLines and bank) then
        return nil
    end
    for line = 1, book.GetNumSpellBookSkillLines() do
        local info = book.GetSpellBookSkillLineInfo(line)
        if info and not info.offSpecID then
            for index = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local name = book.GetSpellBookItemName(index, bank)
                if name then
                    known[name:lower()] = true
                end
            end
        end
    end
    return known
end

-- Class groups limited to the current character's spells, same shape as GetTrackedSpellGroups.
function FF:GetAvailableSpellGroups()
    local known = GetKnownSpellNames()
    local groups = {}
    local offered = {}
    for _, group in ipairs(SPELLS) do
        local spells = {}
        for _, spell in ipairs(group[2]) do
            -- spell[3] is the talent that grants a buff whose own spell never appears in the spellbook.
            local isKnown = known == nil or known[spell[1]:lower()]
                or (IsPlayerSpell and (IsPlayerSpell(spell[2]) or (spell[3] and IsPlayerSpell(spell[3]))))
            if isKnown then
                offered[spell[2]] = true
                spells[#spells + 1] = spell
            end
        end
        if #spells > 0 then
            groups[#groups + 1] = { group[1], spells }
        end
    end

    -- Buffs actually seen from you this spec that the built-in list doesn't have.
    local seen = {}
    for spellID, name in pairs(self:GetSeenSpells()) do
        if not offered[spellID] and not byName[name:lower()] then
            seen[#seen + 1] = { name, spellID }
        end
    end
    if #seen > 0 then
        table.sort(seen, function(a, b)
            return a[1] < b[1]
        end)
        table.insert(groups, 1, { "Seen on your group", seen })
    end
    return groups
end
