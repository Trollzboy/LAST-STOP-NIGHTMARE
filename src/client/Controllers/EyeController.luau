--[[
	The player's own eyes. The game is played in first person only: StarterPlayer.CameraMode locks it, so
	Roblox's own scripts turn the view with the mouse, a finger or a stick, as players know it.

	This is the one place that adds anything to that camera. Just before Roblox moves it again, everything that was
	added is taken off, so nothing adds up and the view never drifts away. While ViewPoint has the camera, this one
	does nothing. What the movements are is in Logic/EyeMotion, how large they are in Config/EyeConfig.
]]
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EyeConfig = require(Shared.Config.EyeConfig)
local MoveConfig = require(Shared.Config.MoveConfig)
local SoundConfig = require(Shared.Config.SoundConfig)
local EyeMotion = require(Shared.Logic.EyeMotion)
local Net = require(Shared.Net)
local Client = script.Parent.Parent
local OwnView = require(Client.OwnView)
local Settings = require(Client.Settings)
local ViewPoint = require(script.Parent.ViewPoint)

local CAMERA = Enum.RenderPriority.Camera.Value
local SAME = 1e-4
local JUMP = 0.9 -- studs in one frame: the body was laid down, helped up or put somewhere
local ELSEWHERE = 9 -- studs. Further than this it is another place, and there is nothing to glide over
local GLIDE_SECONDS = 0.45
local DOWN_TILT = 9 -- degrees, lying on the floor
local TOO_SMALL = 0.01 -- degrees of view
local ONLY_US = { Seen = true, Caught = true }

local EyeController = {}

local eyes = EyeMotion.new(EyeConfig, MoveConfig)
local shown: CFrame?, plain: CFrame? = nil, nil -- the camera as it is drawn, and as Roblox had put it
local lastAt: Vector3? = nil -- where the eyes belonged in the frame before
local lastRoot: BasePart? = nil
local gliding = nil :: { from: CFrame, isPlace: boolean, age: number, length: number }?
local tilt = 0
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function amount(): number
	return if GuiService.ReducedMotionEnabled then 0 else EyeConfig.Amounts[Settings.get("Motion")]
end

-- Takes off what was added, before Roblox reads where the camera looks.
local function before()
	local camera = workspace.CurrentCamera
	if shown and plain and camera and camera.CFrame:FuzzyEq(shown, SAME) then
		camera.CFrame = plain
	end
	shown, plain = nil, nil
end

--[[
	How far in front of the middle of the body the eyes may be: never so close to something solid that the picture
	would show the inside of it.
]]
local function room(middle: Vector3, look: Vector3, wanted: number, character: Model): number
	ray.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(middle, look * (math.max(wanted, 0) + EyeConfig.Clear), ray)
	if not hit then
		return wanted
	end
	local free = (hit.Position - middle).Magnitude - EyeConfig.Clear
	return math.max(math.min(wanted, free), -EyeConfig.MostBack)
end

local function after(dt: number)
	local camera, player = workspace.CurrentCamera, Players.LocalPlayer
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or not root
		or not humanoid
		or not character
	then
		OwnView.eye, lastAt = nil, nil
		return
	end
	local turned = camera.CFrame.Rotation
	local look = turned.LookVector
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local right = turned.RightVector
	local facing = CFrame.fromMatrix(Vector3.zero, Vector3.new(right.X, 0, right.Z).Unit, Vector3.yAxis)
	local isDown = player:GetAttribute("Downed") ~= nil
	local size = root.Size

	local offset, turn, wider = eyes:update(dt, {
		velocity = facing:VectorToObjectSpace(root.AssemblyLinearVelocity),
		isOnFloor = isDown or humanoid.FloorMaterial ~= Enum.Material.Air,
		pace = if isDown then "Walk" else OwnView.pace,
		pitch = pitch,
		chest = size.Z / 2,
		crouch = OwnView.effort.crouch * 0.7,
		bend = OwnView.effort.bend,
		winded = OwnView.winded,
		amount = amount(),
	})

	local height = EyeConfig.Eyes + (size.Y - 2) / 2
	local at: Vector3
	if isDown then
		at = root.CFrame * Vector3.new(0, height, 0)
	else
		local middle = root.Position + Vector3.new(0, height + offset.Y, 0)
		local ahead = room(middle, facing.LookVector, -offset.Z, character)
		at = middle + facing:VectorToWorldSpace(Vector3.new(offset.X, 0, -ahead))
		OwnView.eye = CFrame.new(offset.X, height + offset.Y, -ahead) * CFrame.Angles(pitch, 0, 0)
	end
	if isDown then
		OwnView.eye = nil
	end

	-- Laid down, helped up: the eyes get there, they do not jump.
	if lastAt and lastRoot == root then
		local moved = (at - lastAt).Magnitude
		if moved > ELSEWHERE then
			gliding = nil
		elseif moved > JUMP + root.AssemblyLinearVelocity.Magnitude * dt * 1.5 then
			gliding = {
				from = CFrame.new(EyeController.lastDrawn.Position - at),
				isPlace = false,
				age = 0,
				length = GLIDE_SECONDS,
			}
		end
	end
	lastAt, lastRoot = at, root

	tilt += ((if isDown then DOWN_TILT * amount() else 0) - tilt) * (1 - math.exp(-6 * dt))
	local result = CFrame.new(at)
		* turned
		* CFrame.fromOrientation(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z + tilt))
	if gliding then
		gliding.age += dt
		local t = math.min(gliding.age / gliding.length, 1)
		local left = 1 - t * t * (3 - 2 * t)
		if gliding.isPlace then
			result = result:Lerp(gliding.from, left)
		else
			result += gliding.from.Position * left
		end
		if t >= 1 then
			gliding = nil
		end
	end
	plain = camera.CFrame
	camera.CFrame = result
	shown = result
	EyeController.lastDrawn = result

	local view = EyeController.view() + wider
	if math.abs(camera.FieldOfView - view) > TOO_SMALL then
		camera.FieldOfView = view
	end
end

EyeController.lastDrawn = CFrame.identity

-- How much the camera may be moved for this player: 1 is as designed, 0 is not at all.
EyeController.amount = amount

-- The player's normal view, in degrees up and down.
function EyeController.view(): number
	return EyeConfig.Views[Settings.get("View")]
end

-- Comes back from somewhere else (ViewPoint) without a cut.
function EyeController.comeFrom(from: CFrame, seconds: number)
	gliding = { from = from, isPlace = true, age = 0, length = seconds }
	lastAt = nil
end

-- One of the own feet has come down.
function EyeController.step()
	OwnView.steps += 1
	eyes:step()
end

--[[
	A short reaction, one of EyeConfig.Kicks. With `at`, it gets weaker with the distance, and nothing is felt from
	beyond `reach`.
]]
function EyeController.kick(name: string, at: Vector3?, reach: number?)
	local kick = EyeConfig.Kicks[name]
	local strength = 1
	if at then
		strength = 1 - (at - EyeController.lastDrawn.Position).Magnitude / (reach or EyeConfig.ScareReach)
	end
	if kick and strength > 0 then
		eyes:kick(kick.Turn, kick.View, strength)
	end
end

local function onCue(name: string)
	if not EyeConfig.Kicks[name] then
		return
	end
	local player = Players.LocalPlayer
	if ONLY_US[name] and not (player:GetAttribute("Hunted") or player:GetAttribute("Downed")) then
		return
	end
	local spec = SoundConfig.Sounds[name]
	local source = spec and spec.Where and CollectionService:GetTagged(spec.Where)[1]
	EyeController.kick(name, source and source.Position)
end

function EyeController.start()
	ViewPoint.onReturn(EyeController.view, EyeController.comeFrom)
	RunService:BindToRenderStep("EyesOff", CAMERA - 1, before)
	RunService:BindToRenderStep("EyesOn", CAMERA + 1, after)
	Net.remote(Net.Names.Cue).OnClientEvent:Connect(onCue)
end

return EyeController
