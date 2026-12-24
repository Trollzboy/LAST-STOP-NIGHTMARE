--[[
	The player's own heart. It races at once when they are hunted, and takes its time to calm down. Pure.
]]
local Pulse = {}
Pulse.__index = Pulse

local REST = 58 -- beats a minute
local HEARD, FULL = 66, 128 -- it is heard above the first, and as loud as it gets at the second
local BEATS = { Watching = 78, Hunting = 88, Chasing = 104 }
local HUNTED = 134
local RISES, FALLS = 1.1, 6.5 -- seconds
local SOFTEST = -13 -- dB

function Pulse.new()
	return setmetatable({ rate = REST, _next = 0 }, Pulse)
end

--[[
	  danger    see SharedState
	  isHunted  it runs after us
	Returns how loud the heart beats now, in dB, or nil while there is no beat.
]]
function Pulse:update(dt: number, danger: string?, isHunted: boolean): number?
	local goal = if isHunted then HUNTED else BEATS[danger or ""] or REST
	self.rate += (goal - self.rate) * (1 - math.exp(-dt / (if goal > self.rate then RISES else FALLS)))
	self._next -= dt * self.rate / 60
	if self._next > 0 then
		return nil
	end
	self._next = math.max(self._next + 1, 0)
	if self.rate < HEARD then
		return nil
	end
	return SOFTEST * (1 - math.clamp((self.rate - HEARD) / (FULL - HEARD), 0, 1))
end

return Pulse
