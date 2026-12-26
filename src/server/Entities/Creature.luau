--[[
	The body of one of the three creatures: it walks, stops at doors, chases and leaves. When it does which is in
	Logic/HunterBrain, as for the Attendant. What it notices and what it is there for is its mind, one module each in
	server/Creatures:

	  Mind.new(creature, now)              what it remembers during one visit
	  mind.first                           where it goes first: it comes from the edge of the map nearest to that
	  mind:notices(player, isTarget, now)  where it believes this player is, or nil if it does not notice them.
	                                       Only asked about players who can be hunted now
	  mind:hunt(now)                       what it does while it is after nobody
	  mind:chase(now), mind:search(now)    optional, instead of going where it noticed them last
	  mind:tick(now)                       optional, every time it thinks
	  mind:stop()                          optional, when it begins to leave, and again when it has gone
	  Mind.DoorPose                        a pose in MotionConfig for a shut door in its way
	  Mind.IsBlindAtDoors                  whether it notices nobody meanwhile, unless it is after somebody
	  Mind.Watches                         whether it sees where the one it is after hides

	The body is anchored and never pushes anybody. Clients draw its way themselves (client/Motion/Walker): each straight
	piece is told a moment before it begins, so that it never stands still between two of them.

	Sets the shared "Creature" and "CreatureState" for everyone, and "Hunted" and "HuntedBy" on the player it is after.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local HunterBrain = require(Shared.Logic.HunterBrain)
local Residents = require(Shared.Logic.Residents)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local Acts = require(Server.Acts)
local Cast = require(Server.Residents.Cast)
local HuntMap = require(script.Parent.HuntMap)
local Notify = require(Server.Notify)
local Requests = require(Server.Requests)
local CrewService = require(Server.Services.CrewService)
local DoorService = require(Server.Services.DoorService)
local UpgradeService = require(Server.Services.UpgradeService)

local FLAT = Vector3.new(1, 0, 1)
local REPLAN_SECONDS = 0.5
local AHEAD = 0.45 -- seconds before the end of one piece of its way that the next is told
local AT_DOOR = 2.7 -- studs from a shut door where it stops
local LEAVES_DOOR = 0.8 -- seconds a shut door holds it on its way out
local GRAB_SECONDS = 1.4
local STOREY = 7 -- studs. Nobody is caught through a floor
local SHOWN = { -- what everybody is told. Nothing while it leaves
	Watching = "Watching",
	Hunting = "Hunting",
	Searching = "Hunting",
	Resting = "Hunting",
	Noticing = "Chasing",
	Chasing = "Chasing",
}

local Creature = {}
Creature.__index = Creature

type Leg = { from: Vector3, to: Vector3, at: number, seconds: number }

local current = nil

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearestPlayer(position: Vector3): (BasePart?, number)
	local nearest, best = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local distance = if root then (root.Position - position).Magnitude else math.huge
		if distance < best then
			nearest, best = root, distance
		end
	end
	return nearest, best
end

-- The dark edge of the map that is nearest to a place, but not close to anyone if possible.
local function chooseEdge(place: Vector3): Vector3
	local best, bestDistance, furthest, furthestDistance = nil, math.huge, nil, -1
	for _, part in CollectionService:GetTagged(MapTags.HuntSpawn) do
		local _, distance = nearestPlayer(part.Position)
		local gap = (part.Position - place).Magnitude
		if distance >= CreatureConfig.SpawnAway and gap < bestDistance then
			best, bestDistance = part.Position, gap
		end
		if distance > furthestDistance then
			furthest, furthestDistance = part.Position, distance
		end
	end
	return best or furthest
end

-- Its places in the map, in no order.
function Creature.spots(name: string): { BasePart }
	local spots = {}
	for _, part in CollectionService:GetTagged(MapTags.CreatureSpot) do
		if part:GetAttribute("Who") == name then
			table.insert(spots, part)
		end
	end
	return spots
end

---------------------------------------------------------------- walking

-- Where it is now, and which way its body goes.
function Creature:_place(now: number)
	local legs = self._legs
	while legs[2] and now >= legs[2].at do
		table.remove(legs, 1)
	end
	local leg: Leg? = legs[1]
	if leg then
		local t = Residents.along(leg.at, leg.seconds, now)
		local gap = (leg.to - leg.from) * FLAT
		self.feet = leg.from:Lerp(leg.to, t)
		if gap.Magnitude > 0.05 then
			self.look = gap.Unit
		end
		if t == 1 and not legs[2] and #self._path == 0 then
			table.clear(legs)
			self:_stand(nil)
		end
	end
	self.root.CFrame = Cast.rootAt(self.model, CFrame.lookAt(self.feet, self.feet + self.look))
end

function Creature:_stand(facing: Vector3?)
	local gap = if facing then (facing - self.feet) * FLAT else Vector3.zero
	if gap.Magnitude > 0.5 then
		self.look = gap.Unit
	end
	local model = self.model
	model:SetAttribute("At", CFrame.lookAt(self.feet, self.feet + self.look))
	model:SetAttribute("WalkAt", nil)
	model:SetAttribute("Moving", nil)
end

-- Stops where it is.
function Creature:halt(facing: Vector3?)
	self._goal, self._door = nil, nil
	table.clear(self._path)
	table.clear(self._legs)
	self:_stand(facing)
end

-- Tells the next straight piece of its way, if there is one.
function Creature:_nextLeg(now: number)
	local last: Leg? = self._legs[#self._legs]
	local from = if last then last.to else self.feet
	local at = if last then last.at + last.seconds else now
	while self._path[1] do
		local to = HuntMap.floor(table.remove(self._path, 1))
		local distance = ((to - from) * FLAT).Magnitude
		if distance > 0.3 then
			local leg: Leg = { from = from, to = to, at = at, seconds = distance / self._speed }
			table.insert(self._legs, leg)
			local model = self.model
			model:SetAttribute("WalkFrom", leg.from)
			model:SetAttribute("WalkTo", leg.to)
			model:SetAttribute("WalkSeconds", leg.seconds)
			model:SetAttribute("Moving", true)
			model:SetAttribute("WalkAt", leg.at) -- last: this is what clients wait for
			return
		end
	end
end

-- Steps aside for the regulars, who hardly ever move. Returns the way from one place to another.
local function around(from: Vector3, to: Vector3): { Vector3 }
	local line = (to - from) * FLAT
	if line.Magnitude < 1 then
		return { to }
	end
	for _, model in CollectionService:GetTagged(RuntimeTags.Resident) do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local who = root.Position
			local t = math.clamp(((who - from) * FLAT):Dot(line) / line:Dot(line), 0, 1)
			local nearest = from + line * t
			local aside = (nearest - who) * FLAT
			if t > 0 and t < 1 and aside.Magnitude < CreatureConfig.Beside * 0.7 then
				local side = Vector3.new(-line.Z, 0, line.X).Unit
				if side:Dot(aside) < 0 then
					side = -side
				end
				for _, share in { 1, -1, 1.5, -1.5 } do
					local by = Vector3.new(who.X, from.Y, who.Z) + side * CreatureConfig.Beside * share
					if HuntMap.canWalk(from, by) and HuntMap.canWalk(by, to) then
						return { by, to }
					end
				end
			end
		end
	end
	return { to }
end

-- Follows these places in a row, from where it is.
function Creature:follow(points: { Vector3 }, speed: number, now: number)
	self:_place(now)
	table.clear(self._legs)
	table.clear(self._path)
	self._door = nil
	self._speed = speed
	self._goal = points[#points]
	local from = self.feet
	for _, point in points do
		for _, place in around(from, point) do
			table.insert(self._path, place)
		end
		from = point
	end
	self:_nextLeg(now)
	if not self._legs[1] then
		self:_stand(nil)
	end
end

-- Walks there, by whatever way there is. Asking again for the same place changes nothing.
function Creature:go(goal: Vector3, speed: number, now: number)
	if self._goal and speed == self._speed and ((goal - self._goal) * FLAT).Magnitude < 1 then
		return
	end
	self:follow(HuntMap.route(self.feet, goal), speed, now)
	self._goal = goal
end

-- Whether it stands where go() or follow() sent it.
function Creature:isThere(): boolean
	return self._goal ~= nil and #self._legs == 0 and #self._path == 0 and self._door == nil
end

-- Holds a pose until release(), or until it is after somebody. `isBusy` is told to everyone: see CreatureConfig.
function Creature:hold(pose: string, at: Vector3?, isBusy: boolean?)
	Acts.start(self.model, pose, at)
	self.isBusy = isBusy == true
	self:_tell()
end

function Creature:release()
	if self.model:GetAttribute("Doing") then
		Acts.stop(self.model)
	end
	self.isBusy = false
	self:_tell()
end

-- How long a shut door holds it: longer while it only goes round, so that there is time to get away.
function Creature:_holds(): number
	local state = self._brain.state
	if state == "Leaving" then
		return LEAVES_DOOR
	end
	local lock = UpgradeService.value("Doors")
	return if state == "Chasing" then lock else math.max(lock, self.config.TrySeconds or 0)
end

function Creature:_walk(now: number)
	self:_place(now)
	local door = self._door
	if door then
		if not DoorService.isOpen(door.part) and now - door.since < self:_holds() then
			return
		end
		local path = door.path
		DoorService.open(door.part)
		self._door = nil
		self:release()
		self._path = path
		self:_nextLeg(now)
		return
	end
	local leg: Leg? = self._legs[1]
	if not leg then
		return
	end
	local shut = DoorService.shutDoorBetween(self.feet, leg.to)
	if shut and math.abs(shut.CFrame:PointToObjectSpace(self.feet).Z) <= AT_DOOR then
		local path = { leg.to }
		if self._legs[2] then
			table.insert(path, self._legs[2].to)
		end
		table.move(self._path, 1, #self._path, #path + 1, path)
		table.clear(self._legs)
		self._path = {}
		self:_stand(shut.Position)
		self._door = { part = shut, since = now, path = path }
		-- Only who goes round on his own has the time to be busy with a lock.
		local isBusy = self._mind.IsBlindAtDoors == true and self._brain.state == "Hunting"
		self:hold(self._mind.DoorPose, shut.Position, isBusy)
		return
	end
	local last = self._legs[#self._legs]
	if #self._path > 0 and last.at + last.seconds - now < AHEAD then
		self:_nextLeg(now)
	end
end

---------------------------------------------------------------- senses

local function canBeHunted(player: Player): boolean
	return rootOf(player) ~= nil and Requests.isAble(player) and not CrewService.isSafe(player)
end

-- Whether nothing solid is between its head and a place.
function Creature:canSee(place: Vector3): boolean
	return HuntMap.canSee(self.feet + Vector3.new(0, self.config.Eyes, 0), place)
end

function Creature:_look(now: number): (Player?, boolean)
	local target = self._brain.target
	local seen, at = nil, nil
	if target then
		at = if canBeHunted(target) then self._mind:notices(target, true, now) else nil
		seen = if at then target else nil
	else
		local best = math.huge
		for _, player in Players:GetPlayers() do
			local place = if canBeHunted(player) then self._mind:notices(player, false, now) else nil
			local distance = if place then (place - self.feet).Magnitude else math.huge
			if distance < best then
				seen, at, best = player, place, distance
			end
		end
	end
	if not seen then
		return nil, false
	end
	self.lastNoticed = at
	local gap = (rootOf(seen) :: BasePart).Position - self.feet
	return seen, (gap * FLAT).Magnitude <= self.config.Reach and math.abs(gap.Y) < STOREY
end

---------------------------------------------------------------- one visit

function Creature:_tell()
	local shown = SHOWN[self._brain.state]
	if shown == "Hunting" and self.isBusy then
		shown = "Busy"
	end
	SharedState.set("CreatureState", shown)
	SharedState.set("Creature", if shown then self.name else nil)
end

local function clearHunted(but: Player?)
	for _, player in Players:GetPlayers() do
		if player ~= but and player:GetAttribute("HuntedBy") then
			player:SetAttribute("Hunted", nil)
			player:SetAttribute("HuntedBy", nil)
		end
	end
end

function Creature:_stopMind()
	if self._mind.stop then
		self._mind:stop()
	end
end

function Creature:_entered(state: string)
	if state == "Leaving" then
		self:_stopMind()
	end
	self:halt()
	self:release() -- and tells everyone
	local target = self._brain.target
	clearHunted(target)
	if target then
		target:SetAttribute("HuntedBy", self.name)
		target:SetAttribute("Hunted", true)
	end
	if state == "Noticing" then
		self:_stand(self.lastNoticed)
		Notify.cue("Seen")
	elseif state == "Watching" then
		local root = nearestPlayer(self.feet)
		self:_stand(root and root.Position)
	end
end

function Creature:_act(state: string, now: number)
	local mind, config = self._mind, self.config
	if state == "Hunting" then
		mind:hunt(now)
	elseif state == "Chasing" then
		if mind.chase then
			mind:chase(now)
		elseif not self._door and now - self._plannedAt >= REPLAN_SECONDS then
			self._plannedAt = now
			self:go(self.lastNoticed, config.ChaseSpeed, now)
		end
	elseif state == "Searching" then
		if mind.search then
			mind:search(now)
		else
			self:go(self.lastNoticed, config.HuntSpeed, now)
		end
	end
end

function Creature:_leave()
	local startedAt = workspace:GetServerTimeNow()
	self:go(chooseEdge(self.feet), self.config.LeaveSpeed, startedAt)
	while not self:isThere() and workspace:GetServerTimeNow() - startedAt < CreatureConfig.LeaveSeconds do
		task.wait(CreatureConfig.Tick)
		self:_walk(workspace:GetServerTimeNow())
	end
end

function Creature:target(): Player?
	return self._brain.target
end

-- It has done what it came for, or has been sent away.
function Creature:finish()
	self._brain:leave(workspace:GetServerTimeNow())
	self:_stopMind()
end

-- Whether it is after this player and knows by its eyes where they are right now, so that they cannot hide.
function Creature.isWatching(player: Player): boolean
	return current ~= nil
		and current._mind.Watches == true
		and current._brain.target == player
		and canBeHunted(player)
		and current._mind:notices(player, true, workspace:GetServerTimeNow()) ~= nil
end

-- The one that is there now, or nil. For the things in the map that have to do with it.
function Creature.current(): any
	return current
end

-- Whether the map has places for it. A map from before the creatures has none.
function Creature.isReady(name: string): boolean
	return #Creature.spots(name) > 0
end

-- One visit. Yields until it has gone.
function Creature.run(name: string, cleanup: any)
	local config = CreatureConfig.Kinds[name]
	local Mind = require(Server.Creatures:FindFirstChild(name)) :: any
	local now = workspace:GetServerTimeNow()
	local self = setmetatable({
		name = name,
		config = config,
		model = nil,
		root = nil,
		feet = Vector3.zero,
		look = -Vector3.zAxis,
		lastNoticed = Vector3.zero,
		isBusy = false,
		_brain = HunterBrain.new(config, now, 1),
		_mind = nil,
		_goal = nil,
		_speed = 0,
		_path = {},
		_legs = {},
		_door = nil,
		_plannedAt = -math.huge,
	}, Creature)
	self._mind = Mind.new(self, now)
	self.feet = HuntMap.floor(chooseEdge(self._mind.first))
	self.lastNoticed = self.feet
	local model = Cast.build(name, config.Paint, CFrame.new(self.feet))
	model:SetAttribute("Style", name)
	self.model, self.root = model, model.PrimaryPart
	local isOver = false
	local function finish()
		if isOver then
			return
		end
		isOver = true
		self:_stopMind()
		current = nil
		SharedState.set("Creature", nil)
		SharedState.set("CreatureState", nil)
		clearHunted(nil)
		model:Destroy()
	end
	cleanup:add(finish)
	self:_entered("Watching")
	model.Parent = workspace
	CollectionService:AddTag(model, RuntimeTags.Creature) -- last, so that whoever finds it finds all of it
	current = self

	local state = "Watching"
	while true do
		now = workspace:GetServerTimeNow()
		if self._mind.tick then
			self._mind:tick(now)
		end
		local place = self.lastNoticed
		local caught = self._brain:update(now, self:_look(now))
		if self._brain.state ~= state then
			state = self._brain.state
			self:_entered(state)
		end
		if caught then
			local root = rootOf(caught)
			place = if root then root.Position else place
			if CrewService.down(caught, true, config.Hint, name) then
				self:_stand(place)
				Acts.play(model, "Grab", place)
				Notify.cue("Caught")
				task.wait(GRAB_SECONDS)
			end
		end
		if state == "Leaving" then
			break
		end
		self:_act(state, now)
		self:_walk(now)
		local _, distance = nearestPlayer(self.feet)
		task.wait(if distance > CreatureConfig.Far then CreatureConfig.FarTick else CreatureConfig.Tick)
	end
	self:_leave()
	finish()
end

return Creature
