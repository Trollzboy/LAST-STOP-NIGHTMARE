--[[
	Decides when a jumpscare of an ordinary night is due, and which kinds may be tried. Pure. The numbers are in
	HauntConfig; whether one fits where the player is, is up to HauntController.
]]
local HauntConfig = require("../Config/HauntConfig")

local Haunt = {}
Haunt.__index = Haunt

-- `random` returns a number in [0, 1).
function Haunt.new(night: number, random: () -> number)
	local due = {}
	for i, hours in HauntConfig.Nights[math.clamp(night, 1, #HauntConfig.Nights)] do
		due[i] = hours[1] + (hours[2] - hours[1]) * random()
	end
	return setmetatable({
		due = due, -- hours
		_wait = 0, -- seconds that have to be quiet first
		_since = 0, -- quiet seconds since the next one was due
		_last = nil :: string?,
		count = 0,
	}, Haunt)
end

-- Something important happened: none for a while.
function Haunt:hush(seconds: number)
	self._wait = math.max(self._wait, seconds)
end

-- Time passes. Returns whether one is due now. Only quiet time counts.
function Haunt:update(dt: number, isCalm: boolean, hour: number): boolean
	local due = self.due[1]
	if not isCalm or not due or hour < due or hour >= HauntConfig.LastHour then
		if isCalm then
			self._wait -= dt
		end
		return false
	end
	if self._wait > 0 then
		self._wait -= dt
		return false
	end
	self._since += dt
	return true
end

-- Whether this kind may be tried now. The same twice in a row only if nothing else has fitted for long.
function Haunt:allows(kind: string): boolean
	local after = HauntConfig.Kinds[kind].After
	return self._since >= (if kind == self._last then after + HauntConfig.Gap else after)
end

-- It has happened.
function Haunt:done(kind: string)
	table.remove(self.due, 1)
	self._last, self._since, self._wait = kind, 0, HauntConfig.Gap
	self.count += 1
end

return Haunt
