--[[
	What is heard when things in the world move or are used: doors, shelves, pumps, cars, boxes, the register.
	It only listens to what the server already tells every client about these things, so it costs no traffic and
	everybody nearby hears the same.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local PowerSweep = require(Shared.Logic.PowerSweep)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)

local SETTLED = 2 -- seconds after a shift starts, in which shelves are filled and doors shut by the server
local SAME_MOMENT = 0.05
local NEAR_DOOR = 11 -- studs
local HAND = 0.35 -- seconds until a hand reaches the counter
local NEXT_ITEM = 0.17
local MOST_ITEMS = 3 -- heard, however many are put down
local FALL = 0.4 -- seconds until a body is on the floor
local ENGINE_OFF = 2.5 -- seconds after a car has stopped
local OVER_HOSE = 0.7 -- how much of the way to the pump is behind a car when it rolls over the bell
local SECOND_RING = 0.21 -- seconds after the first
local HONKS_AT = 0.5 -- of a driver's patience
local CRUISE = 26 -- studs a second
local LAMPS = 5 -- of the lamps that go out in a blackout are heard
local STATION = 150 -- studs from the generator
local WORK_REACH = 6 -- studs from the engine to whoever works on it
local ACTS = { Key = "Scan", Till = "Till", Card = "Card" } -- what hands do at the register

local WorldSoundController = {}

local function each(tag: string, add: (any) -> (), remove: ((any) -> ())?)
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	if remove then
		CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	end
	for _, item in CollectionService:GetTagged(tag) do
		task.spawn(add, item)
	end
end

local function onAttribute(item: Instance, name: string, react: (any, any) -> ())
	local before = item:GetAttribute(name)
	item:GetAttributeChangedSignal(name):Connect(function()
		local now = item:GetAttribute(name)
		local old = before
		before = now
		react(now, old)
	end)
end

-- Not while the server gets the station ready, or puts it back.
local function isPlaying(): boolean
	local startedAt = SharedState.get("ShiftStartedAt")
	return SharedState.get("State") == "Shift"
		and startedAt ~= nil
		and workspace:GetServerTimeNow() - startedAt > SETTLED
end

---------------------------------------------------------------- doors

local function isCustomerNear(position: Vector3): boolean
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude < NEAR_DOOR then
			return true
		end
	end
	return false
end

local function watchDoors()
	each(MapTags.Door, function(part: BasePart)
		local middle = part.Position
		onAttribute(part, "IsOpen", function(isOpen)
			task.delay(SAME_MOMENT, function()
				-- The rear exit that opens by itself has a sound of its own.
				local isOwn = part:HasTag(MapTags.RearDoor) and Sounds.since("DoorOpens") < 1
				if isPlaying() and not (isOpen and isOwn) then
					Sounds.play(if isOpen then "DoorOpen" else "DoorShut", { at = middle })
				end
			end)
		end)
	end)
	each(MapTags.AutoDoor, function(part: BasePart)
		local middle = part.Position
		onAttribute(part, "IsOpen", function(isOpen)
			Sounds.play(if isOpen then "SlideOpen" else "SlideShut", { at = middle })
			if isOpen and SharedState.get("Power") and isCustomerNear(middle) then
				Sounds.play("DoorChime", { at = middle })
			end
		end)
	end)
end

---------------------------------------------------------------- work

local function watchShelves()
	each(MapTags.Shelf, function(part: BasePart)
		onAttribute(part, "Stock", function(count, before)
			if not isPlaying() or not count or not before then
				return
			end
			if count > before then
				Sounds.play("Stock", { at = part.Position })
			elseif count == before - 1 then -- more at once is not a customer: see Events/MissingStock
				Sounds.play("Take", { at = part.Position })
			end
		end)
	end)
end

local function watchPumps()
	each(MapTags.FuelPump, function(part: BasePart)
		local flow = Sounds.from("PumpFlow", part)
		onAttribute(part, "FuelPhase", function(phase, before)
			local isFlowing = phase == "Fueling"
			flow:set(if isFlowing then 1 else 0)
			if isFlowing or before == "Fueling" then
				Sounds.play("Nozzle", { at = part.Position })
			end
		end)
	end)
end

-- What a customer puts on the counter.
local function watchGoods(model: Instance)
	onAttribute(model, "GoodsAt", function(at)
		local goods = model:GetAttribute("Goods")
		if not at or not goods then
			return
		end
		for i = 1, math.min(#string.split(goods, ","), MOST_ITEMS) do
			task.delay(HAND + (i - 1) * NEXT_ITEM, Sounds.play, "PutDown", { at = at })
		end
	end)
end

local function watchPlayer(player: Player)
	local function here(): Vector3?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return root and root.Position
	end
	local function play(name: string)
		local at = here()
		if at then
			Sounds.play(name, { at = at })
		end
	end
	onAttribute(player, "BoxCount", function(count, before)
		if not before then
			play("BoxUp")
		elseif not count then
			play("BoxDown")
		end
	end)
	onAttribute(player, "Tray", function(now, before)
		if #(now or "") > #(before or "") then
			play("Take")
		elseif before then
			play("PutDown")
		end
	end)
	onAttribute(player, "Linen", function(now)
		play(if now then "Take" else "PutDown")
	end)
	onAttribute(player, "Part", function(now)
		play(if now then "BoxUp" else "BoxDown")
	end)
	onAttribute(player, "Key", function()
		play("KeysJingle")
	end)
	onAttribute(player, "ActSerial", function()
		local name, at = ACTS[player:GetAttribute("Act")], player:GetAttribute("ActAt")
		if name and at then
			Sounds.play(name, { at = at })
		end
	end)
	onAttribute(player, "Hiding", function(spot)
		play(if spot then "HideIn" else "HideOut")
	end)
	onAttribute(player, "Downed", function(now, before)
		if now and not before then
			task.delay(FALL, play, "Fall")
		elseif before and not now and isPlaying() then
			play("HelpUp")
		end
	end)
end

---------------------------------------------------------------- power

-- The dark comes closer lamp by lamp, and each is heard. See Logic/PowerSweep.
local function lampsGoOut()
	local generator = CollectionService:GetTagged(MapTags.Generator)[1]
	if not generator then
		return
	end
	local lamps, farthest = {}, 1
	for _, part in CollectionService:GetTagged(MapTags.PowerLight) do
		local distance = (part.Position - generator.Position).Magnitude
		if distance < STATION then
			table.insert(lamps, { at = part.Position, distance = distance })
			farthest = math.max(farthest, distance)
		end
	end
	table.sort(lamps, function(a, b)
		return a.distance > b.distance
	end)
	for i = 1, math.min(LAMPS, #lamps) do
		local lamp = lamps[1 + math.floor((i - 1) * (#lamps - 1) / math.max(LAMPS - 1, 1))]
		task.delay(PowerSweep.diesAfter(lamp.distance / farthest), function()
			if not SharedState.get("Power") then
				Sounds.play("LampOff", { at = lamp.at })
			end
		end)
	end
end

---------------------------------------------------------------- what moves

local cars: { [Model]: { idle: any, roll: any, last: Vector3?, speed: number, stoppedAt: number } } = {}
local breaths: { [Model]: any } = {}
local cranks: { [BasePart]: any } = {}
local wrenches: { [BasePart]: any } = {} -- by where a broken car is worked on

local function ringPumpBell()
	Sounds.play("PumpBell")
	task.delay(SECOND_RING, Sounds.play, "PumpBell")
end

-- What makes the crew look up: the bell when a car comes, the horn when nobody does, and the engine before it goes.
-- The car without lights does none of that.
local function announce(model: Model)
	local lamp = model:FindFirstChild("Headlight")
	if not lamp or not lamp:FindFirstChildOfClass("SpotLight") then
		return
	end
	local function arrive()
		local startedAt, seconds = model:GetAttribute("LegStartedAt"), model:GetAttribute("LegDuration")
		local left = startedAt and seconds and startedAt + seconds * OVER_HOSE - workspace:GetServerTimeNow()
		if left and left > 0 then -- not for somebody who joins while it stands there
			task.delay(left, function()
				if model.Parent then
					ringPumpBell()
				end
			end)
		end
	end
	if model:GetAttribute("Leg") == "Arriving" then
		arrive()
	end
	local hasHonked = false
	model:GetAttributeChangedSignal("Patience"):Connect(function()
		local patience = model:GetAttribute("Patience")
		if not hasHonked and patience and patience <= HONKS_AT then
			hasHonked = true
			if not Sounds.has("Horn") then
				ringPumpBell()
			elseif model.PrimaryPart then
				Sounds.play("Horn", { at = model.PrimaryPart.Position })
			end
		end
	end)
	model:GetAttributeChangedSignal("IsStarting"):Connect(function()
		if model:GetAttribute("IsStarting") and model.PrimaryPart then
			Sounds.play("CarStart", { at = model.PrimaryPart.Position })
		end
	end)
end

local function addCar(model: Model)
	while not model.PrimaryPart do
		task.wait(0.1) -- it is still arriving
		if not model.Parent then
			return
		end
	end
	local part = model.PrimaryPart
	cars[model] = cars[model]
		or {
			idle = Sounds.from("CarIdle", part),
			roll = Sounds.from("CarRoll", part),
			last = nil,
			speed = 0,
			stoppedAt = -math.huge,
		}
	announce(model)
end

-- Somebody has their hands on this broken car.
local function isWorkedOn(part: BasePart): boolean
	for _, player in Players:GetPlayers() do
		local at = player:GetAttribute("DoingAt")
		if
			player:GetAttribute("Doing") == "Repair"
			and at
			and (at - part.Position).Magnitude < WORK_REACH
		then
			return true
		end
	end
	return false
end

local function step(dt: number)
	local now = os.clock()
	for model, car in cars do
		local position = model.PrimaryPart and model.PrimaryPart.Position
		if not position then
			continue
		end
		local speed = if car.last then (position - car.last).Magnitude / dt else 0
		car.last = position
		if speed < 300 then -- not put somewhere else
			car.speed += (speed - car.speed) * (1 - math.exp(-6 * dt))
		end
		local share = math.clamp(car.speed / CRUISE, 0, 1.3)
		if share > 0.03 then
			car.stoppedAt = now
		end
		local isRunning = now - car.stoppedAt < ENGINE_OFF
		car.idle:set(if isRunning then 0.55 + 0.35 * share else 0, 0.86 + 0.6 * share)
		car.roll:set(if share > 0.03 then math.min(share, 1) else 0, 0.8 + 0.3 * share)
	end

	local isCranking = false
	for _, player in Players:GetPlayers() do
		isCranking = isCranking or player:GetAttribute("Doing") == "Generator"
	end
	for _, crank in cranks do
		crank:set(if isCranking then 1 else 0)
	end
	for part, wrench in wrenches do
		wrench:set(if isWorkedOn(part) then 1 else 0)
	end
end

function WorldSoundController.start()
	if not Sounds.isReady() then
		return
	end
	watchDoors()
	watchShelves()
	watchPumps()
	each(RuntimeTags.Customer, watchGoods)
	each(MapTags.Generator, function(part: BasePart)
		cranks[part] = Sounds.from("Crank", part)
	end)
	each(RuntimeTags.Repair, function(part: BasePart)
		wrenches[part] = Sounds.from("Wrench", part)
	end, function(part)
		if wrenches[part] then
			wrenches[part]:destroy()
			wrenches[part] = nil
		end
	end)
	each(RuntimeTags.Vehicle, addCar, function(model)
		if cars[model] then
			cars[model].idle:destroy()
			cars[model].roll:destroy()
			cars[model] = nil
		end
	end)
	each(RuntimeTags.Attendant, function(model)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		if root and model:GetAttribute("Style") ~= "Freed" then -- then he is only a man going home
			breaths[model] = Sounds.from("Breath", root)
			breaths[model]:set(1)
		end
	end, function(model)
		if breaths[model] then
			breaths[model]:destroy()
			breaths[model] = nil
		end
	end)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	SharedState.changed("Power"):Connect(function()
		if not SharedState.get("Power") then
			lampsGoOut()
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return WorldSoundController
