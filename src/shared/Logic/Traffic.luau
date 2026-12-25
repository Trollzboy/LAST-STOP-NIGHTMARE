--[[
	The cars on the new highway, far behind the trees. Everyone works them out from the server's clock, so the
	crew sees the same ones. Pure.
]]
local SLOT = 38 -- seconds. At most one car starts in each
local CHANCE_EARLY, CHANCE_LATE = 0.75, 0.3 -- at midnight and at 3, when hardly anybody is out
local HALF = 590 -- studs from the middle to where it comes and goes: the ends of the deck in the map
local SPEED = 96 -- studs a second

local Traffic = {}

Traffic.Seconds = 2 * HALF / SPEED

local function pick(slot: number, salt: number): number
	local n = (slot % 65536 * 30011 + salt * 40503) % 65521
	n = n * (n + salt * 13 + 1) % 65521
	return n / 65521
end

-- The car that is out there now, or nil: its number, where it is along the highway, and which way it goes.
function Traffic.at(now: number, hour: number): (number?, number, number)
	local slot = now // SLOT
	local quiet = 1 - math.abs(hour - 3) / 3
	local chance = CHANCE_EARLY + (CHANCE_LATE - CHANCE_EARLY) * math.clamp(quiet, 0, 1)
	local since = now - slot * SLOT - pick(slot, 2) * (SLOT - Traffic.Seconds - 1)
	if pick(slot, 1) > chance or since < 0 or since > Traffic.Seconds then
		return nil, 0, 0
	end
	local way = if pick(slot, 3) < 0.5 then -1 else 1
	return slot, way * (since * SPEED - HALF), way
end

return Traffic
