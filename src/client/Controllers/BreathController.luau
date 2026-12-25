--[[
	The crew's breath in the cold air outside. Only of players: that customers have none would look like a rule,
	and there is none about it (see AnomalyConfig).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local Rooms = require(Shared.Logic.Rooms)
local Place = require(script.Parent.Parent.Place)
local EffectsController = require(script.Parent.EffectsController)

local MOUTH = Vector3.new(0, -0.45, -0.75) -- from the middle of the head
local LOOK_SECONDS = 0.2
local RUNS = 15 -- studs a second

local BreathController = {}

local waits: { [Player]: number } = {}

local function mouthOf(head: BasePart): ParticleEmitter
	local mount = head:FindFirstChild("Mouth")
	if not mount then
		mount = Instance.new("Attachment")
		mount.Name = "Mouth"
		mount.Position = MOUTH
		mount.Parent = head
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Breath"
		emitter.Enabled = false
		for property, value in EffectConfig.Emitters.Breath do
			(emitter :: any)[property] = value
		end
		emitter.Parent = mount
	end
	return mount:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
end

local function breathe(player: Player, seconds: number)
	local config = EffectConfig.Breath
	waits[player] = (waits[player] or math.random() * config.Every[2]) - seconds
	if waits[player] > 0 then
		return
	end
	waits[player] = config.Every[1] + (config.Every[2] - config.Every[1]) * math.random()
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not head or not root or player:GetAttribute("Hiding") then
		return
	end
	if (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > RUNS then
		waits[player] = config.Running
	end
	local isNear = (head.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < config.Near
	if isNear and Rooms.of(Place.of(head.Position)) == "Outside" then
		mouthOf(head):Emit(config.Puffs)
	end
end

function BreathController.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		waits[player] = nil
	end)
	local since = 0
	RunService.RenderStepped:Connect(function(seconds: number)
		since += seconds
		if since < LOOK_SECONDS then
			return
		end
		if EffectsController.isMoving() then
			for _, player in Players:GetPlayers() do
				breathe(player, since)
			end
		end
		since = 0
	end)
end

return BreathController
