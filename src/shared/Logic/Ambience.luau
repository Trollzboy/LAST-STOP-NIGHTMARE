--[[
	What the background sounds like: which beds are heard and how much, and when something small is heard now and
	then. Pure.

	The background tells the night's story, and never something the screen does not: the machines fall silent
	with the power, and everything alive falls silent when the Attendant comes. The warning says so in words.
]]
local Ambience = {}

export type Now = {
	weights: { [string]: number }, -- how much of each place we are in. See Look.places
	hasPower: boolean,
	danger: string?, -- see SharedState
	creature: string?, -- what a creature does, there too. The crickets do not mind them: silence is only his
	isHunted: boolean, -- it runs after us
	isHushed: boolean, -- the warning of the Attendant was just heard
	isTitle: boolean,
	weather: { Rain: number, Wind: number, Wet: number },
	lull: number, -- see Ambience.lull
}

local DREAD = { Watching = 0.8, Hunting = 1, Chasing = 1 }
local CREATURE_DREAD = 0.6 -- they are heard by themselves
local CHASE_NEARBY = 0.35 -- it runs after somebody else
local DREAD_IN_THE_DARK = 0.45
local BEHIND_TITLE = 0.5
local CRICKETS_IN_RAIN = 0.45 -- never silent: that is only his warning
local LULL_EVERY, LULL_SECONDS, LULL_FADES = 230, 15, 3
local LULL_LEAVES = 0.3
local QUIET_AFTER = 12 -- seconds without small sounds after any alert, so that none is taken for one
local BETWEEN = 9 -- seconds between any two small sounds

-- How loud each bed is, from 0 to 1. What walls do to the ones from outside is not in it.
function Ambience.beds(now: Now): { [string]: number }
	local weights = now.weights
	local lobby = weights.Lobby or 0
	local power = if now.hasPower then 1 else 0
	local isQuiet = now.danger ~= nil or now.isHushed
	local all = if now.isTitle then BEHIND_TITLE else 1
	local dread = DREAD[now.danger or ""]
		or (
			if now.creature
				then CREATURE_DREAD
				elseif now.isHushed then 0.5
				elseif power == 0 then DREAD_IN_THE_DARK
				else 0
		)
	local rain, wind = now.weather.Rain ^ 0.6, now.weather.Wind
	local motel = weights.Motel or 0
	local isIn = math.min(1, (weights.Store or 0) + (weights.Back or 0) + (weights.Security or 0) + motel)
	-- What still falls from every edge when the rain has stopped.
	local drips = math.clamp((now.weather.Wet - 0.4) / 0.6, 0, 1) * (1 - math.min(1, rain * 2))
	local lull = 1 - (1 - LULL_LEAVES) * now.lull
	local hunt = if now.isHunted
		then 1
		elseif now.danger == "Chasing" or now.creature == "Chasing" then CHASE_NEARBY
		else 0
	local beds = {
		BedNight = (1 - lobby) * (0.6 + 0.4 * math.min(1, wind * 2.5)) * lull,
		Crickets = if isQuiet then 0 else (1 - lobby) * (1 - (1 - CRICKETS_IN_RAIN) * now.weather.Rain),
		Rain = rain * (1 - lobby),
		RainRoof = rain * isIn,
		Drips = drips * (1 - lobby),
		WindTrees = math.clamp(wind * 1.4 - 0.15, 0, 1) * (1 - lobby) * lull,
		BedStore = ((weights.Store or 0) + 0.3 * (weights.Security or 0)) * power * lull,
		BedBack = (weights.Back or 0) + 0.6 * (weights.Security or 0) + 0.5 * motel,
		BedLobby = lobby,
		-- Under a chase nobody would hear it, but it would add up until it cracks.
		BedDread = if now.isTitle then 0 else dread * (1 - 0.6 * hunt) * (1 - lobby),
		BedHunt = if now.isTitle then 0 else hunt * (1 - lobby),
	}
	for name, level in beds do
		beds[name] = math.clamp(level * all, 0, 1)
	end
	return beds
end

--[[
	Every few minutes the machines and the wind take a breath at the same time, for a quarter of a minute, and
	what is left is the clock, the crickets and the player's own steps. From 0 to 1: how quiet it is.
	The crickets go on: when they stop, it means something.
]]
function Ambience.lull(clock: number): number
	local slot = math.floor(clock / LULL_EVERY)
	local pick = (slot % 65521 * 40503 + 7919) % 65521 / 65521
	local since = clock - slot * LULL_EVERY - 30 - pick * (LULL_EVERY - LULL_SECONDS - 60)
	return math.clamp(math.min(since, LULL_SECONDS - since) / LULL_FADES, 0, 1)
end

---------------------------------------------------------------- now and then

local Rare = {}
Rare.__index = Rare

export type RareSound = {
	Sound: string,
	Places: { string },
	Every: { number },
	From: string,
	HasPlug: boolean?,
	Rain: { number }?,
	Wind: { number }?,
}

local function isWithin(range: { number }?, value: number): boolean
	return range == nil or (value >= range[1] and value <= range[2])
end

-- `list` is SoundConfig.Rare. `random` returns a number in [0, 1).
function Ambience.rare(list: { RareSound }, random: () -> number)
	local self = setmetatable({
		_list = list,
		_random = random,
		_waits = {} :: { number }, -- seconds left, counted only while it could be heard
		_quiet = BETWEEN,
	}, Rare)
	for i, item in list do
		self._waits[i] = random() * item.Every[2]
	end
	return self
end

-- Something important was heard.
function Rare:hush()
	self._quiet = math.max(self._quiet, QUIET_AFTER)
end

-- Returns the next small sound if it is time for one. `room` is from Rooms.of.
function Rare:update(
	dt: number,
	room: string,
	hasPower: boolean,
	isCalm: boolean,
	weather: { Rain: number, Wind: number }
): RareSound?
	if not isCalm then
		self:hush()
		return nil
	end
	self._quiet -= dt
	local due = nil
	for i, item in self._list do
		if
			table.find(item.Places, room)
			and (hasPower or not item.HasPlug)
			and isWithin(item.Rain, weather.Rain)
			and isWithin(item.Wind, weather.Wind)
		then
			self._waits[i] -= dt
			if self._waits[i] <= 0 and self._quiet <= 0 and not due then
				due = item
				self._waits[i] = item.Every[1] + (item.Every[2] - item.Every[1]) * self._random()
			end
		end
	end
	if due then
		self._quiet = BETWEEN
	end
	return due
end

return Ambience
