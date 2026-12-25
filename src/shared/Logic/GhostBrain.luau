--[[
	What a ghost does next, from what it knows about the players. Pure: positions and time come from outside, so every
	rule about them can be tested. The numbers are in GhostConfig.

	step() answers "Stand", "Walk" or "Leave". With "Leave" comes how: see GhostConfig.
]]
local GhostBrain = {}
GhostBrain.__index = GhostBrain

export type Sense = {
	near: number, -- studs to the nearest player who could meet it
	isSeen: boolean, -- anybody, also on a camera
	isLit: boolean,
	isOver: boolean?, -- there is no reason for it to be here any more
	isRestless: boolean?, -- somebody plays with their flashlight
	mustGo: boolean?, -- a car or a customer comes through
}

local FORGETS = 0.5 -- how fast it gets over the light, compared with how fast it minds it

function GhostBrain.new(config: any, name: string, random: () -> number)
	local kind = config.Kinds[name]
	local self = setmetatable({
		config = config,
		kind = kind,
		age = 0,
		unseen = 0, -- seconds since anybody looked
		seen = 0, -- seconds of being looked at, this time
		lit = 0,
		pause = 0,
		_random = random,
	}, GhostBrain)
	self.stays = self:_between(kind.Stays)
	self.bears = if kind.SeenFor then self:_between(kind.SeenFor) else math.huge
	return self
end

function GhostBrain:_between(range: { number }): number
	return range[1] + (range[2] - range[1]) * self._random()
end

-- It has got to where it was going, and waits there for a while.
function GhostBrain:arrived()
	if self.kind.Pause then
		self.pause = self:_between(self.kind.Pause)
	end
end

function GhostBrain:step(sense: Sense, dt: number): (string, string?)
	local kind = self.kind
	self.age += dt
	self.lit = if sense.isLit then self.lit + dt else math.max(self.lit - FORGETS * dt, 0)
	if sense.isSeen then
		self.unseen = 0
		self.seen += dt
	else
		self.unseen += dt
		if self.unseen >= self.config.HoldsStill then
			self.seen = 0
		end
	end

	if sense.near < kind.Closest then
		return "Leave", kind.WhenClose
	elseif sense.mustGo then
		return "Leave", if sense.isSeen then "Mist" else "Unseen"
	elseif self.lit >= (kind.LitFor or math.huge) or self.seen >= self.bears then
		return "Leave", "Back"
	elseif self.unseen < self.config.HoldsStill then
		return "Stand"
	end
	-- Nobody looks.
	if sense.isOver or self.age >= self.stays or self.lit >= (kind.LitEnough or math.huge) then
		return "Leave", "Unseen"
	end
	if sense.isRestless then
		self.pause = 0
	end
	self.pause -= dt
	if self.pause > 0 or sense.near <= kind.StopsAt then
		return "Stand"
	end
	return "Walk"
end

-- Which of them there can be on a night.
function GhostBrain.tonight(config: any, night: number): { string }
	local names = config.Nights[night]
	if names then
		return table.clone(names)
	end
	names = {}
	for name in config.Kinds do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

--[[
	The way a player went, for somebody who follows. Points from old to new: { at = Vector3, n = number }.
	Returns the newest point that is at least `behind` studs back along that way, or nil if it is too short.
]]
function GhostBrain.behind(trail: { any }, from: Vector3, behind: number): any
	local newest = trail[#trail]
	local way, last = 0, if newest then Vector3.new(from.X, newest.at.Y, from.Z) else from
	for i = #trail, 1, -1 do
		way += (trail[i].at - last).Magnitude
		last = trail[i].at
		if way >= behind then
			return trail[i]
		end
	end
	return nil
end

-- Whether a switch was used too often: `times` has when it was used, oldest first. Forgets what is long ago.
function GhostBrain.isRestless(rule: any, times: { number }, now: number): boolean
	while times[1] and now - times[1] > rule.Seconds do
		table.remove(times, 1)
	end
	return #times >= rule.Times
end

return GhostBrain
