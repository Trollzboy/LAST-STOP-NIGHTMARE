--[[
	The Attendant's body: it looks, walks and opens doors. What it decides is in Logic/HunterBrain.
	It stands still first, always stares before a chase, and leaves by itself. It is moved by server/Stroll, as customers
	are, and looks like a person: client/Motion/Skin hangs the detailed body on it.

	Sets the shared "Danger" value for everyone, and the attribute "Hunted" on the player it is after.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EntityConfig = require(Shared.Config.EntityConfig)
local HauntConfig = require(Shared.Config.HauntConfig)
local MapTags = require(Shared.Config.MapTags)
local MoveConfig = require(Shared.Config.MoveConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local HunterBrain = require(Shared.Logic.HunterBrain)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local Acts = require(Server.Acts)
local Collisions = require(Server.Collisions)
local Rig = require(Server.Customers.Rig)
local HuntMap = require(script.Parent.HuntMap)
local Stroll = require(Server.Stroll)
local Notify = require(Server.Notify)
local Presence = require(Server.Presence)
local Requests = require(Server.Requests)
local CrewService = require(Server.Services.CrewService)
local DoorService = require(Server.Services.DoorService)
local UpgradeService = require(Server.Services.UpgradeService)

local CONFIG = EntityConfig.Attendant
local FREE = { -- when he may go home, without the detailed body
	Skin = Color3.fromRGB(206, 166, 138),
	Shirt = Color3.fromRGB(92, 30, 26),
	Pants = Color3.fromRGB(26, 26, 30),
}
local STEP_SECONDS = 0.1
local REPLAN_SECONDS = 0.6
local DOOR_RANGE = 3 -- studs from a shut door where he stops
local LEAVE_SECONDS = 30 -- gone by then even if it could not get out
local SPAWN_DISTANCE = 35
local CHEST = Vector3.new(0, 3, 0) -- over his feet: as high as the root of a player
local EYES = Vector3.new(0, 6, 0)
local HEAD_HEIGHT = Vector3.new(0, 1.4, 0)
local CROUCHED_HEIGHT = HEAD_HEIGHT - Vector3.new(0, MoveConfig.CrouchEyes, 0)
local DANGER = {
	Watching = "Watching",
	Hunting = "Hunting",
	Searching = "Hunting",
	Resting = "Hunting",
	Noticing = "Chasing",
	Chasing = "Chasing",
}

local Attendant = {}
Attendant.__index = Attendant

local current = nil

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function nearestPlayer(position: Vector3): (BasePart?, number)
	local nearest, best = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local distance = root and (root.Position - position).Magnitude or math.huge
		if distance < best then
			nearest, best = root, distance
		end
	end
	return nearest, best
end

-- A dark edge of the map, not close to anyone if possible.
local function chooseSpawn(): Vector3
	local far, furthest, furthestDistance = {}, nil, -1
	for _, part in CollectionService:GetTagged(MapTags.HuntSpawn) do
		local _, distance = nearestPlayer(part.Position)
		if distance >= SPAWN_DISTANCE then
			table.insert(far, part.Position)
		end
		if distance > furthestDistance then
			furthest, furthestDistance = part.Position, distance
		end
	end
	return if #far > 0 then far[math.random(#far)] else furthest
end

-- He may go home: the eyes go out, and he is only a man in an old uniform.
function Attendant.free(model: Model)
	Rig.paint(model, FREE.Skin, FREE.Shirt, FREE.Pants)
	model:SetAttribute("Style", "Freed")
end

-- Every device can copy his body, for its jumpscares (client/Controllers/HauntController).
function Attendant.lend()
	local model = Rig.create("Attendant")
	model.Name = HauntConfig.Body
	model.Parent = ReplicatedStorage
end

local function buildBody(): Model
	local model = Rig.create("Attendant")
	model.Name = "Attendant"
	Collisions.apply(model, "Customers") -- so it cannot push players, or be blocked by them
	CollectionService:AddTag(model, RuntimeTags.Attendant)
	return model
end

function Attendant:_position(): Vector3
	return self._stroll.feet + CHEST
end

---------------------------------------------------------------- senses

-- Whether it can see this player now. `isChasing`: it already knows where they are, so it need not face them.
function Attendant:_sees(player: Player, isChasing: boolean): boolean
	local root = rootOf(player)
	if not root or not Requests.isAble(player) or CrewService.isSafe(player) then
		return false
	end
	local gap = root.Position - self:_position()
	local distance = gap.Magnitude
	if distance > CONFIG.SightRange then
		return false
	end
	local isInFront = gap:Dot(self._stroll.look) > distance * 0.35
	if not (isChasing or isInFront or distance <= CONFIG.SenseRange) then
		return false
	end
	-- Somebody who crouches is as low as they look, so a counter or a car can hide them.
	local head = if player:GetAttribute("Pace") == "Crouch" then CROUCHED_HEIGHT else HEAD_HEIGHT
	return HuntMap.canSee(self._stroll.feet + EYES, root.Position + head)
end

function Attendant:_look(): (Player?, boolean)
	local target = self._brain.target
	local seen = nil
	if target then
		seen = if self:_sees(target, true) then target else nil
	else
		local best = math.huge
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			local distance = root and (root.Position - self:_position()).Magnitude or math.huge
			if distance < best and self:_sees(player, false) then
				seen, best = player, distance
			end
		end
	end
	if not seen then
		return nil, false
	end
	local position = (rootOf(seen) :: BasePart).Position
	self._lastSeen = position
	return seen, flatten(position - self._stroll.feet).Magnitude <= CONFIG.Reach
end

---------------------------------------------------------------- moving

function Attendant:_stand(facing: Vector3?)
	self._goal, self._door = nil, nil
	if self._stroll:isWalking() or facing then
		self._stroll:stand(facing)
	end
	if self._walk.IsPlaying then
		self._walk:Stop()
		self._model:SetAttribute("Moving", nil)
	end
end

-- Goes there by whatever way there is, without stopping first.
function Attendant:_go(goal: Vector3, speed: number)
	self._goal, self._speed = goal, speed
	self._stroll:go(HuntMap.route(self._stroll:ahead(), goal), speed)
	if not self._walk.IsPlaying then
		self._walk:Play()
		self._model:SetAttribute("Moving", true)
	end
	self._walk:AdjustSpeed(speed / 12)
end

-- Takes the next step to where _go sent it, and opens doors on the way. Returns true when it is there.
function Attendant:_follow(now: number): boolean
	local stroll = self._stroll
	local goal = self._goal
	local door = self._door
	if door then
		if DoorService.isOpen(door) or now - self._doorSince >= UpgradeService.value("Doors") then
			DoorService.open(door, stroll.feet)
			Acts.play(self._model, "Reach", door.Position)
			self._door = nil
			self:_go(goal, self._speed)
		end
		return false
	end
	local time = workspace:GetServerTimeNow()
	stroll:place(time)
	if stroll:left(time) <= 0 then
		return true
	end
	local corner = stroll:nextCorner(time)
	local shut = corner and DoorService.shutDoorBetween(stroll.feet, corner)
	if shut and flatten(shut.Position - stroll.feet).Magnitude <= DOOR_RANGE then
		self:_stand(shut.Position)
		self._goal, self._door, self._doorSince = goal, shut, now
	end
	return false
end

function Attendant:_move(now: number)
	local state = self._brain.state
	if state == "Watching" then
		local root = nearestPlayer(self:_position())
		self:_stand(root and root.Position)
	elseif state == "Noticing" then
		self:_stand(self._lastSeen)
	elseif state == "Resting" then
		self:_stand()
	elseif state == "Hunting" then
		if not self._goal then
			local root = nearestPlayer(self:_position())
			self:_go(HuntMap.wander(root and root.Position), CONFIG.HuntSpeed)
		end
		if self:_follow(now) then
			self._goal = nil
		end
	elseif state == "Chasing" or state == "Searching" then
		local isChasing = state == "Chasing"
		local isLate = isChasing and now - self._plannedAt > REPLAN_SECONDS
		if not self._door and (not self._goal or isLate) then
			self._plannedAt = now
			self:_go(self._lastSeen, if isChasing then CONFIG.ChaseSpeed else CONFIG.HuntSpeed)
		end
		if self:_follow(now) then
			self:_stand()
			self._goal = self._lastSeen -- it is there
		end
	end
end

---------------------------------------------------------------- life

function Attendant:_entered(state: string)
	self._goal, self._door = nil, nil
	SharedState.set("Danger", DANGER[state])
	local target = self._brain.target
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Hunted", if player == target then true else nil)
	end
	if state == "Noticing" then
		Notify.cue("Seen")
	end
end

function Attendant:_leave()
	self:_go(chooseSpawn(), CONFIG.HuntSpeed)
	local startedAt = os.clock()
	while os.clock() - startedAt < LEAVE_SECONDS and not self:_follow(os.clock()) do
		task.wait(STEP_SECONDS)
	end
end

-- Whether it is after this player and can see them right now.
function Attendant.isWatching(player: Player): boolean
	return current ~= nil and current._brain.target == player and current:_sees(player, true)
end

-- One visit. Yields until it has gone.
function Attendant.run(cleanup: any)
	local model = buildBody()
	cleanup:add(function()
		current = nil
		SharedState.set("Danger", nil)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Hunted", nil)
		end
		model:Destroy()
	end)
	local spawnPoint = chooseSpawn()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local stroll =
		Stroll.new(model, humanoid.HipHeight + root.Size.Y / 2, CFrame.new(HuntMap.floor(spawnPoint)))
	model.Parent = workspace

	local now = os.clock()
	local self = setmetatable({
		_model = model,
		_stroll = stroll,
		_brain = HunterBrain.new(CONFIG, now, math.ceil(Presence.activeCount() / 2)),
		_lastSeen = spawnPoint,
		_goal = nil,
		_speed = CONFIG.HuntSpeed,
		_plannedAt = now,
		_door = nil,
		_doorSince = now,
	}, Attendant)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	self._walk = animator:LoadAnimation(model:FindFirstChild("walk"))
	self._walk.Looped = true
	local idle = animator:LoadAnimation(model:FindFirstChild("idle"))
	idle.Looped = true
	idle.Priority = Enum.AnimationPriority.Idle
	idle:Play()
	current = self

	local state = nil
	while true do
		now = os.clock()
		local caught = self._brain:update(now, self:_look())
		if caught and CrewService.down(caught, false, nil, "Attendant") then
			Acts.play(model, "Catch", self._lastSeen)
			Notify.cue("Caught")
		end
		if self._brain.state ~= state then
			state = self._brain.state
			self:_entered(state)
		end
		if state == "Leaving" then
			break
		end
		self:_move(now)
		task.wait(STEP_SECONDS)
	end
	self:_leave()
end

return Attendant
