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
local Rig = require(script.Parent.Rig)
local Routes = require(script.Parent.Routes)

local MARK_HEIGHT = 1 -- studs from the floor to the middle of a waypoint in the map
local STEP_SECONDS = 0.1
local ARRIVED = 1.6 -- studs; Humanoid:MoveTo may stop about one stud short
local CLOSE = 0.3 -- studs: not worth a step
local STUCK_SECONDS = 2.5
local MOVE_REFRESH_SECONDS = 5 -- Humanoid:MoveTo gives up after 8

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
	-- Legs are not equally long. Starting too low or too high, they would jump or drop.
	local feet = if typeof(where) == "CFrame"
		then where
		else CFrame.new(Routes.position(where :: string) - Vector3.new(0, MARK_HEIGHT, 0))
	model:PivotTo(feet * CFrame.new(0, self._humanoid.HipHeight + self._root.Size.Y / 2, 0))
	model.Parent = workspace
	self._root:SetNetworkOwner(nil) -- otherwise the nearest player's device would control it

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

-- Walks in a straight line. Yields until there. If something is in the way, it is skipped past.
-- `keepWalking` leaves the walk animation running, for a route with more points to come.
function Customer:walkTo(target: Vector3, keepWalking: boolean?)
	local humanoid, root = self._humanoid, self._root
	local best = flatDistance(root.Position, target)
	if best <= ARRIVED then
		return
	end
	local progressAt, orderedAt = os.clock(), os.clock()
	humanoid.AutoRotate = true
	humanoid:MoveTo(target)
	if self.tell ~= "NoSteps" then
		if not self._walk.IsPlaying then
			self._walk:Play()
		end
		self.model:SetAttribute("Moving", true)
	end
	while true do
		task.wait(STEP_SECONDS)
		local now = os.clock()
		local distance = flatDistance(root.Position, target)
		if distance <= ARRIVED then
			break
		elseif distance < best - 0.5 then
			best, progressAt = distance, now
		elseif now - progressAt > STUCK_SECONDS then
			warn(`[Customer] Stuck at {root.Position} on the way to {target}; moved past it`)
			self.model:PivotTo(CFrame.new(target.X, root.Position.Y + 0.5, target.Z))
			break
		end
		if now - orderedAt > MOVE_REFRESH_SECONDS then
			orderedAt = now
			humanoid:MoveTo(target)
		end
	end
	if not keepWalking then
		self:halt()
	end
end

-- Stops moving and walking together. Sliding on without the animation is how an anomaly gives itself away.
function Customer:halt()
	self._humanoid:MoveTo(self._root.Position)
	self._walk:Stop()
	self.model:SetAttribute("Moving", nil)
end

-- Walks somewhere, around what is in the way.
function Customer:goTo(target: Vector3)
	for _, position in Routes.way(self._root.Position, target) do
		self:walkTo(position, true)
	end
	self:halt()
end

-- Follows the waypoints to one of them.
function Customer:travel(waypointId: string)
	for _, position in Routes.between(self._root.Position, waypointId) do
		self:walkTo(position, true)
	end
	self:halt()
end

-- Walks to these points, { x, z } after { x, z }, or back from the last to the first.
function Customer:follow(points: { { number } }, isBack: boolean?)
	for i = 1, #points do
		local point = points[if isBack then #points - i + 1 else i]
		self:walkTo(Vector3.new(point[1], self._root.Position.Y, point[2]), true)
	end
end

function Customer:position(): Vector3
	return self._root.Position
end

-- How far that is above the floor.
function Customer:height(): number
	return self._humanoid.HipHeight + self._root.Size.Y / 2
end

function Customer:face(target: Vector3)
	local position = self._root.Position
	if flatDistance(position, target) > 0.1 then
		-- Still finishing its last step, it would turn back to where it was walking.
		self._humanoid:MoveTo(position)
		self._humanoid.AutoRotate = false
		self.model:PivotTo(CFrame.lookAt(position, Vector3.new(target.X, position.Y, target.Z)))
	end
end

-- Over a short way that has something solid in it, such as a stool. Clients draw it, as for ResidentService.
function Customer:_glide(from: Vector3, to: Vector3, goal: CFrame, seconds: number)
	local model = self.model
	model:SetAttribute("WalkFrom", from)
	model:SetAttribute("WalkTo", to)
	model:SetAttribute("WalkSeconds", seconds)
	model:SetAttribute("WalkAt", workspace:GetServerTimeNow())
	if self.tell ~= "NoSteps" then
		model:SetAttribute("Moving", true)
	end
	task.wait(seconds)
	model:PivotTo(goal)
	model:SetAttribute("Moving", nil)
	model:SetAttribute("WalkAt", nil)
end

--[[
	Walks to a stool and sits down on it. `stool` is on the floor under its middle, `height` that of the seat, and
	`way` says where they look: 1 along -Z, to the counter, or -1. Yields until they sit.
]]
function Customer:sit(stool: Vector3, height: number, way: number)
	local root = self._root
	local beside = stool + Vector3.new(0, 0, CoffeeConfig.Beside)
	self:walkTo(beside)
	self:face(stool)
	root.Anchored = true -- physics would push them off again
	local over = Vector3.new(0, self._humanoid.HipHeight + root.Size.Y / 2, 0)
	self.seat = { beside = beside, stool = stool }
	local at = stool + over
	local floor = Vector3.new(root.Position.X, stool.Y, root.Position.Z)
	self:_glide(floor, stool, CFrame.lookAt(at, at - Vector3.new(0, 0, way)), CoffeeConfig.SitSeconds)
	self.model:SetAttribute("Seat", height)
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
	local over = Vector3.new(0, self._humanoid.HipHeight + self._root.Size.Y / 2, 0)
	local at = seat.beside + over
	self:_glide(seat.stool, seat.beside, CFrame.lookAt(at, at + Vector3.zAxis), CoffeeConfig.SitSeconds)
	self:letGo()
end

-- Physics moves them again, after glideTo().
function Customer:letGo()
	self._root.Anchored = false
	self._root:SetNetworkOwner(nil)
end

-- In a straight line through whatever is there, such as a door that is too narrow for physics. `place` is on the
-- floor. They stay exactly there until letGo(). Yields until there.
function Customer:glideTo(place: Vector3)
	local root = self._root
	root.Anchored = true
	local from = Vector3.new(root.Position.X, place.Y, root.Position.Z)
	local way = place - from
	if way.Magnitude > CLOSE then
		local at = place + Vector3.new(0, self._humanoid.HipHeight + root.Size.Y / 2, 0)
		self:_glide(from, place, CFrame.lookAt(at, at + way), way.Magnitude / self.archetype.WalkSpeed)
	end
end

-- Puts them somewhere at once, for when nobody can see it.
function Customer:standAt(position: Vector3, facing: Vector3)
	self.model:PivotTo(CFrame.new(position.X, self._root.Position.Y, position.Z))
	self:face(facing)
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
