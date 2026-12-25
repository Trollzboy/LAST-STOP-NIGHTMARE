--[[
	The three ghosts as one player meets them: fading, vapour, sounds, and what being near one feels like. The server
	says where they are and what they do (server/Services/GhostService); the body moves like everybody's (Motion/Walker).

	A ghost never moves while it is looked at. The server stops it as soon as it knows, but that takes a moment, so on
	this screen it stays where it was drawn for as long as it is in view.

	Nothing here tells anything that is not also seen: a ghost is only ever somebody who stands there.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local GhostConfig = require(Shared.Config.GhostConfig)
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Sight = require(Client.Unease.Sight)
local EffectsController = require(script.Parent.EffectsController)
local EyeController = require(script.Parent.EyeController)
local MotionController = require(script.Parent.MotionController)
local StepsController = require(script.Parent.StepsController)

local LOOK_SECONDS = 0.1 -- between two looks at whether it can be seen
local CHEST = Vector3.new(0, 3.4, 0)
local BEHIND = 95 -- degrees from the middle of the view
local PUFFS = { Mist = 7, Hiss = 6, Back = 3 }
local HEART_LEVEL = -7 -- dB
local BEDSPRINGS = 1.9 -- seconds after the knock

local GhostController = {}

--[[
	What is heard of each, and when:
	  Loop   all the time, and Lit when a light falls on it. Now: now and then
	  Every  seconds between two
	  When   "Unwatched": it stops when this player looks. "Walking": while it moves. "Behind": right behind the player
	         it follows. Without it: always
]]
local HEARD: { [string]: { Loop: string?, Lit: string?, Now: { any } } } = {
	LateCheckout = {
		Loop = "GhostHum",
		Lit = "CoatHiss",
		Now = {
			{ Sound = "CoatDrag", Every = { 1.5, 2.1 }, When = "Walking" },
			{ Sound = "CaseLatch", Every = { 7, 14 }, When = "Unwatched" },
		},
	},
	Vacancy = {
		Now = {
			{ Sound = "Bedspring", Every = { 8, 14 }, When = "Unwatched" },
			{ Sound = "NearBreath", Every = { 10, 14 }, When = "Behind" },
		},
	},
	BayThree = {
		Now = {
			{ Sound = "WrenchTap", Every = { 1.02, 1.1 }, When = "Unwatched" },
			{ Sound = "Wheeze", Every = { 4, 7 } },
			{ Sound = "Hydraulic", Every = { 9, 14 }, When = "Unwatched" },
		},
	},
}
-- What drifts off each: the emitter in EffectConfig, and the limbs it comes from with a place on them
local DRIFTS: { [string]: { any } } = {
	LateCheckout = {
		{ "Upward", "LeftLowerArm", Vector3.new(0, -0.55, 0) },
		{ "Upward", "RightLowerArm", Vector3.new(0, -0.55, 0) },
	},
	BayThree = { { "Vapour", "UpperTorso", Vector3.new(0, 0.6, 0.1) } },
}

type Ghost = {
	model: Model,
	name: string,
	kind: any,
	root: BasePart?,
	lift: number, -- from the feet to the middle of the root
	drawn: CFrame, -- where this player sees its feet
	fade: number, -- 0 is all there, 1 is gone
	shown: number,
	outfit: Instance?,
	isWatched: boolean,
	lookAt: number,
	wasLit: boolean,
	hasLeft: boolean,
	isFound: boolean, -- this player has seen it from near by
	nextAt: { number },
	loop: any,
	emitters: { ParticleEmitter },
}
local ghosts: { [Instance]: Ghost } = {}

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function emitterOf(kind: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = kind
	emitter.Enabled = false
	for property, value in EffectConfig.Emitters[kind] do
		(emitter :: any)[property] = value
	end
	emitter.Parent = parent
	return emitter
end

local function puff(ghost: Ghost, count: number)
	if EffectsController.isMoving() and ghost.root then
		emitterOf("Closing", ghost.root):Emit(count)
	end
end

---------------------------------------------------------------- what it looks like

-- How much of it can be seen. The plain limbs stay hidden once the detailed body hangs on them.
local function draw(ghost: Ghost)
	local outfit = ghost.model:FindFirstChild("Outfit")
	if ghost.shown == ghost.fade and ghost.outfit == outfit then
		return
	end
	ghost.shown, ghost.outfit = ghost.fade, outfit
	for _, part in ghost.model:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if outfit then 1 else ghost.fade
		end
	end
	if outfit then
		for _, part in outfit:GetChildren() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = ghost.fade
			end
		end
	end
	for _, emitter in ghost.emitters do
		emitter.Enabled = ghost.fade < 0.5 and EffectsController.isMoving()
	end
end

-- Finding one near by: the view narrows for a moment, and the heart is heard. Once for each visit.
local function find(ghost: Ghost)
	ghost.isFound = true
	EyeController.kick("Ghost")
	for _, wait in GhostConfig.Close.Heart do
		task.delay(wait, Sounds.play, "Heartbeat", { level = HEART_LEVEL })
	end
end

-- Whether any of it could be on this screen. A post in front of its middle does not hide it.
local function isInView(feet: Vector3): boolean
	local aside = Sight.eye() - feet
	aside = Vector3.new(-aside.Z, 0, aside.X)
	aside = if aside.Magnitude > 0.01 then aside.Unit * GhostConfig.HalfWidth else aside
	for _, height in GhostConfig.Heights do
		local at = feet + Vector3.new(0, height, 0)
		if Sight.sees(at) or Sight.sees(at + aside) or Sight.sees(at - aside) then
			return true
		end
	end
	return false
end

local function place(ghost: Ghost, now: number, dt: number)
	local model, root = ghost.model, ghost.root :: BasePart
	local at = model:GetAttribute("At") :: CFrame
	local leaves = model:GetAttribute("Leaves")
	if leaves == "Back" then
		local since = math.min(workspace:GetServerTimeNow() - model:GetAttribute("LeavesAt"), 5)
		if since > 0 then
			ghost.drawn += model:GetAttribute("LeavesTo") * (GhostConfig.BackSpeed * dt)
		end
	elseif not leaves then
		local isHeld = ghost.isWatched
			and ghost.fade < 1
			and (at.Position - ghost.drawn.Position).Magnitude < GhostConfig.Hold
		if not isHeld then
			ghost.drawn = at
		end
	end
	root.CFrame = ghost.drawn * CFrame.new(0, ghost.lift, 0)
	if now >= ghost.lookAt then
		ghost.lookAt = now + LOOK_SECONDS
		ghost.isWatched = isInView(ghost.drawn.Position)
	end

	local seconds = if leaves then -GhostConfig.Fades[leaves] else GhostConfig.Appears
	ghost.fade = math.clamp(ghost.fade - dt / seconds, 0, 1)
	if leaves and not ghost.hasLeft then
		ghost.hasLeft = true
		local distance = Sight.distance(ghost.drawn.Position + CHEST)
		if PUFFS[leaves] then
			puff(ghost, PUFFS[leaves])
		end
		if leaves == "Mist" or leaves == "Hiss" then
			Sounds.play(
				if leaves == "Hiss" then "Hydraulic" else "GhostGone",
				{ at = ghost.drawn.Position + CHEST }
			)
			if distance < GhostConfig.Close.Studs and not ghost.isFound then
				find(ghost)
			end
		end
	end
	draw(ghost)
end

---------------------------------------------------------------- what is heard of it

local function follows(ghost: Ghost): boolean
	return ghost.model:GetAttribute("Follows") == Players.LocalPlayer.UserId
end

local function isTime(ghost: Ghost, when: string?): boolean
	if when == "Unwatched" then
		return not ghost.isWatched
	elseif when == "Walking" then
		return ghost.model:GetAttribute("Moving") == true
	elseif when == "Behind" then
		return follows(ghost)
			and not ghost.isWatched
			and Sight.angle(ghost.drawn.Position + CHEST) > BEHIND
			and Sight.distance(ghost.drawn.Position) < GhostConfig.Close.Studs
	end
	return true
end

local function speak(ghost: Ghost, now: number)
	local heard, at = HEARD[ghost.name], ghost.drawn.Position + CHEST
	if ghost.loop then
		ghost.loop:set(1 - ghost.fade)
	end
	if ghost.model:GetAttribute("Leaves") then
		return
	end
	for i, line in ipairs(heard.Now) do
		if now >= ghost.nextAt[i] then
			ghost.nextAt[i] = now + between(line.Every)
			if isTime(ghost, line.When) then
				-- Her breath is at the ear and not where she stands.
				Sounds.play(line.Sound, if line.When == "Behind" then nil else { at = at })
			end
		end
	end
	local isLit = ghost.model:GetAttribute("Lit") == true
	if isLit and not ghost.wasLit and heard.Lit then
		Sounds.play(heard.Lit, { at = at })
	end
	ghost.wasLit = isLit
end

-- A bare foot, a moment after each step of whoever she follows.
local function onOwnStep()
	task.delay(GhostConfig.StepDelay, function()
		for _, ghost in ghosts do
			if
				ghost.name == "Vacancy"
				and follows(ghost)
				and not ghost.isWatched
				and not ghost.model:GetAttribute("Leaves")
			then
				Sounds.play("BareStep", { at = ghost.drawn.Position })
			end
		end
	end)
end

---------------------------------------------------------------- coming and going

local function remove(model: Instance)
	local ghost = ghosts[model]
	if ghost then
		ghosts[model] = nil
		if ghost.loop then
			ghost.loop:destroy()
		end
	end
end

local function add(model: Instance)
	local name = model:GetAttribute("Style")
	local kind = GhostConfig.Kinds[name]
	if not kind or not model:IsA("Model") or ghosts[model] then
		return
	end
	local now = os.clock()
	local ghost: Ghost = {
		model = model,
		name = name,
		kind = kind,
		root = nil,
		lift = 0,
		drawn = model:GetAttribute("At") :: CFrame,
		fade = 1,
		shown = -1,
		outfit = nil,
		isWatched = false,
		lookAt = 0,
		wasLit = false,
		hasLeft = false,
		isFound = false,
		nextAt = {},
		loop = nil,
		emitters = {},
	}
	for i, line in ipairs(HEARD[name].Now) do
		ghost.nextAt[i] = now + between(line.Every)
	end
	ghosts[model] = ghost
	draw(ghost) -- before anything of it is on the screen
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local chest = model:WaitForChild("UpperTorso", 10) :: BasePart?
	if not root or not humanoid or not chest or not ghosts[model] then
		remove(model)
		return
	end
	ghost.lift = humanoid.HipHeight + root.Size.Y / 2
	ghost.root = root
	if HEARD[name].Loop then
		ghost.loop = Sounds.from(HEARD[name].Loop, chest)
	end
	for _, drift in DRIFTS[name] or {} do
		local limb = model:WaitForChild(drift[2], 10)
		if limb then
			local mount = Instance.new("Attachment")
			mount.Name = "Drift"
			mount.Position = drift[3]
			mount.Parent = limb
			table.insert(ghost.emitters, emitterOf(drift[1], mount))
		end
	end
	ghost.shown = -1
end

local function step(dt: number)
	local now = os.clock()
	local walkers = MotionController.movers()
	for model, ghost in ghosts do
		if not ghost.root then
			draw(ghost)
			continue
		end
		place(ghost, now, dt)
		speak(ghost, now)
		local walker = walkers[model :: Model]
		if walker then
			walker.isFrozen = ghost.isWatched and ghost.name == "BayThree"
				or ghost.model:GetAttribute("Lit") == true
		end
		if
			ghost.isWatched
			and not ghost.isFound
			and ghost.fade < 0.4
			and Sight.distance(ghost.drawn.Position + CHEST) < GhostConfig.Close.Studs
		then
			find(ghost)
		end
	end
end

-- Whether one of them is there now, as far as this player's device knows.
function GhostController.isAnyThere(): boolean
	return next(ghosts) ~= nil
end

function GhostController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Ghost):Connect(add)
	CollectionService:GetInstanceRemovedSignal(RuntimeTags.Ghost):Connect(remove)
	for _, model in CollectionService:GetTagged(RuntimeTags.Ghost) do
		task.spawn(add, model)
	end
	StepsController.onOwnStep(onOwnStep)
	RunService.PreSimulation:Connect(step)

	-- Room 14: a knock, and somebody sits up.
	for _, door in CollectionService:GetTagged(MapTags.Interactable) do
		if door:GetAttribute("Kind") == "Room14" then
			door:GetAttributeChangedSignal("KnockedAt"):Connect(function()
				Sounds.play("Knock", { at = door.Position })
				task.delay(BEDSPRINGS, Sounds.play, "Bedspring", { at = door.Position })
			end)
		end
	end
end

return GhostController
