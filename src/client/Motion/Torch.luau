--[[
	One flashlight: the thing in the hand and its light. Local parts that touch nothing. It is made when it is
	switched on, and taken away when it has gone out.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlashlightConfig = require(ReplicatedStorage.Shared.Config.FlashlightConfig)
local Fist = require(script.Parent.Fist)

local Torch = {}
Torch.__index = Torch

local LENS = 0.6 -- studs from its middle to the glass
local STILL, STILL_FAR = 1e-3, 0.12 -- how far it moves before it is drawn anew
local AHEAD = 0.14 -- the light is in front of the glass, so that the flashlight throws no shadow into it
local UPRIGHT = CFrame.Angles(0, math.rad(90), 0) -- cylinders lie along X; the beam goes along -Z
local BLACK, STEEL = Color3.fromRGB(34, 36, 38), Color3.fromRGB(116, 120, 122)
-- Along the beam from its middle: { at, length, thickness, colour }
local PIECES = {
	{ 0.1, 0.8, 0.23, BLACK }, -- the grip
	{ 0.52, 0.06, 0.24, STEEL }, -- the cap at the end
	{ -0.31, 0.06, 0.27, STEEL }, -- a ring
	{ -0.46, 0.25, 0.36, BLACK }, -- the head
	{ -0.575, 0.04, 0.38, STEEL }, -- and its rim
}

local function piece(parent: Instance, name: string, class: string?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	if class then
		part.Shape = Enum.PartType.Cylinder
	end
	part.Parent = parent
	return part
end

function Torch.new(isOwn: boolean): any
	local folder = Instance.new("Folder")
	folder.Name = "Flashlight"
	local self = setmetatable({
		level = 0, -- 0 to 1
		_folder = folder,
		_pieces = {} :: { { part: BasePart, at: CFrame } },
		_lights = {} :: { { light: SpotLight, brightness: number } },
		_glass = nil :: any,
		_shaft = nil :: any, -- the light in the air, and how see-through it is
		_clear = 1,
		_lamp = nil :: any,
		_lit = nil :: CFrame?, -- where the light was drawn last, and the thing itself
		_held = nil :: CFrame?,
		_fist = nil :: any,
	}, Torch)
	for _, spec in PIECES do
		local part = piece(folder, "Piece", "Cylinder")
		part.Color = spec[4]
		part.Material = if spec[4] == STEEL then Enum.Material.Metal else Enum.Material.SmoothPlastic
		part.Size = Vector3.new(spec[2], spec[3], spec[3])
		table.insert(self._pieces, { part = part, at = CFrame.new(0, 0, spec[1]) * UPRIGHT })
	end
	local button = piece(folder, "Button")
	button.Color = Color3.fromRGB(150, 40, 34)
	button.Material = Enum.Material.SmoothPlastic
	button.Size = Vector3.new(0.07, 0.03, 0.13)
	table.insert(self._pieces, { part = button, at = CFrame.new(0, 0.125, -0.14) })
	local glass = piece(folder, "Glass", "Cylinder")
	glass.Color = FlashlightConfig.Color
	glass.Material = Enum.Material.Neon
	glass.Size = Vector3.new(0.02, 0.3, 0.3)
	table.insert(self._pieces, { part = glass, at = CFrame.new(0, 0, -LENS) * UPRIGHT })
	self._glass = glass

	local lamp = piece(folder, "Lamp")
	lamp.Size = Vector3.new(0.05, 0.05, 0.05)
	lamp.Transparency = 1
	self._lamp = lamp
	for _, spec in if isOwn then FlashlightConfig.Own else FlashlightConfig.Others do
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = FlashlightConfig.Color
		light.Angle = spec.Angle
		light.Range = spec.Range
		light.Brightness = 0
		light.Shadows = false
		light.Parent = lamp
		table.insert(self._lights, { light = light, brightness = spec.Brightness, spec = spec })
	end
	local shaft = FlashlightConfig.Shaft
	local ends = {}
	for i, z in { -0.05, -shaft.Length } do
		ends[i] = Instance.new("Attachment")
		ends[i].Name = `Shaft{i}`
		ends[i].Position = Vector3.new(0, 0, z)
		ends[i].Parent = lamp
	end
	local beam = Instance.new("Beam")
	beam.Name = "Shaft"
	beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = shaft.Width[1], shaft.Width[2]
	beam.Texture = shaft.Texture
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(FlashlightConfig.Color)
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = lamp
	self._shaft = beam
	folder.Parent = workspace
	return self
end

-- `beam`: the middle of the flashlight, and where it points. `share` is how bright it may be now, 0 to 1.
-- Only what changes is written, because the whole crew may have one on. From far away the thing itself, a few
-- pixels, may stay where it was for a moment (`isFar`); its light never does.
function Torch:show(beam: CFrame, share: number, hasShadows: boolean, isFar: boolean?)
	if not (self._lit and self._lit:FuzzyEq(beam, STILL)) then
		self._lit = beam
		self._lamp.CFrame = beam * CFrame.new(0, 0, -LENS - AHEAD)
	end
	if not (self._held and self._held:FuzzyEq(beam, if isFar then STILL_FAR else STILL)) then
		self._held = beam
		for _, item in self._pieces do
			item.part.CFrame = beam * item.at
		end
	end
	local glass = 0.75 * (1 - self.level)
	if self._glass.Transparency ~= glass then
		self._glass.Transparency = glass
	end
	for _, item in self._lights do
		local light = item.light
		local brightness = item.brightness * self.level * share
		if math.abs(light.Brightness - brightness) > 0.004 then
			light.Brightness = brightness
		end
		local wants = hasShadows and item.spec.HasShadows == true
		if light.Shadows ~= wants then
			light.Shadows = wants
		end
	end
end

--[[
	The hand around it, after `show`. `hand` is the avatar's own, whose place it takes, and `arm` the forearm it
	hangs on. Without them nobody holds it. Returns whether it is drawn.
]]
function Torch:hold(hand: BasePart?, arm: BasePart?): boolean
	if not hand or not arm then
		if self._fist then
			self._fist:destroy()
			self._fist = nil
		end
		return false
	end
	self._fist = self._fist or Fist.new(self._folder)
	self._fist:show(
		self._held * CFrame.new(0, 0, FlashlightConfig.Held),
		arm.CFrame * Vector3.new(0, -arm.Size.Y / 2, 0),
		hand.Color
	)
	return true
end

-- `clear` is how see-through the light in the air is, from FlashlightConfig.Shaft. 1 is not there at all.
function Torch:shine(clear: number, share: number)
	clear = 1 - (1 - clear) * self.level * share
	if math.abs(clear - self._clear) > 0.004 then
		self._clear = clear
		self._shaft.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, clear),
			NumberSequenceKeypoint.new(0.35, 1 - (1 - clear) * 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Moves the light towards on or off. Returns false when it has gone out.
function Torch:glow(isOn: boolean, dt: number): boolean
	local seconds = if isOn then FlashlightConfig.OnSeconds else FlashlightConfig.OffSeconds
	self.level = math.clamp(self.level + (if isOn then dt else -dt) / seconds, 0, 1)
	return isOn or self.level > 0
end

function Torch:destroy()
	self._folder:Destroy()
end

return Torch
