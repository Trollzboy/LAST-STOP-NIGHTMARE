--[[
	How the station's lamps go out one after another, and come back the same way. Pure.

	An outage runs from the far lamps to the generator, and the light returns from the generator outwards.
	Each lamp changes once and never blinks, so the sweep is safe for people who get seizures from flashes.
]]
local SWEEP = 1.3 -- seconds from the first lamp to the last
local DIES = 0.15 -- how long one lamp takes to go dark
local STARTS_AT, WARMS = 0.45, 0.8 -- a tube comes on at this level, and is warm after so many seconds

local PowerSweep = {}

PowerSweep.Seconds = SWEEP + WARMS -- after this nothing changes any more

-- Seconds from the start of an outage until this lamp goes out.
function PowerSweep.diesAfter(far: number): number
	return (1 - far) * SWEEP
end

-- How bright a lamp is. `far` is 0 at the generator and 1 for the farthest lamp.
function PowerSweep.lamp(far: number, hasPower: boolean, since: number): number
	local waits = if hasPower then far * SWEEP else PowerSweep.diesAfter(far)
	local own = since - waits
	if hasPower then
		return if own < 0 then 0 else math.min(1, STARTS_AT + (1 - STARTS_AT) * own / WARMS)
	end
	return if own < 0 then 1 else math.max(0, 1 - own / DIES)
end

-- The emergency lamps come on when the last lamp has died, and go when the first is back.
function PowerSweep.emergency(hasPower: boolean, since: number): number
	if hasPower then
		return math.max(0, 1 - since / WARMS)
	end
	return math.clamp((since - SWEEP) / WARMS, 0, 1)
end

return PowerSweep
