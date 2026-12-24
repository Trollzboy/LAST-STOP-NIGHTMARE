--[[
	When a foot comes down. Pure.

	It follows the best thing that is known about the legs:
	  phase   0 to 1 through two steps, from Logic/Gait. A foot lands at 0 and the other at 0.5
	  swing   how far the left leg is in front of the right one, in radians, for bodies with their own
	          animation. A foot lands where the legs are farthest apart and begin to close again
	  nothing the distance walked, for bodies that are not drawn, such as those behind the player
	In every case only a body that really moves makes steps.
]]
local StepBeat = {}
StepBeat.__index = StepBeat

local SLOWEST = 1.5 -- studs a second
local TOO_SOON = 0.13 -- seconds between two steps
local WIDE = 0.3 -- radians the legs must be apart
local CLOSING = 0.02 -- radians they close again before it counts
local MISSED = 1.7 -- steps by distance without one seen in the legs: then the legs cannot be trusted
local JUMP = 5 -- studs in one frame: it was put somewhere else

function StepBeat.new()
	return setmetatable({
		_since = 1,
		_walked = 0.35, -- of a step
		_phase = nil :: number?,
		_side = 0, -- which leg is in front
		_widest = 0, -- how far they were apart since then
		_hasLanded = false, -- since then
	}, StepBeat)
end

function StepBeat:_land(): boolean
	if self._since < TOO_SOON then
		return false
	end
	self._since, self._walked = 0, 0
	return true
end

--[[
	  moved   studs since the last call, flat
	  stride  studs it goes in two steps
	Returns whether a foot has just come down.
]]
function StepBeat:update(dt: number, moved: number, stride: number, phase: number?, swing: number?): boolean
	self._since += dt
	if moved > JUMP or moved / dt < SLOWEST then
		self._phase, self._side, self._widest = nil, 0, 0
		self._walked = math.max(self._walked - dt, 0.35) -- the first step comes soon
		return false
	end
	self._walked += moved / (stride / 2)

	if phase then
		local before = self._phase
		self._phase = phase
		if not before then
			return false
		end
		local half = math.floor(phase * 2)
		return half ~= math.floor(before * 2) and self:_land()
	end
	self._phase = nil

	if swing then
		local side = math.sign(swing)
		if side ~= self._side then
			self._side, self._widest, self._hasLanded = side, 0, false
		end
		local wide = math.abs(swing)
		if wide > self._widest then
			self._widest = wide
		elseif not self._hasLanded and self._widest > WIDE and wide < self._widest - CLOSING then
			self._hasLanded = true
			return self:_land()
		end
		return self._walked >= MISSED and self:_land()
	end
	return self._walked >= 1 and self:_land()
end

return StepBeat
