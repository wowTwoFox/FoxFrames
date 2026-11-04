local _, addon = ...

-- Makes a window draggable by a handle and remembers where it was left, per key, in the global DB.
-- Offsets are from the top-left of the screen, like Blizzard's Cooldown Manager window.
local WindowPosition = {}

local function GetStore()
    local globals = addon.GlobalsDB
    local store = globals and globals.db and globals.db.global
    if type(store) ~= "table" then
        return nil
    end
    store.windowPositions = store.windowPositions or {}
    return store.windowPositions
end

local function Restore(frame, key, defaultX, defaultY)
    local store = GetStore()
    local saved = store and store[key]
    frame:ClearAllPoints()
    if type(saved) == "table" and tonumber(saved.x) and tonumber(saved.y) then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", saved.x, saved.y)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", defaultX, defaultY)
    end
end

local function Save(frame, key, defaultX, defaultY)
    local store = GetStore()
    local left, top, screenTop = frame:GetLeft(), frame:GetTop(), UIParent:GetTop()
    if not (store and left and top and screenTop) then
        return
    end
    store[key] = { x = left, y = top - screenTop }
    -- StartMoving leaves the frame anchored to the screen's bottom-left; keep the saved anchor.
    Restore(frame, key, defaultX, defaultY)
end

-- onMoved runs after a drag ends and the position has been saved.
function WindowPosition:Attach(frame, handle, key, defaultX, defaultY, onMoved)
    frame:SetMovable(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        Save(frame, key, defaultX, defaultY)
        if onMoved then
            onMoved()
        end
    end)
    Restore(frame, key, defaultX, defaultY)
end

addon.WindowPosition = WindowPosition
