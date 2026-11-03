-- FoxFrames DBMigrations
-- Versioned profile migrations. To add one, append a function to `migrations`; it runs once
-- per profile, in order. Migrations may run on profiles with no saved data, so keep them idempotent.

local addonName, addon = ...
local DB = addon.DB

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

	local version = rawget(profile, "schemaVersion")
	version = type(version) == "number" and version or 0

	for index = version + 1, #migrations do
		migrations[index](storage, profile)
		profile.schemaVersion = index
	end
end
