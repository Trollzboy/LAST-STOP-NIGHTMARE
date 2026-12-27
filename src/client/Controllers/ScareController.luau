--[[
	The jumpscare. The server says who caught this player (CaughtBy), and for a moment they see that face and nothing
	else; then the dark goes away and they lie on the floor, as without it. It changes nothing in the game: the
	time they are down runs meanwhile, and nobody else sees anything of it.

	It happens in a small dark room high over the map, with a copy of whoever it was. All numbers are in ScareConfig.
	Players switch it off with the option "Jumpscares". With less camera motion the face does not come rushing: it is
	there, still, and then it is not.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local ScareConfig = require(Shared.Config.ScareConfig)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Double = require(Client.Motion.Double)
local Settings = require(Client.Settings)
local Blank = require(Client.UI.Blank)
local Create = require(Client.UI.Create)
local Focus = require(Client.UI.Focus)
local Theme = require(Client.UI.Theme)
local EyeController = require(script.Parent.EyeController)
local ViewPoint = require(script.Parent.ViewPoint)

local ON = 1 -- the choice in SettingConfig
local EYES = CFrame.new(0, 1600, 0) -- over the rain, and far from every light
local ROOM = 16 -- studs, inside
local WALL = 1
local FACING = CFrame.Angles(0, math.pi, 0) -- towards the eyes
local SETTLE = 3 -- frames in which the body takes its pose before it is seen

local ScareController = {}

type Scare = { folder: Folder, double: any, kind: any, age: number, frames: number, amount: number }

local scare: Scare? = nil
local dark: Frame
local gui: ScreenGui
local fading, whole = 0, 1 -- seconds of the dark that are left, and of all of it

local function newPart(size: Vector3, at: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Color = Color3.new(0, 0, 0)
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = EYES * CFrame.new(at)
	part.Parent = parent
	return part
end

local function buildRoom(parent: Instance, share: number)
	local out = (ROOM + WALL) / 2
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local size = Vector3.one * (ROOM + 2 * WALL) - axis * (ROOM + WALL)
		newPart(size, axis * out, parent)
		newPart(size, -axis * out, parent)
	end
	local lamp = ScareConfig.Lamp
	local bulb = newPart(Vector3.one * 0.1, lamp.At, parent)
	bulb.Name = "Lamp"
	bulb.Transparency = 1
	bulb.CFrame = CFrame.lookAt(bulb.Position, EYES * Vector3.new(0, 0, -ScareConfig.Nearest))
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle, light.Range, light.Brightness = lamp.Angle, lamp.Range, lamp.Brightness * share
	light.Color = lamp.Color
	light.Shadows = false
	light.Parent = bulb
end

-- The body of whoever it was: the nearest one with this Style.
local function find(style: string): Model?
	local character = Players.LocalPlayer.Character
	local here = if character then character:GetPivot().Position else Vector3.zero
	local nearest, best = nil, math.huge
	for _, tag in { RuntimeTags.Creature, RuntimeTags.Attendant } do
		for _, model in CollectionService:GetTagged(tag) do
			local distance = (model:GetPivot().Position - here).Magnitude
			if model:GetAttribute("Style") == style and distance < best then
				nearest, best = model, distance
			end
		end
	end
	return nearest
end

-- How far away the face is, `age` seconds after it was first seen.
local function distanceAt(age: number, amount: number): number
	local config = ScareConfig
	if amount == 0 then
		return config.Nearest
	end
	local rush = math.clamp(age / config.Rush, 0, 1)
	local near = config.Nearest
		+ (config.Near - config.Nearest) * (1 - math.clamp(age / config.Seconds, 0, 1))
	return near + (config.From - near) * (1 - rush) ^ 3
end

-- The dark after a face, which goes away by itself. Also for the jumpscares of HauntController.
function ScareController.dim(seconds: number)
	fading, whole = seconds, seconds
	dark.BackgroundTransparency = 0
	gui.Enabled = seconds > 0
end

local function finish(isCutShort: boolean?)
	local this = scare
	if not this then
		return
	end
	scare = nil
	if this.frames > SETTLE then
		ViewPoint.over(nil)
		Blank.set(false)
		Focus.set("Scare", false)
		ScareController.dim(if isCutShort then 0 else ScareConfig.Fade)
	end
	this.double:destroy()
	this.folder:Destroy()
end

local function begin(style: string)
	local kind, original = ScareConfig.Kinds[style], find(style)
	if not kind or not original or scare then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Scare"
	local double = Double.new(original, folder)
	if not double then
		return
	end
	buildRoom(folder, kind.Light)
	folder.Parent = workspace
	double:act(ScareConfig.Pose, EYES.Position)
	double.root.CFrame = EYES * CFrame.new(0, 0, -ScareConfig.From) * FACING
	scare = {
		folder = folder,
		double = double,
		kind = kind,
		age = 0,
		frames = 0,
		amount = EyeController.amount(),
	}
end

-- The first moment that it is seen.
local function show(this: Scare)
	Focus.set("Scare", true)
	Blank.set(true)
	ViewPoint.over(EYES, ScareConfig.View)
	Sounds.play(ScareConfig.Sound, { speed = this.kind.Voice })
end

local function move(dt: number)
	local this = scare
	if not this then
		return
	end
	this.frames += 1
	if this.frames == SETTLE + 1 then
		show(this)
	elseif this.frames > SETTLE then
		this.age += dt
	end
	if this.age >= ScareConfig.Seconds then
		finish()
		return
	end
	local shake = ScareConfig.Shake * this.amount * (1 - this.age / ScareConfig.Seconds)
	local x = math.sin(this.age * 41) + 0.6 * math.sin(this.age * 67 + 1)
	local y = math.sin(this.age * 53 + 2) + 0.6 * math.sin(this.age * 71)
	this.double:update(dt)
	this.double:putHead(
		EYES
			* CFrame.new(x * shake, y * shake - ScareConfig.Below, -distanceAt(this.age, this.amount))
			* FACING
	)
end

local function fade(dt: number)
	if fading > 0 then
		fading = math.max(fading - dt, 0)
		local left = fading / whole
		dark.BackgroundTransparency = 1 - left * left * (3 - 2 * left)
		gui.Enabled = fading > 0
	end
end

function ScareController.start()
	local player = Players.LocalPlayer
	gui = Create.screen("ScareFade", Theme.Layer.Fade, Enum.ScreenInsets.None)
	gui.Enabled = false
	dark = Create.instance("Frame", {
		Name = "Dark",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
	player:GetAttributeChangedSignal("CaughtBy"):Connect(function()
		local style = player:GetAttribute("CaughtBy")
		if style and Settings.get("Jumpscares") == ON then
			begin(style)
		elseif not style then
			finish(true) -- helped up, or the night is over
		end
	end)
	RunService.PreSimulation:Connect(move)
	RunService.RenderStepped:Connect(fade)
end

return ScareController
