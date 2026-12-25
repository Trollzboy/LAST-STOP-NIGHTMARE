--[[
	What the weather does to the ground: wet asphalt is darker and shines, puddles grow and dry up, and every
	lamp stands in it upside down as a long smear of light.

	Map tags: Wet for ground that gets wet, Puddle for puddles (flat discs), and Mirror for anything besides
	the lamps with a LampBeam that is bright enough to be seen in wet ground, with the attribute MirrorWidth.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local MapTags = require(Shared.Config.MapTags)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Props = require(Client.Props)
local Roofs = require(Client.Roofs)
local Weather = require(Client.Weather)

local CONFIG = WeatherConfig.Ground
local HARDLY = 0.012 -- a change of wetness nobody would see
local LOOK_AGAIN = 0.4 -- seconds between looking what stands between a lamp, its mirror image and the eye
local GROUND = 0.1 -- studs
local ABOVE = 0.07
local EYES = { 0.6, 16 } -- studs above the ground. From higher up, a wet road does not mirror anything
local HARD =
	{ [Enum.Material.Asphalt] = true, [Enum.Material.Pavement] = true, [Enum.Material.Concrete] = true }
local PUDDLE = "Puddle"

local GroundController = {}

local dry: { [BasePart]: { color: Color3, shine: number } } = {}
local puddles: { [BasePart]: { size: Vector3, mesh: BasePart?, meshSize: Vector3? } } = {}
local drawn = -1

---------------------------------------------------------------- wet

local function wetten(part: BasePart, wet: number)
	local was = dry[part]
	local share = 1 - (1 - CONFIG.Darkest) * wet
	part.Color = Color3.new(was.color.R * share, was.color.G * share, was.color.B * share)
	if HARD[part.Material] then
		part.Reflectance = was.shine + CONFIG.Shine * wet
	end
end

local function fill(part: BasePart, wet: number)
	local puddle = puddles[part]
	local share = CONFIG.Puddle[1] + (CONFIG.Puddle[2] - CONFIG.Puddle[1]) * wet
	if puddle.mesh and puddle.meshSize then
		local size = puddle.meshSize
		puddle.mesh.Size = Vector3.new(size.X * share, size.Y, size.Z * share)
	else -- a cylinder lying flat: its X is up
		part.Size = Vector3.new(puddle.size.X, puddle.size.Y * share, puddle.size.Z * share)
	end
end

local function addPuddle(part: BasePart)
	local puddle: any = { size = part.Size }
	if Props.has(PUDDLE) then
		-- Its prop is one stud wide and turned by where it lies, so that no two look the same.
		local wide = part.Size.Z
		local turn = (part.Position.X * 7.3 + part.Position.Z * 3.1) % (2 * math.pi)
		local mesh, middle = Props.clone(PUDDLE, Vector3.new(wide, 1, wide))
		mesh.CastShadow = false
		mesh.CFrame = CFrame.new(part.Position) * CFrame.Angles(0, turn, 0) * middle
		mesh.Parent = part
		puddle.mesh, puddle.meshSize = mesh, mesh.Size
		Props.hide(part)
	end
	puddles[part] = puddle
	fill(part, math.max(drawn, 0))
end

local function draw()
	local wet = Weather.now().Wet
	if math.abs(wet - drawn) < HARDLY then
		return
	end
	drawn = wet
	for part in dry do
		wetten(part, wet)
	end
	for part in puddles do
		fill(part, wet)
	end
end

---------------------------------------------------------------- lamps upside down

type Mirror = {
	beam: Beam,
	ends: { Attachment },
	lamp: BasePart?,
	isClear: boolean,
	lookAt: number,
	clear: number,
}
local mirrors: { Mirror } = {}
local lamps: { [BasePart]: { light: Light?, width: number } } = {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

local function newMirror(): Mirror
	local ends = {}
	for i = 1, 2 do
		ends[i] = Instance.new("Attachment")
		ends[i].Name = "Mirror"
		ends[i].Parent = workspace.Terrain
	end
	local beam = Instance.new("Beam")
	beam.Name = "Mirror"
	beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
	beam.FaceCamera = true
	beam.Texture = EffectConfig.Beam.Texture
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Enabled = false
	beam.Parent = ends[1]
	return { beam = beam, ends = ends, lamp = nil, isClear = false, lookAt = 0, clear = -1 }
end

local function levelOf(part: BasePart): number
	local lamp = lamps[part]
	if lamp.light then
		return if lamp.light.Enabled then math.min(lamp.light.Brightness, 1) else 0
	end
	return if SharedState.get("Power") == false then 0 else 1
end

local function isClear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, ray) == nil
end

local function hideMirror(mirror: Mirror)
	if mirror.beam.Enabled then
		mirror.beam.Enabled = false
	end
	mirror.lamp = nil
end

local function mirror(camera: Camera)
	local eye, wet = camera.CFrame.Position, Weather.now().Wet
	local height = eye.Y - GROUND
	local near = {}
	if
		wet > 0.1
		and height > EYES[1]
		and height < EYES[2]
		and not Roofs.isOver(Vector3.new(eye.X, height, eye.Z))
	then
		for part in lamps do
			local flat = (part.Position - eye) * Vector3.new(1, 0, 1)
			local distance = flat.Magnitude
			local facing = flat:Dot(camera.CFrame.LookVector)
			if distance > 4 and distance < CONFIG.MirrorNear and facing > 0 and levelOf(part) > 0.05 then
				table.insert(near, { part = part, distance = distance, way = flat / distance })
			end
		end
		table.sort(near, function(a, b)
			return a.distance < b.distance
		end)
	end
	local now = os.clock()
	for i, image in mirrors do
		local lamp = near[i]
		if not lamp then
			hideMirror(image)
			continue
		end
		local part = lamp.part
		-- Where the ground shows it: as far below the ground as the lamp is above it.
		local up = part.Position.Y - GROUND
		local spot = lamp.distance * height / (up + height)
		local at = Vector3.new(eye.X, GROUND + ABOVE, eye.Z) + lamp.way * spot
		if image.lamp ~= part or now > image.lookAt then
			image.lamp, image.lookAt = part, now + LOOK_AGAIN
			ray.FilterDescendantsInstances = { part, Players.LocalPlayer.Character :: any }
			local light = lamps[part].light
			image.beam.Color = ColorSequence.new(if light then light.Color else part.Color)
			image.isClear = not Roofs.isOver(at)
				and isClear(eye, at + Vector3.new(0, 0.3, 0))
				and isClear(at + Vector3.new(0, 0.3, 0), at:Lerp(part.Position, 0.93)) -- not its own post
		end
		if not image.isClear then
			if image.beam.Enabled then
				image.beam.Enabled = false
			end
			continue
		end
		local range = CONFIG.MirrorLength
		local long = math.clamp(spot * 0.9, range[1], range[2])
		-- Longer towards the eye than away from it, as on real wet asphalt.
		local first = math.min(long * 0.6, spot * 0.75)
		image.ends[1].WorldPosition = at - lamp.way * first
		image.ends[2].WorldPosition = at + lamp.way * (long - first)
		local beam = image.beam
		local width = lamps[part].width
		beam.Width0, beam.Width1 = width * 0.7, width
		local clear = 1 - (1 - CONFIG.MirrorTransparency) * wet * levelOf(part)
		if math.abs(clear - image.clear) > 0.01 then
			image.clear = clear
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.55, clear),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		if not beam.Enabled then
			beam.Enabled = true
		end
	end
end

---------------------------------------------------------------- all together

local function each(tag: string, add: (BasePart) -> (), remove: (BasePart) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, part in CollectionService:GetTagged(tag) do
		add(part)
	end
end

function GroundController.start()
	each(MapTags.Wet, function(part)
		dry[part] = { color = part.Color, shine = part.Reflectance }
		wetten(part, math.max(drawn, 0))
	end, function(part)
		dry[part] = nil
	end)
	each(MapTags.Puddle, addPuddle, function(part)
		puddles[part] = nil
	end)
	local function addLamp(part: BasePart)
		lamps[part] = {
			light = part:FindFirstChildWhichIsA("Light"),
			width = part:GetAttribute("MirrorWidth") or CONFIG.MirrorWidth,
		}
	end
	local function removeLamp(part: BasePart)
		lamps[part] = nil
	end
	each(MapTags.LampBeam, addLamp, removeLamp)
	each(MapTags.Mirror, addLamp, removeLamp)
	for i = 1, CONFIG.Mirrors do
		mirrors[i] = newMirror()
	end
	RunService.RenderStepped:Connect(function()
		draw()
		if workspace.CurrentCamera then
			mirror(workspace.CurrentCamera)
		end
	end)
end

return GroundController
