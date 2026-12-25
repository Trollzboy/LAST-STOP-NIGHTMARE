--[[
	What a player hears and feels of the three creatures. The server says where they are and what they do
	(server/Entities/Creature); the body moves like everybody's (Motion/Walker), and the words are in HudController and
	DangerController. The lamps that sink near the Meter-Watcher are in LightsController, its own faint light is here.

	Every one of them is heard before it is seen, and by what is heard players can tell which it is and what it does:
	keys at each step and a lock being tried, a hum and a meter that ticks faster the nearer it is to its end, the tone
	of an open line and somebody who drags himself along.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local EyeConfig = require(Shared.Config.EyeConfig)
local GhostConfig = require(Shared.Config.GhostConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Sight = require(Client.Unease.Sight)
local EyeController = require(script.Parent.EyeController)
local MotionController = require(script.Parent.MotionController)
local StepsController = require(script.Parent.StepsController)

local LOOK_SECONDS = 0.15
local CHEST = Vector3.new(0, 2, 0) -- over the middle of its body
local RING_SECONDS = 5 -- from one ring of the payphone to the next
local HANDSET = Vector3.new(0, 1, 0)

--[[
	What is heard of each:
	  Loop   all the time
	  Steps  at its steps, by turns, and With at every one
	  Ticks  whenever its head has turned a bit further
	  Now    now and then: seconds between two
	  Doing  while it does this: seconds between two, at the beginning and in the end, and how long that takes
]]
local HEARD: { [string]: any } = {
	Keykeeper = {
		Steps = { "StepHeavy", "LegDrag" },
		With = "KeysJingle",
		Doing = { TryKey = { Sound = "LockTry", Every = { 2.1, 2.1 }, Over = 1 } },
	},
	MeterWatcher = {
		Loop = "CopperHum",
		Steps = { "BareStep" },
		Ticks = "GlassTick",
		Doing = {
			ReadMeter = {
				Sound = "MeterTick",
				Every = { 1.3, 0.24 },
				Over = CreatureConfig.Kinds.MeterWatcher.ReadSeconds,
			},
		},
	},
	PayphoneCarrier = {
		Loop = "PhoneLine",
		Steps = { "KnuckleDrag" },
		Now = { Sound = "PhoneStatic", Every = { 5, 11 } },
	},
}

local CreatureController = {}

type Creature = {
	model: Model,
	heard: any,
	root: BasePart?,
	loop: any,
	steps: number,
	ticks: number,
	nowAt: number,
	doing: string?,
	doingSince: number,
	doingAt: number,
	lookAt: number,
	isFound: boolean, -- this player has seen it from near by
}
local creatures: { [Instance]: Creature } = {}

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function speak(creature: Creature, now: number)
	local heard, model = creature.heard, creature.model
	local at = (creature.root :: BasePart).Position + CHEST
	if heard.Now and now >= creature.nowAt then
		creature.nowAt = now + between(heard.Now.Every)
		Sounds.play(heard.Now.Sound, { at = at })
	end
	if heard.Ticks then
		local walker = MotionController.movers()[model]
		local ticks = walker and walker.figure and walker.figure.ticks or 0
		if ticks > creature.ticks then
			Sounds.play(heard.Ticks, { at = at })
		end
		creature.ticks = ticks
	end

	local doing = model:GetAttribute("Doing")
	if doing ~= creature.doing then
		creature.doing, creature.doingSince, creature.doingAt = doing, now, now
	end
	local line = heard.Doing and heard.Doing[doing]
	if line and now >= creature.doingAt then
		local t = math.clamp((now - creature.doingSince) / line.Over, 0, 1)
		creature.doingAt = now + line.Every[1] + (line.Every[2] - line.Every[1]) * t
		Sounds.play(line.Sound, { at = model:GetAttribute("DoingAt") or at })
	end
end

-- Finding one near by: the view narrows for a moment. Once for each visit.
local function find(creature: Creature, now: number)
	if creature.isFound or now < creature.lookAt then
		return
	end
	creature.lookAt = now + LOOK_SECONDS
	local at = (creature.root :: BasePart).Position + CHEST
	if Sight.distance(at) < GhostConfig.Close.Studs and Sight.sees(at) then
		creature.isFound = true
		EyeController.kick("Ghost")
	end
end

local function onStep(model: Model)
	local creature = creatures[model]
	if not creature or not creature.root then
		return
	end
	local heard, at = creature.heard, creature.root.Position
	creature.steps += 1
	Sounds.play(heard.Steps[(creature.steps - 1) % #heard.Steps + 1], { at = at - CHEST })
	if heard.With then
		Sounds.play(heard.With, { at = at })
		EyeController.kick("HeavyStep", at, EyeConfig.StepReach)
	end
end

local function shine(model: Model, glow: any)
	local head = model:WaitForChild("Head", 10)
	if not head then
		return
	end
	local place = Instance.new("Attachment")
	place.Name = "Glow"
	place.Position = glow.At
	local light = Instance.new("PointLight")
	light.Color = glow.Color
	light.Range = glow.Range
	light.Brightness = 0
	light.Shadows = false
	light.Parent = place
	place.Parent = head
	TweenService:Create(light, TweenInfo.new(glow.Seconds), { Brightness = glow.Brightness }):Play()
end

---------------------------------------------------------------- coming and going

local function remove(model: Instance)
	local creature = creatures[model]
	if creature then
		creatures[model] = nil
		if creature.loop then
			creature.loop:destroy()
		end
	end
end

local function add(model: Instance)
	local heard = HEARD[model:GetAttribute("Style")]
	if not heard or not model:IsA("Model") or creatures[model] then
		return
	end
	local now = os.clock()
	local creature: Creature = {
		model = model,
		heard = heard,
		root = nil,
		loop = nil,
		steps = 0,
		ticks = 0,
		nowAt = now + (if heard.Now then between(heard.Now.Every) else 0),
		doing = nil,
		doingSince = now,
		doingAt = now,
		lookAt = 0,
		isFound = false,
	}
	creatures[model] = creature
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or not creatures[model] then
		remove(model)
		return
	end
	creature.root = root
	local glow = CreatureConfig.Kinds[model.Name].Glow
	if glow then
		task.spawn(shine, model, glow)
	end
	if heard.Loop then
		creature.loop = Sounds.from(heard.Loop, root)
		creature.loop:set(1)
	end
end

-- Rings for as long as the server says.
local function watchPhone(phone: BasePart)
	local rings: thread? = nil
	local function refresh()
		if rings then
			task.cancel(rings)
			rings = nil
		end
		if phone:GetAttribute("Rings") then
			rings = task.spawn(function()
				while true do
					Sounds.play("PhoneRings", { at = phone.Position + HANDSET })
					task.wait(RING_SECONDS)
				end
			end)
		end
	end
	phone:GetAttributeChangedSignal("Rings"):Connect(refresh)
	refresh()
end

function CreatureController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Creature):Connect(add)
	CollectionService:GetInstanceRemovedSignal(RuntimeTags.Creature):Connect(remove)
	for _, model in CollectionService:GetTagged(RuntimeTags.Creature) do
		task.spawn(add, model)
	end
	StepsController.onCreatureStep(onStep)
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		local isDown = Players.LocalPlayer:GetAttribute("Downed") ~= nil
		for _, creature in creatures do
			if creature.root then
				speak(creature, now)
				if not isDown then
					find(creature, now)
				end
			end
		end
	end)
	for _, phone in CollectionService:GetTagged(MapTags.Payphone) do
		watchPhone(phone :: BasePart)
	end
end

return CreatureController
