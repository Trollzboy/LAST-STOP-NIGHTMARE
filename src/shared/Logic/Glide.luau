--[[
	Hides sudden jumps of a body. The server turns or lays down a body in one moment; here the place it is
	drawn at catches up smoothly. The real body is never touched, so nothing in the game depends on this.
]]
local Glide = {}
Glide.__index = Glide

local QUICKEST_TURN = 14 -- radians a second. Turning faster than this is a jump
local QUICKEST_MOVE = 24 -- studs a second, over the floor
local QUICKEST_FALL = 90
local TELEPORT = 7 -- studs. Further than this it really is somewhere else, and shows there at once
local SHORTEST, PER_RADIAN, LONGEST = 0.28, 0.17, 0.8 -- seconds to catch up

function Glide.new()
	return setmetatable({
		actual = nil :: CFrame?,
		shown = nil :: CFrame?,
		_offset = CFrame.identity,
		_age = 1,
		_length = 1,
	}, Glide)
end

local function angleBetween(a: CFrame, b: CFrame): number
	local cosine = (a.XVector:Dot(b.XVector) + a.YVector:Dot(b.YVector) + a.ZVector:Dot(b.ZVector) - 1) / 2
	return math.acos(math.clamp(cosine, -1, 1))
end

-- Returns where to draw the body, and whether it was moved far away in this frame.
function Glide:update(actual: CFrame, dt: number): (CFrame, boolean)
	local before = self.actual
	self.actual = actual
	if not before then
		self.shown = actual
		return actual, true
	end
	local change = actual.Position - before.Position
	local moved, risen = math.sqrt(change.X * change.X + change.Z * change.Z), math.abs(change.Y)
	if math.max(moved, risen) > TELEPORT + QUICKEST_FALL * dt then
		self._age = self._length
		self.shown = actual
		return actual, true
	end
	self._age += dt
	if
		moved > 0.2 + QUICKEST_MOVE * dt
		or risen > 0.8 + QUICKEST_FALL * dt
		or angleBetween(actual, before) > 0.3 + QUICKEST_TURN * dt
	then
		self._offset = actual:Inverse() * self.shown
		self._age = 0
		self._length = math.min(SHORTEST + PER_RADIAN * angleBetween(actual, self.shown), LONGEST)
	end
	if self._age < self._length then
		local t = self._age / self._length
		self.shown = actual * self._offset:Lerp(CFrame.identity, t * t * (3 - 2 * t))
	else
		self.shown = actual
	end
	return self.shown, false
end

return Glide
