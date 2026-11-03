-- FoxFrames DBMigrations
-- Versioned profile migrations. To add one, append a function to `migrations`; it runs once
-- per profile, in order. Migrations may run on profiles with no saved data, so keep them idempotent.

local addonName, addon = ...
local DB = addon.DB

-- The removed migrations stored their progress in profile.migrationIndex, which reached 5.
-- Profiles at or below it are treated as already up to date, so new migrations start at 6.
local BASELINE_INDEX = 5

-- Replaces the four fixed Outside positions with the layout-aware Outside Start (left or above) and
-- Outside End (right or below).
local OUTSIDE_RENAMES = {
	OUTSIDE_LEFT = "OUTSIDE_START",
	OUTSIDE_ABOVE = "OUTSIDE_START",
	OUTSIDE_RIGHT = "OUTSIDE_END",
	OUTSIDE_BELOW = "OUTSIDE_END",
	OUTSIDE = "OUTSIDE_END",
}

local function RenameOutsidePositions(_, profile)
	local function Walk(tbl)
		for key, value in pairs(tbl) do
			if key == "position" and OUTSIDE_RENAMES[value] then
				tbl[key] = OUTSIDE_RENAMES[value]
			elseif type(value) == "table" then
				Walk(value)
			end
		end
	end
	Walk(profile)
end

local migrations = {
	RenameOutsidePositions,
}

function DB:MigrateAndSanitizeDB()
	local storage = self.storage
	if not storage then
		return
	end

	local profile = storage:GetValuesTableAtPath("profile")
	if type(profile) ~= "table" then
		return
	end

	local index = type(profile.migrationIndex) == "number" and profile.migrationIndex or 0
	index = math.max(index, BASELINE_INDEX)

	for position = index - BASELINE_INDEX + 1, #migrations do
		migrations[position](storage, profile)
		index = BASELINE_INDEX + position
		profile.migrationIndex = index
	end
end
