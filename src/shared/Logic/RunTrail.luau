--[[
	Where somebody ran: points on the ground, oldest first. The Payphone Carrier hears running and nothing else, so
	this is all it ever knows of a player. Pure.

	A trail ends where the player stopped running, not where they are now. That is how they get away: by walking.
]]
local RunTrail = {}
RunTrail.__index = RunTrail

local FLAT = Vector3.new(1, 0, 1)

export type Point = { at: Vector3, time: number, n: number }

-- config: Step (studs between points), Seconds (how long one is remembered), Most (points)
function RunTrail.new(config: any)
	return setmetatable(
		{ points = {} :: { Point }, heardAt = -math.huge, _config = config, _count = 0 },
		RunTrail
	)
end

-- Somebody runs here now.
function RunTrail:hear(at: Vector3, now: number)
	self.heardAt = now
	local last = self.points[#self.points]
	if last and ((at - last.at) * FLAT).Magnitude < self._config.Step then
		return
	end
	self._count += 1
	table.insert(self.points, { at = at, time = now, n = self._count })
	if #self.points > self._config.Most then
		table.remove(self.points, 1)
	end
end

-- Forgets what is old.
function RunTrail:forget(now: number)
	while self.points[1] and now - self.points[1].time > self._config.Seconds do
		table.remove(self.points, 1)
	end
end

function RunTrail:clear()
	table.clear(self.points)
	self.heardAt = -math.huge
end

-- The nearest place on it, or nil.
function RunTrail:nearest(from: Vector3): (Point?, number)
	local best, distance = nil, math.huge
	for _, point in self.points do
		local gap = ((point.at - from) * FLAT).Magnitude
		if gap <= distance then -- of two as near, the newer one
			best, distance = point, gap
		end
	end
	return best, distance
end

-- The places that were run over after number `n`, oldest first.
function RunTrail:from(n: number): { Point }
	local points = {}
	for _, point in self.points do
		if point.n > n then
			table.insert(points, point)
		end
	end
	return points
end

return RunTrail
