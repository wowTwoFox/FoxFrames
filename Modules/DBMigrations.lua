-- FoxFrames DBMigrations
-- Versioned profile migrations. To add one, append a function to `migrations`; it runs once
-- per profile, in order. Migrations may run on profiles with no saved data, so keep them idempotent.

local addonName, addon = ...
local DB = addon.DB

-- The removed migrations stored their progress in profile.migrationIndex, which reached 5.
-- Profiles at or below it are treated as already up to date, so new migrations start at 6.
local BASELINE_INDEX = 5

local migrations = {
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
