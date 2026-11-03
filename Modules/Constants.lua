local addonName, addon = ...

local Object = {}
Object.__index = Object

function Object:New()
    local instance = setmetatable({}, Object)
    return instance
end

local constants = Object:New()

local anchorPoints = {
    TOPLEFT = "TOPLEFT",
    TOP = "TOP",
    TOPRIGHT = "TOPRIGHT",
    LEFT = "LEFT",
    CENTER = "CENTER",
    RIGHT = "RIGHT",
    BOTTOMLEFT = "BOTTOMLEFT",
    BOTTOM = "BOTTOM",
    BOTTOMRIGHT = "BOTTOMRIGHT",
}

local growthDirections = {
    UP = "UP",
    DOWN = "DOWN",
    LEFT = "LEFT",
    RIGHT = "RIGHT",
}

local layoutAxis = {
    HORIZONTAL = "HORIZONTAL",
    VERTICAL = "VERTICAL",
}

constants.ANCHOR_POINTS = anchorPoints
constants.GROWTH_DIRECTIONS = growthDirections
constants.LAYOUT_AXIS = layoutAxis

if addon then
    addon.Constants = constants
end
