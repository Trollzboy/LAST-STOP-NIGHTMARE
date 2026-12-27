--[[
	One customer. Behaviours (server/Behaviours) are written as plain step-by-step scripts using these methods.
	Anything a behaviour must undo goes in one of these, which run however the visit ends:
	  customer.visit    business that ends when the visit is settled: the queue, the basket, the prompt
	  customer.cleanup  the body itself, removed last

	customer.fake is what is wrong with somebody who only looks like a regular (see ImpostorConfig), otherwise nil.

	customer.tell and customer.habit say how this one behaves oddly (see AnomalyConfig). They stay on the
	server. Nothing on the model may give them away except what a player can see it do.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cleanup = require(Shared.Cleanup)
local CoffeeConfig = require(Shared.Config.CoffeeConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Acts = require(script.Parent.Parent.Acts)
local Collisions = require(script.Parent.Parent.Collisions)
local Stroll = require(script.Parent.Parent.Stroll)
local Rig = require(script.Parent.Rig)
local Routes = require(script.Parent.Routes)

local MARK_HEIGHT = 1 -- studs from the floor to the middle of a waypoint in the map
local STEP_SECONDS = 0.1
local CLOSE = 0.3 -- studs: not worth a step
local ONWARD = 0.35 -- seconds before they are there, the next part of a longer way can be told

local lastVisitId = 0

local Customer = {}
Customer.__index = Customer

function Customer.new(archetypeName: string, archetype: any)
	return setmetatable({
		archetypeName = archetypeName,
		archetype = archetype,
		patience = archetype.Patience, -- seconds left
		fullPatience = archetype.Patience,
		cleanup = Cleanup.new(),
		visit = Cleanup.new(),
		tell = nil :: string?,
		habit = nil :: any,
		fake = nil :: any,
		hasPaid = false,
		seat = nil :: { beside: Vector3, stool: Vector3 }?, -- while they sit
		isAway = false, -- in a room of the motel, where nobody can see or serve them
		model = nil :: Model?,
		_speeches = 0,
		_isOnward = false, -- they are about to get to the end of a part of their way, and more of it is to come
	}, Customer)
end

---------------------------------------------------------------- body

-- Uses an existing model, such as a car, as this customer's body.
function Customer:useBody(model: Model)
	self.model = model
	self.cleanup:add(model)
end

-- Creates a walking body at a waypoint, or with its feet at a place.
function Customer:appear(where: string | CFrame)
	local model = Rig.create(self.archetypeName)
	lastVisitId += 1
	model:SetAttribute("BubblePart", "Head")
	model:SetAttribute("VisitId", lastVisitId)
	CollectionService:AddTag(model, RuntimeTags.Customer)
	Collisions.apply(model, "Customers")
	self:useBody(model)

	self._humanoid = model:FindFirstChildOfClass("Humanoid")
	self._root = model:FindFirstChild("HumanoidRootPart")
	self._humanoid.WalkSpeed = self.archetype.WalkSpeed
	local feet = if typeof(where) == "CFrame"
		then where
		else CFrame.new(Routes.position(where :: string) - Vector3.new(0, MARK_HEIGHT, 0))
	self._stroll = Stroll.new(model, self:height(), feet)
	self._hasFaced = typeof(where) == "CFrame"
	model.Parent = workspace

	local animator = self._humanoid:FindFirstChildOfClass("Animator")
	self._walk = animator:LoadAnimation(model:FindFirstChild("walk"))
	self._walk.Looped = true
	local idle = animator:LoadAnimation(model:FindFirstChild("idle"))
	idle.Looped = true
	idle.Priority = Enum.AnimationPriority.Idle
	idle:Play()
end

---------------------------------------------------------------- speech

function Customer:speak(text: string)
	self._speeches += 1
	self.model:SetAttribute("Speech", text)
	self.model:SetAttribute("SpeechSerial", self._speeches)
end

-- Says a random line of this kind from the archetype, e.g. say("SoldOut", { product = "Milk" }).
function Customer:say(kind: string, words: { [string]: any }?)
	local lines = self.archetype.Lines[kind]
	if lines then
		self:speak((string.gsub(lines[math.random(#lines)], "{(%w+)}", words or {})))
	end
end

-- Returns a function to call often, which says one of these lines now and then. {name} is a player's name.
function Customer:chatter(lines: { string }, everySeconds: number, name: (() -> string)?): () -> ()
	local nextAt = -math.huge
	return function()
		local now = os.clock()
		if now >= nextAt then
			nextAt = now + everySeconds
			local line = lines[math.random(#lines)]
			self:speak((string.gsub(line, "{name}", { ["{name}"] = name and name() })))
		end
	end
end

-- Like chatter(), but in order and each line once.
function Customer:recite(lines: { string }, everySeconds: number): () -> ()
	local nextAt, i = -math.huge, 1
	return function()
		local now = os.clock()
		if now >= nextAt and lines[i] then
			nextAt = now + everySeconds
			self:speak(lines[i])
			i += 1
		end
	end
end

---------------------------------------------------------------- moving

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[
	Walks through all these points without stopping at any. Yields until there. `keepWalking`: more of the way is to
	come, so it returns a moment early, and whatever walks next goes on without a pause. `climbs`: a speed, for a way that
	is not on the floor.
]]
function Customer:walk(points: { Vector3 }, keepWalking: boolean?, climbs: number?)
	local stroll = self._stroll
	local isOnward = self._isOnward
	self._isOnward = false
	if not isOnward and #points == 1 and flatDistance(stroll.feet, points[1]) <= CLOSE then
		return
	end
	if not self._hasFaced then
		self._hasFaced = true
		stroll:stand(points[1]) -- it comes from somewhere, and does not have to turn round first
	end
	stroll:go(points, climbs or self.archetype.WalkSpeed, isOnward, climbs ~= nil)
	if self.tell ~= "NoSteps" then
		if not self._walk.IsPlaying then
			self._walk:Play()
		end
		self.model:SetAttribute("Moving", true)
	end
	local early = if keepWalking then ONWARD else 0
	while true do
		local now = workspace:GetServerTimeNow()
		stroll:place(now)
		local left = stroll:left(now)
		if left <= early then
			break
		end
		task.wait(math.min(STEP_SECONDS, left - early))
	end
	if keepWalking then
		self._isOnward = true
	else
		self:halt()
	end
end

-- Walks in a straight line.
function Customer:walkTo(target: Vector3, keepWalking: boolean?)
	self:walk({ target }, keepWalking)
end

-- Stops moving and walking together, or, at the end of a part of their way, when they are there. Sliding on without
-- the animation is how an anomaly gives itself away.
function Customer:halt()
	local stroll = self._stroll
	if self._isOnward then
		self._isOnward = false
		task.wait(stroll:left(workspace:GetServerTimeNow()))
	end
	stroll:stand()
	self._walk:Stop()
	self.model:SetAttribute("Moving", nil)
end

-- Walks somewhere, around what is in the way.
function Customer:goTo(target: Vector3)
	if flatDistance(self._stroll.feet, target) > CLOSE then
		self:walk(Routes.way(self:position(), target))
	end
end

-- Follows the waypoints to one of them.
function Customer:travel(waypointId: string, keepWalking: boolean?)
	self:walk(Routes.between(self:position(), waypointId), keepWalking)
end

-- Walks to these points, { x, z } after { x, z }, or back from the last to the first. More of the way is to come.
function Customer:follow(points: { { number } }, isBack: boolean?)
	local path = {}
	for i = 1, #points do
		local point = points[if isBack then #points - i + 1 else i]
		path[i] = Vector3.new(point[1], self._stroll.feet.Y, point[2])
	end
	self:walk(path, true)
end

function Customer:position(): Vector3
	return self._stroll.feet + Vector3.new(0, self:height(), 0)
end

-- How far that is above the floor. Legs are not equally long.
function Customer:height(): number
	return self._humanoid.HipHeight + self._root.Size.Y / 2
end

function Customer:face(target: Vector3)
	self._stroll:stand(target)
end

--[[
	Walks to a stool and sits down on it. `stool` is on the floor under its middle, `height` that of the seat, and
	`way` says where they look: 1 along -Z, to the counter, or -1. Yields until they sit.
]]
function Customer:sit(stool: Vector3, height: number, way: number)
	local beside = stool + Vector3.new(0, 0, CoffeeConfig.Beside)
	self:walkTo(beside)
	self:face(stool)
	self.seat = { beside = beside, stool = stool }
	self.model:SetAttribute("Perched", true)
	self:_climb(stool)
	self:face(stool - Vector3.new(0, 0, way))
	self.model:SetAttribute("Seat", height)
end

-- A short way through something solid: a stool. No floor is looked for there, or they would stand on the seat.
function Customer:_climb(place: Vector3)
	self:walk(
		{ place },
		false,
		math.max(flatDistance(self._stroll.feet, place) / CoffeeConfig.SitSeconds, 0.5)
	)
end

-- Gets up again, if they sit. Safe to call at any time, also in the middle of sitting down.
function Customer:rise()
	local seat = self.seat
	if not seat then
		return
	end
	self.seat = nil
	self:busy(nil)
	self.model:SetAttribute("Seat", nil)
	self:face(seat.beside)
	self:_climb(seat.beside)
	self.model:SetAttribute("Perched", nil)
end

-- Puts them somewhere at once, for when nobody can see it.
function Customer:standAt(position: Vector3, facing: Vector3)
	self._stroll:put(position, facing)
end

---------------------------------------------------------------- hands

-- Does something once with its hands, to a thing if `at` says where. See MotionConfig.Poses.
function Customer:act(pose: string, at: Vector3?)
	Acts.play(self.model, pose, at)
end

-- Keeps doing something, until called without a pose.
function Customer:busy(pose: string?, at: Vector3?)
	if pose then
		Acts.start(self.model, pose, at)
	else
		Acts.stop(self.model)
	end
end

-- Shows these products in its arm, or on the counter at `place`.
function Customer:carry(products: { any }, place: Vector3?)
	local ids = {}
	for i, product in products do
		ids[i] = product.Id
	end
	self.model:SetAttribute("GoodsAt", place)
	self.model:SetAttribute("Goods", if #ids > 0 then table.concat(ids, ",") else nil)
end

---------------------------------------------------------------- waiting

--[[
	Yields until isDone() is true, or patience runs out. Returns whether it was done in time.
	`isPaused` stops patience draining, e.g. while being served. `each` runs on every step.
]]
function Customer:waitFor(isDone: () -> boolean, isPaused: (() -> boolean)?, each: (() -> ())?): boolean
	local done = isDone()
	while not done and self.patience > 0 do
		local elapsed = task.wait(STEP_SECONDS)
		if not (isPaused and isPaused()) then
			self.patience -= elapsed
		end
		if each then
			each()
		end
		-- Rounded so it is only sent when it visibly changes.
		local fraction = math.clamp(self.patience / self.fullPatience, 0, 1)
		self.model:SetAttribute("Patience", math.ceil(fraction * 20) / 20)
		done = isDone()
	end
	self.model:SetAttribute("Patience", nil)
	return done
end

return Customer
