--[[
	The Attendant's body: it looks, walks and opens doors. What it decides is in Logic/HunterBrain.
	It stands still first, always stares before a chase, and leaves by itself.

	Sets the shared "Danger" value for everyone, and the attribute "Hunted" on the player it is after.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EntityConfig = require(Shared.Config.EntityConfig)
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
local Notify = require(Server.Notify)
local Presence = require(Server.Presence)
local Requests = require(Server.Requests)
local CrewService = require(Server.Services.CrewService)
local DoorService = require(Server.Services.DoorService)
local UpgradeService = require(Server.Services.UpgradeService)

local CONFIG = EntityConfig.Attendant
local LOOK = table.freeze({
	Skin = { Color3.fromRGB(16, 16, 18) },
	Shirt = { Color3.fromRGB(92, 30, 26) }, -- the old station uniform
	Pants = Color3.fromRGB(26, 26, 30),
	Height = 1.05,
	Width = 0.8,
})
local EYES = Color3.fromRGB(236, 232, 210)
local FREE_SKIN = Color3.fromRGB(206, 166, 138)
local STEP_SECONDS = 0.1
local REPLAN_SECONDS = 0.6
local ARRIVED = 1.8
local DOOR_RANGE = 4.5
local STUCK_SECONDS = 2.5
local LEAVE_SECONDS = 30 -- gone by then even if it could not get out
local SPAWN_DISTANCE = 35
local HEAD_WIDTH = 1.2 -- what the cap was made for
local EYE_HEIGHT = Vector3.new(0, 2.6, 0)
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

-- Something he wears: an unseen part that carries a detailed prop. Without the props nothing shows.
local function wear(prop: string, limb: BasePart, at: Vector3, scale: number)
	local part = Instance.new("Part")
	part.Name = prop
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.CFrame = limb.CFrame * CFrame.new(at)
	part:SetAttribute("Prop", prop)
	part:SetAttribute("PropScale", Vector3.one * scale * CONFIG.Scale)
	CollectionService:AddTag(part, MapTags.Prop)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part
	part.Parent = limb.Parent
end

-- Some heads are a wide block with a smaller mesh in it. Then the place for a face tells how deep it is.
local function headDepth(head: BasePart): number
	local face = head:FindFirstChild("FaceFrontAttachment") :: Attachment?
	return if face and face.Position.Z < -0.1 then -2 * face.Position.Z else head.Size.Z
end

-- Makes a body from the "Attendant" rig look like him: tall, no face, only eyes. The old uniform had a cap.
function Attendant.dress(model: Model)
	local head = model:FindFirstChild("Head")
	local face = head:FindFirstChildOfClass("Decal")
	if face then
		face:Destroy()
	end
	local eyes = Instance.new("Part")
	eyes.Name = "Eyes"
	eyes.Size = Vector3.new(0.7, 0.1, 0.1)
	eyes.Color = EYES
	eyes.Material = Enum.Material.Neon
	eyes.CanCollide = false
	eyes.CanQuery = false
	eyes.Massless = true
	eyes.CFrame = head.CFrame * CFrame.new(0, 0.1, -headDepth(head) / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = eyes
	weld.Parent = eyes
	eyes.Parent = model
	local chest = model:FindFirstChild("UpperTorso")
	wear("AttendantCap", head, Vector3.new(0, head.Size.Y * 0.3, 0), head.Size.X / HEAD_WIDTH)
	wear("AttendantTag", chest, chest.Size * Vector3.new(-0.24, 0.2, -0.5) - Vector3.zAxis * 0.03, 1)
	model:ScaleTo(CONFIG.Scale)
end

-- He may go home: the eyes go out, and he is only a man in an old uniform.
function Attendant.free(model: Model)
	Rig.paint(model, FREE_SKIN, LOOK.Shirt[1], LOOK.Pants)
	model:SetAttribute("Style", "Freed")
	local eyes = model:FindFirstChild("Eyes")
	if eyes then
		eyes:Destroy()
	end
end

local function buildBody(): Model
	local model = Rig.create("Attendant")
	model.Name = "Attendant"
	Attendant.dress(model)
	Collisions.apply(model, "Customers") -- so it cannot push players, or be blocked by them
	CollectionService:AddTag(model, RuntimeTags.Attendant)
	return model
end

---------------------------------------------------------------- senses

-- Whether it can see this player now. `isChasing`: it already knows where they are, so it need not face them.
function Attendant:_sees(player: Player, isChasing: boolean): boolean
	local root = rootOf(player)
	if not root or not Requests.isAble(player) or CrewService.isSafe(player) then
		return false
	end
	local gap = root.Position - self._root.Position
	local distance = gap.Magnitude
	if distance > CONFIG.SightRange then
		return false
	end
	local isInFront = gap:Dot(self._root.CFrame.LookVector) > distance * 0.35
	if not (isChasing or isInFront or distance <= CONFIG.SenseRange) then
		return false
	end
	-- Somebody who crouches is as low as they look, so a counter or a car can hide them.
	local head = if player:GetAttribute("Pace") == "Crouch" then CROUCHED_HEIGHT else HEAD_HEIGHT
	return HuntMap.canSee(self._root.Position + EYE_HEIGHT, root.Position + head)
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
			local distance = root and (root.Position - self._root.Position).Magnitude or math.huge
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
	return seen, flatten(position - self._root.Position).Magnitude <= CONFIG.Reach
end

---------------------------------------------------------------- moving

function Attendant:_stand(facing: Vector3?)
	self._path = nil
	self._goal = nil
	if self._walk.IsPlaying then
		self._walk:Stop()
		self._model:SetAttribute("Moving", nil)
	end
	local position = self._root.Position
	self._humanoid:MoveTo(position)
	if facing and flatten(facing - position).Magnitude > 0.5 then
		self._humanoid.AutoRotate = false
		self._model:PivotTo(CFrame.lookAt(position, Vector3.new(facing.X, position.Y, facing.Z)))
	end
end

-- Takes one step along the current path. Returns true at the end of it.
function Attendant:_follow(speed: number, now: number): boolean
	local position = self._root.Position
	local goal = self._path[1]
	while goal and flatten(goal - position).Magnitude <= ARRIVED do
		table.remove(self._path, 1)
		goal = self._path[1]
	end
	if not goal then
		return true
	end

	local door = DoorService.shutDoorBetween(position, goal)
	if door and flatten(door.Position - position).Magnitude <= DOOR_RANGE then
		if self._door ~= door then
			self._door, self._doorSince = door, now
			self._humanoid:MoveTo(position)
		elseif now - self._doorSince >= UpgradeService.value("Doors") then
			DoorService.open(door)
			Acts.play(self._model, "Reach", door.Position)
		end
		self._goal, self._movedAt = nil, now
		return false
	end
	self._door = nil

	if flatten(position - self._movedFrom).Magnitude > 0.5 then
		self._movedFrom, self._movedAt = position, now
	elseif now - self._movedAt > STUCK_SECONDS then
		warn(`[Attendant] Stuck at {position} on the way to {goal}; moved past it`)
		self._model:PivotTo(CFrame.new(goal.X, position.Y + 0.5, goal.Z))
		self._movedAt = now
	end
	self._humanoid.AutoRotate = true
	self._humanoid.WalkSpeed = speed
	if self._goal ~= goal or now - self._orderedAt > 3 then -- Humanoid:MoveTo gives up after 8 s
		self._goal, self._orderedAt = goal, now
		self._humanoid:MoveTo(goal)
	end
	if not self._walk.IsPlaying then
		self._walk:Play()
		self._model:SetAttribute("Moving", true)
	end
	self._walk:AdjustSpeed(speed / 12)
	return false
end

function Attendant:_go(target: Vector3)
	self._path = HuntMap.route(self._root.Position, target)
end

function Attendant:_move(now: number)
	local state = self._brain.state
	if state == "Watching" then
		local root = nearestPlayer(self._root.Position)
		self:_stand(root and root.Position)
	elseif state == "Noticing" then
		self:_stand(self._lastSeen)
	elseif state == "Resting" then
		self:_stand()
	elseif state == "Hunting" then
		if not self._path then
			local root = nearestPlayer(self._root.Position)
			self:_go(HuntMap.wander(root and root.Position))
		end
		if self:_follow(CONFIG.HuntSpeed, now) then
			self._path = nil
		end
	elseif state == "Chasing" or state == "Searching" then
		if not self._path or (state == "Chasing" and now - self._plannedAt > REPLAN_SECONDS) then
			self._plannedAt = now
			self:_go(self._lastSeen)
		end
		self:_follow(if state == "Chasing" then CONFIG.ChaseSpeed else CONFIG.HuntSpeed, now)
	end
end

---------------------------------------------------------------- life

function Attendant:_entered(state: string)
	self._path = nil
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
	self:_go(chooseSpawn())
	local startedAt = os.clock()
	while os.clock() - startedAt < LEAVE_SECONDS and not self:_follow(CONFIG.HuntSpeed, os.clock()) do
		task.wait(STEP_SECONDS)
	end
end

-- Whether it is after this player and can see them right now.
function Attendant.isWatching(player: Player): boolean
	return current ~= nil and current._brain.target == player and current:_sees(player, true)
end

-- Whether its body has loaded.
function Attendant.isReady(): boolean
	return Rig.isReady("Attendant")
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
	model:PivotTo(CFrame.new(spawnPoint))
	model.Parent = workspace

	local now = os.clock()
	local self = setmetatable({
		_model = model,
		_humanoid = model:FindFirstChildOfClass("Humanoid"),
		_root = model:FindFirstChild("HumanoidRootPart"),
		_brain = HunterBrain.new(CONFIG, now, math.ceil(Presence.activeCount() / 2)),
		_lastSeen = spawnPoint,
		_path = nil,
		_goal = nil,
		_orderedAt = now,
		_plannedAt = now,
		_movedFrom = spawnPoint,
		_movedAt = now,
		_door = nil,
		_doorSince = now,
	}, Attendant)
	self._root:SetNetworkOwner(nil)
	local animator = self._humanoid:FindFirstChildOfClass("Animator")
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
			self._movedAt = now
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

function Attendant.start()
	Rig.prepare("Attendant", LOOK)
end

return Attendant
