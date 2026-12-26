--[[
	The flashlights of the whole crew: F, up on the directional pad, or the button beside the jump button.

	The own one is in the left hand, so the right one stays free for doors and buttons. It follows the eyes a
	little late, like a real hand, and points at what the player looks at. When both hands are needed it is clipped
	to the chest and stays on. Others point where their owner faces.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local FlashlightConfig = require(Shared.Config.FlashlightConfig)
local LookConfig = require(Shared.Config.LookConfig)
local Net = require(Shared.Net)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Torch = require(Client.Motion.Torch)
local OwnView = require(Client.OwnView)
local Place = require(Client.Place)
local Settings = require(Client.Settings)
local Weather = require(Client.Weather)
local Focus = require(Client.UI.Focus)
local EyeController = require(script.Parent.EyeController)
local LightsController = require(script.Parent.LightsController)
local MotionController = require(script.Parent.MotionController)

local AFTER = Enum.RenderPriority.Camera.Value + 2 -- when the eyes are where they will be drawn
local FULL = 1 -- the choice of Effects in SettingConfig
local ANSWER_SECONDS = 1 -- how long the server may take to say the same
local DROOP = math.rad(-7) -- others point a little at the ground
local FAR = 60 -- studs. For what the player looks at

local FlashlightController = {}

local torches: { [Player]: any } = {}
local aim = CFrame.identity
local clipped = 0 -- 0 in the hand, 1 on the chest
local share = 1
local pressedAt = -math.huge
local listeners: { () -> () } = {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function tell()
	for _, listener in listeners do
		listener()
	end
end

local function set(isOn: boolean)
	if OwnView.isLit ~= isOn then
		OwnView.isLit = isOn
		tell()
	end
end

local function limb(player: Player, name: string): BasePart?
	return player.Character and player.Character:FindFirstChild(name) :: BasePart?
end

-- Where the left hand is, and from there to the flashlight in it.
local function handOf(player: Player): (Vector3?, CFrame)
	local hand, arm = limb(player, "LeftHand"), limb(player, "LeftLowerArm")
	local grip = FlashlightConfig.Grip
	local thick = if arm then math.min(arm.Size.X, arm.Size.Z) / 2 else 0.25
	return hand and hand.Position, CFrame.new(grip.X, grip.Y * thick, grip.Z)
end

--[[
	The closed hand around it, while the hand has nothing else to do. The avatar's own hand is not drawn meanwhile:
	OwnBodyController sees to that for the player's own, because it writes that in every frame.
]]
local function hold(player: Player, torch: any?, isBusy: boolean)
	local hand = limb(player, "LeftHand")
	local isHeld = torch ~= nil and torch:hold(if isBusy then nil else hand, limb(player, "LeftLowerArm"))
	if player == Players.LocalPlayer then
		OwnView.hasFist = isHeld
	elseif hand then
		local hidden = if isHeld then 1 else 0
		if hand.LocalTransparencyModifier ~= hidden then
			hand.LocalTransparencyModifier = hidden
		end
	end
end

-- A beam from `from` to `to`, upright.
local function point(from: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(from, to)
end

local function ownBeam(dt: number, person: any): CFrame?
	local player = Players.LocalPlayer
	local eye, root = OwnView.eye, player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not eye or not root then
		return nil
	end
	local eyes = EyeController.lastDrawn
	-- The hand follows the eyes, and is never far behind.
	aim = aim:Lerp(eyes.Rotation, 1 - math.exp(-FlashlightConfig.Follow * dt))
	local behind = math.acos(math.clamp(aim.LookVector:Dot(eyes.LookVector), -1, 1))
	if behind > FlashlightConfig.MostBehind then
		aim = eyes.Rotation:Lerp(aim, FlashlightConfig.MostBehind / behind)
	end
	ray.FilterDescendantsInstances = { player.Character }
	local hit = workspace:Raycast(eyes.Position, eyes.LookVector * FAR, ray)
	local far = if hit then (hit.Position - eyes.Position).Magnitude else FAR
	local wanted = math.clamp(far / FlashlightConfig.Near, FlashlightConfig.Dimmest, 1)
	share += (wanted - share) * (1 - math.exp(-6 * dt))
	local meets = math.clamp(far, FlashlightConfig.Meets.Min, FlashlightConfig.Meets.Max)

	clipped += ((if person:isLeftBusy() then 1 else 0) - clipped) * (1 - math.exp(-10 * dt))
	local flat = CFrame.lookAlong(eyes.Position, root.CFrame.LookVector)
	local chest = flat * FlashlightConfig.Clip
	local palm, grip = handOf(player)
	local hand = palm or chest
	local target = eyes.Position + aim.LookVector * meets
	local held = (point(hand, target) * grip).Position
	return point(held:Lerp(chest, clipped), target)
end

local function beamOf(player: Player): CFrame?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local facing = root.CFrame.Rotation * CFrame.Angles(DROOP, 0, 0)
	local palm, grip = handOf(player)
	return CFrame.new(palm or root.CFrame * Vector3.new(-1, 0, -0.6)) * facing * grip
end

local function isOn(player: Player): boolean
	if player == Players.LocalPlayer then
		return OwnView.isLit
	end
	return player:GetAttribute("Flashlight") == true
end

-- How see-through the light in the air is, here and now.
local function airClear(): number
	local shaft, weather = FlashlightConfig.Shaft, Weather.now()
	local place = Place.main()
	if LookConfig.Indoors[place] then
		return shaft.Indoors
	end
	return shaft.Clear
		+ (shaft.Thick - shaft.Clear) * math.clamp(weather.Fog * 0.9 + weather.Rain * 0.7, 0, 1)
end

local function step(dt: number)
	local localPlayer = Players.LocalPlayer
	-- When the server has had time to answer and says something else, it is right.
	if os.clock() - pressedAt > ANSWER_SECONDS then
		set(localPlayer:GetAttribute("Flashlight") == true)
	end
	if localPlayer:GetAttribute("Downed") or localPlayer:GetAttribute("Hiding") then
		set(false)
	end
	local _, persons = MotionController.movers()
	local eyes = EyeController.lastDrawn.Position
	local hasShadows = Settings.get("Effects") == FULL
	local clear = airClear()
	for _, player in Players:GetPlayers() do
		local torch = torches[player]
		if not torch and not isOn(player) then
			continue
		end
		local isOwn = player == localPlayer
		if not torch then
			torch = Torch.new(isOwn)
			torches[player] = torch
			if isOwn then
				aim = EyeController.lastDrawn.Rotation
			end
		end
		local beam = (isOwn and persons[player] and ownBeam(dt, persons[player])) or beamOf(player)
		local isLit = torch:glow(isOn(player) and beam ~= nil, dt)
		if not isLit or not beam then
			hold(player, nil, true)
			torch:destroy()
			torches[player] = nil
			continue
		end
		local far = if isOwn then 0 else (beam.Position - eyes).Magnitude
		local most = if isOwn then share elseif far < FlashlightConfig.Far then 1 else 0
		torch:shine(clear, most)
		torch:show(beam, most, isOwn and hasShadows, far > FlashlightConfig.Far / 4)
		local isBusy = persons[player] ~= nil and persons[player]:isLeftBusy()
		hold(player, torch, isBusy or far > FlashlightConfig.FistFar)
	end
	LightsController.reserve(if torches[localPlayer] and hasShadows then 1 else 0)
end

function FlashlightController.isOn(): boolean
	return OwnView.isLit
end

function FlashlightController.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function FlashlightController.switch()
	local player = Players.LocalPlayer
	local character = player.Character
	if
		os.clock() - pressedAt < FlashlightConfig.Again
		or not character
		or player:GetAttribute("Downed")
		or player:GetAttribute("Hiding")
		or Focus.has("Menu")
		or Focus.has("Cameras")
	then
		return
	end
	pressedAt = os.clock()
	set(not OwnView.isLit)
	Net.remote(Net.Names.Flashlight):FireServer(OwnView.isLit)
	Sounds.play(if OwnView.isLit then "TorchOn" else "TorchOff")
end

function FlashlightController.start()
	UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
		if not isUsed and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.DPadUp) then
			FlashlightController.switch()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if torches[player] then
			torches[player]:destroy()
			torches[player] = nil
		end
	end)
	RunService:BindToRenderStep("Flashlights", AFTER, step)
end

return FlashlightController
