--[[
	The starter switch on the generator: a lever that goes along with the hand that turns it, falls to OFF when
	the power goes, and stays at RUN when it comes back. Only for looks, and only on this device.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Handles = require(Shared.Logic.Handles)
local Spring = require(Shared.Logic.Spring)
local SharedState = require(Shared.SharedState)

local OFF, RUN = math.rad(48), math.rad(-48) -- how far the lever is turned
local TRY = math.rad(26) -- while it is being started it jerks towards RUN
local TRY_SECONDS = 0.62 -- as the hand does: MotionConfig.Poses.Generator
local SPEED = 16
local STILL = 0.001

local MachineController = {}

type Lever = { base: CFrame, parts: { [BasePart]: CFrame }, angle: number, speed: number }
local levers: { [BasePart]: Lever } = {}

local function piece(parent: BasePart, size: Vector3, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = "Switch"
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function put(lever: Lever)
	for part, offset in lever.parts do
		part.CFrame = lever.base * CFrame.Angles(0, 0, lever.angle) * offset
	end
end

local function add(generator: BasePart)
	if levers[generator] then
		return
	end
	local front = generator.CFrame * Vector3.new(0, 0, generator.Size.Z)
	local at = Handles.localOf(generator.Size, "Generator", generator.CFrame:PointToObjectSpace(front))
	local lever: Lever = {
		base = generator.CFrame * CFrame.new(at.X, at.Y, math.max(at.Z, generator.Size.Z / 2)),
		parts = {},
		angle = if SharedState.get("Power") == false then OFF else RUN,
		speed = 0,
	}
	lever.parts[piece(generator, Vector3.new(0.3, 0.3, 0.08), Color3.fromRGB(34, 34, 36))] =
		CFrame.new(0, 0, 0.04)
	lever.parts[piece(generator, Vector3.new(0.09, 0.42, 0.09), Color3.fromRGB(150, 150, 146))] =
		CFrame.new(0, 0.2, 0.13)
	lever.parts[piece(generator, Vector3.new(0.17, 0.17, 0.17), Color3.fromRGB(168, 40, 30))] =
		CFrame.new(0, 0.42, 0.14)
	levers[generator] = lever
	put(lever)
end

local function step(dt: number)
	local isOn = SharedState.get("Power") ~= false
	local isTrying = false
	if not isOn then
		for _, player in Players:GetPlayers() do
			isTrying = isTrying or player:GetAttribute("Doing") == "Generator"
		end
	end
	local goal = if isOn then RUN else OFF
	if isTrying then
		goal -= TRY * (0.5 - 0.5 * math.cos(2 * math.pi * os.clock() / TRY_SECONDS))
	end
	for _, lever in levers do
		if math.abs(goal - lever.angle) > STILL or math.abs(lever.speed) > STILL then
			lever.angle, lever.speed = Spring.step(lever.angle, lever.speed, goal, SPEED, math.min(dt, 0.1))
			put(lever)
		end
	end
end

function MachineController.start()
	CollectionService:GetInstanceAddedSignal(MapTags.Generator):Connect(add)
	CollectionService:GetInstanceRemovedSignal(MapTags.Generator):Connect(function(part)
		local lever = levers[part]
		levers[part] = nil
		if lever then
			for own in lever.parts do
				own:Destroy()
			end
		end
	end)
	for _, part in CollectionService:GetTagged(MapTags.Generator) do
		add(part)
	end
	RunService.RenderStepped:Connect(step)
end

return MachineController
