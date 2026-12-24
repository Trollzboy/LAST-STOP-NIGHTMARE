-- Turns a lane's corner points into a smooth drive. Pure.
local LanePath = {}
LanePath.__index = LanePath

local SMOOTHING = 7 -- studs either side averaged together, which rounds the corners

function LanePath.new(points: { Vector3 })
	assert(#points >= 2, "A lane needs at least two points")
	local lengths, total = {}, 0
	for i = 2, #points do
		lengths[i] = (points[i] - points[i - 1]).Magnitude
		total += lengths[i]
	end
	return setmetatable({ length = total, _points = points, _lengths = lengths }, LanePath)
end

function LanePath:_raw(distance: number): Vector3
	local left = math.clamp(distance, 0, self.length)
	for i = 2, #self._points do
		if left <= self._lengths[i] or i == #self._points then
			return self._points[i - 1]:Lerp(self._points[i], math.min(1, left / self._lengths[i]))
		end
		left -= self._lengths[i]
	end
	return self._points[#self._points]
end

-- Position and forward direction after travelling `distance` studs. Exact at both ends.
function LanePath:at(distance: number): (Vector3, Vector3)
	local d = math.clamp(distance, 0, self.length)
	local reach = math.min(SMOOTHING, d, self.length - d)
	local behind, ahead = self:_raw(d - reach), self:_raw(d + reach)
	local position = behind:Lerp(ahead, 0.5)
	local a, b = self:_raw(d - math.max(reach, 1)), self:_raw(d + math.max(reach, 1))
	return position, (b - a).Unit
end

-- How far along (0 to 1) a car is at time fraction `t`, slowing to a stop or pulling away.
function LanePath.ease(leg: "Arriving" | "Leaving", t: number): number
	local c = math.clamp(t, 0, 1)
	return if leg == "Arriving" then 1 - (1 - c) ^ 1.6 else c ^ 1.6
end

return LanePath
