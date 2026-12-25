--[[
	Decides when a quiet scare may happen, and which kind. Pure. What the kinds are, and whether they fit where
	the player is, is up to UneaseController; the numbers are in UneaseConfig.

	They are few, never at the same distance, and never the same twice in a row. One that nobody could notice
	does not count.
]]
local UneaseConfig = require("../Config/UneaseConfig")

local Unease = {}
Unease.__index = Unease

local function between(range: { number }, share: number): number
	return range[1] + (range[2] - range[1]) * share
end

-- `random` returns a number in [0, 1).
function Unease.new(night: number, random: () -> number)
	return setmetatable({
		_plan = UneaseConfig.Nights[math.clamp(night, 1, #UneaseConfig.Nights)],
		_random = random,
		_wait = UneaseConfig.FirstAfter * (1 + 0.4 * random()),
		_since = {} :: { [string]: number }, -- seconds since each kind
		_last = nil :: string?,
		_used = {} :: { [any]: boolean },
		count = 0,
	}, Unease)
end

-- Something important happened: a while without any.
function Unease:hush(seconds: number)
	self._wait = math.max(self._wait, seconds)
end

-- Time passes. Returns whether one may happen now. It counts down only while it is calm.
function Unease:update(dt: number, isCalm: boolean, hour: number): boolean
	for kind, since in self._since do
		self._since[kind] = since + dt
	end
	if not isCalm then
		return false
	end
	self._wait -= dt
	return self._wait <= 0 and self.count < self._plan.Most and hour < UneaseConfig.LastHour
end

-- The kinds that this night has and that are not too soon.
function Unease:kinds(): { string }
	local list = {}
	for _, kind in self._plan.Kinds do
		if kind ~= self._last and (self._since[kind] or math.huge) >= UneaseConfig.Kinds[kind].Again then
			table.insert(list, kind)
		end
	end
	return list
end

-- One of these, by their weights.
function Unease:pick(kinds: { string }): string?
	local sum = 0
	for _, kind in kinds do
		sum += UneaseConfig.Kinds[kind].Weight
	end
	local at = self._random() * sum
	for _, kind in kinds do
		at -= UneaseConfig.Kinds[kind].Weight
		if at < 0 then
			return kind
		end
	end
	return kinds[#kinds]
end

-- A place that was used does not get used again on the same night.
function Unease:isUsed(spot: any): boolean
	return self._used[spot] == true
end

-- It happened. `wasNoticed` is false if nobody can have seen or heard it.
function Unease:done(kind: string, spot: any, wasNoticed: boolean, hour: number, isAlone: boolean)
	if not wasNoticed then
		self._wait = UneaseConfig.TryAgain
		return
	end
	self.count += 1
	self._last, self._since[kind] = kind, 0
	if spot ~= nil then
		self._used[spot] = true
	end
	local later = 1 - (1 - UneaseConfig.Later) * math.clamp(hour / 6, 0, 1)
	self._wait = between(UneaseConfig.Gap, self._random())
		* later
		* (if isAlone then UneaseConfig.Alone else 1)
end

-- Nothing fits where the player is now.
function Unease:nothing()
	self._wait = UneaseConfig.TryAgain * (0.5 + self._random())
end

return Unease
