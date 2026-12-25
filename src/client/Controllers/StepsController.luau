--[[
	Footsteps, for everybody: players, customers and the Attendant, each on the floor they really walk on.

	All customers sound the same, whoever they are. Whoever has no steps to see has none to hear either: that is
	one of the rules in the Handbook, and the ears must not know more or less than the eyes.

	The player's own steps are also what the camera moves with, so what they hear and see is one step.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EyeConfig = require(Shared.Config.EyeConfig)
local SoundConfig = require(Shared.Config.SoundConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Gait = require(Shared.Logic.Gait)
local StepBeat = require(Shared.Logic.StepBeat)
local Client = script.Parent.Parent
local Ear = require(Client.Audio.Ear)
local Sounds = require(Client.Audio.Sounds)
local OwnView = require(Client.OwnView)
local EyeController = require(script.Parent.EyeController)
local MotionController = require(script.Parent.MotionController)

local FULL_SPEED = 13 -- studs a second. Slower steps are softer
local SLOW_LEVEL = -6 -- dB, of the slowest steps
local PLAYER_STRIDE = 9 -- studs in two steps of an avatar, if its legs cannot be seen
local BELOW = 2.2 -- studs under the feet that still count as standing
local FALLS, LANDS = -18, -3 -- studs a second, up
local LANDING_LEVEL = 3 -- dB
local ROBLOX_STEPS = { Running = true, Landing = true } -- Roblox's own, which are not heard with ours

local StepsController = {}

type Track = { beat: any, last: Vector3?, speed: number, fall: number }

local tracks: { [any]: Track } = {}
local listeners: { () -> () } = {}
local creatureListeners: { (Model) -> () } = {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- The sound of the floor under a body, or nil if it is in the air.
local function floorUnder(root: BasePart, legs: number): string?
	ray.FilterDescendantsInstances = { root.Parent :: Instance }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -legs - BELOW, 0), ray)
	return if hit then SoundConfig.Floors[hit.Material.Name] or SoundConfig.OtherFloor else nil
end

local function trackOf(mover: any): Track
	local track = tracks[mover]
	if not track then
		track = { beat = StepBeat.new(), last = nil, speed = 0, fall = 0 }
		tracks[mover] = track
	end
	return track
end

-- Returns how far it has moved, and keeps its speed.
local function follow(track: Track, position: Vector3, dt: number): number
	local gap = if track.last then (position - track.last) * Vector3.new(1, 0, 1) else Vector3.zero
	track.last = position
	track.speed += (gap.Magnitude / dt - track.speed) * (1 - math.exp(-10 * dt))
	return gap.Magnitude
end

local function land(root: BasePart, legs: number, speed: number, isHeavy: boolean, more: number)
	local floor = floorUnder(root, legs)
	if isHeavy and floor then
		EyeController.kick("HeavyStep", root.Position, EyeConfig.StepReach)
	end
	if floor then
		Sounds.play(if isHeavy then "StepHeavy" else floor, {
			at = root.Position - Vector3.new(0, legs, 0),
			level = SLOW_LEVEL * (1 - math.clamp(speed / FULL_SPEED, 0, 1)) + more,
		})
	end
end

local function isInEarshot(root: BasePart): boolean
	return (root.Position - Ear.at().Position).Magnitude < SoundConfig.Sounds.StepHeavy.Far
end

local function step(dt: number)
	local walkers, persons = MotionController.movers()
	for model, walker in walkers do
		local body, figure = walker.body, walker.figure
		-- Ghosts have sounds of their own. See GhostController
		if not body or walker.isGhost or not isInEarshot(body.root) then
			continue
		end
		local track = trackOf(walker)
		local moved = follow(track, body.root.Position, dt)
		local stride = Gait.stride(figure.leg, math.max(track.speed, 1), figure.style.Stride)
		local isWalking = walker.mode == "Step"
		if track.beat:update(dt, if isWalking then moved else 0, stride, walker:stepPhase()) then
			if walker.isCreature then -- what is heard of them is in CreatureController
				for _, listener in creatureListeners do
					listener(model)
				end
				continue
			end
			-- Without his eyes he is only a man going home.
			local isHeavy = model:HasTag(RuntimeTags.Attendant) and model:FindFirstChild("Eyes") ~= nil
			land(body.root, -body.skeleton.ground, track.speed, isHeavy, 0)
		end
	end
	for player, person in persons do
		local body = person.body
		if not body or not body.root.Parent or not isInEarshot(body.root) then
			continue
		end
		local track = trackOf(person)
		local moved = follow(track, body.root.Position, dt)
		if player:GetAttribute("Downed") or player:GetAttribute("Hiding") then
			moved = 0
		end
		local isOwn = player == Players.LocalPlayer
		local pace = if isOwn then OwnView.pace else player:GetAttribute("Pace")
		local more = (if isOwn then SoundConfig.OwnSteps else 0) + (SoundConfig.PaceSteps[pace] or 0)
		local legs = -body.skeleton.ground
		if track.beat:update(dt, moved, PLAYER_STRIDE, nil, person.swing) then
			land(body.root, legs, track.speed, false, more)
			if isOwn then
				EyeController.step()
				for _, listener in listeners do
					listener()
				end
			end
		end
		local up = body.root.AssemblyLinearVelocity.Y
		if track.fall < FALLS and up > LANDS then
			land(body.root, legs, FULL_SPEED, false, more + LANDING_LEVEL)
		end
		track.fall = if up > LANDS then 0 else math.min(track.fall, up)
	end
	for mover in tracks do
		if mover.model and not walkers[mover.model] or mover.player and not persons[mover.player] then
			tracks[mover] = nil
		end
	end
end

-- Roblox plays one sound for walking on any floor. It stays, silently, so that nothing else of it breaks.
local function silence(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local function check(item: Instance)
		if ROBLOX_STEPS[item.Name] and (item:IsA("Sound") or item:IsA("AudioPlayer")) then
			local sound = item :: any
			sound.Volume = 0
			sound:GetPropertyChangedSignal("Volume"):Connect(function()
				if sound.Volume ~= 0 then
					sound.Volume = 0
				end
			end)
		end
	end
	root.ChildAdded:Connect(check)
	for _, item in root:GetChildren() do
		check(item)
	end
end

-- Calls back at each step of this player.
function StepsController.onOwnStep(listener: () -> ())
	table.insert(listeners, listener)
end

-- Calls back at each step of a creature that is near enough to be heard.
function StepsController.onCreatureStep(listener: (Model) -> ())
	table.insert(creatureListeners, listener)
end

function StepsController.start()
	RunService.RenderStepped:Connect(step)
	if not (Sounds.has("StepTile") and Sounds.has("StepStone")) then
		return -- Roblox's own are heard
	end
	local function join(player: Player)
		player.CharacterAdded:Connect(silence)
		if player.Character then
			task.spawn(silence, player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
end

return StepsController
