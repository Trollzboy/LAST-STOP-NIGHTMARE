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
	isHunted: boolean, -- it runs after us
	isHushed: boolean, -- the warning of the Attendant was just heard
	isTitle: boolean,
}

local DREAD = { Watching = 0.8, Hunting = 1, Chasing = 1 }
local CHASE_NEARBY = 0.35 -- it runs after somebody else
local DREAD_IN_THE_DARK = 0.45
local BEHIND_TITLE = 0.5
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
		or (if now.isHushed then 0.5 elseif power == 0 then DREAD_IN_THE_DARK else 0)
	local hunt = if now.isHunted then 1 elseif now.danger == "Chasing" then CHASE_NEARBY else 0
	local beds = {
		BedNight = 1 - lobby,
		Crickets = if isQuiet then 0 else 1 - lobby,
		BedStore = ((weights.Store or 0) + 0.3 * (weights.Security or 0)) * power,
		BedBack = (weights.Back or 0) + 0.6 * (weights.Security or 0),
		BedLobby = lobby,
		BedDread = if now.isTitle then 0 else dread * (1 - lobby),
		BedHunt = if now.isTitle then 0 else hunt * (1 - lobby),
	}
	for name, level in beds do
		beds[name] = math.clamp(level * all, 0, 1)
	end
	return beds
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
}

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
function Rare:update(dt: number, room: string, hasPower: boolean, isCalm: boolean): RareSound?
	if not isCalm then
		self:hush()
		return nil
	end
	self._quiet -= dt
	local due = nil
	for i, item in self._list do
		if table.find(item.Places, room) and (hasPower or not item.HasPlug) then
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
