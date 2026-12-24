--[[
	What is stored under a player's key: { profile, lock }. The lock says which visit to which server owns the
	data. Without it, someone switching servers could have old data written over new, or keep coins they spent.

	Both functions are for UpdateAsync: they get what is stored now and return what to store instead, or nil to
	leave it alone. They may run more than once for one save, so they change nothing themselves. Pure.
]]
local Profile = require("./Profile")

local SaveRecord = {}

export type Record = { profile: any, lock: { id: string, at: number }? }
-- "Claimed" | "Locked" by another server | "Damaged" or "Newer", see Profile.load
export type ClaimStatus = string

-- Takes ownership and reads the profile.
function SaveRecord.claim(
	record: any,
	id: string,
	now: number,
	lockSeconds: number
): (ClaimStatus, Record?, Profile.Profile?)
	if record ~= nil and type(record) ~= "table" then
		return "Damaged", nil, nil
	end
	local lock = record and record.lock
	-- The clocks of two servers can differ a little, so a lock from the near future is also a lock.
	if lock and lock.id ~= id and math.abs(now - lock.at) < lockSeconds then
		return "Locked", nil, nil
	end
	local saved = record and record.profile
	local profile, problem = Profile.load(saved)
	if not profile then
		return problem :: string, nil, nil
	end
	return "Claimed", { profile = saved, lock = { id = id, at = now } }, profile
end

-- Writes the profile if this visit still owns it, and gives up ownership if `isLast`.
function SaveRecord.store(
	record: any,
	id: string,
	now: number,
	profile: Profile.Profile,
	isLast: boolean
): Record?
	if type(record) ~= "table" or not record.lock or record.lock.id ~= id then
		return nil
	end
	return { profile = profile, lock = if isLast then nil else { id = id, at = now } }
end

return SaveRecord
