--[[
	Gets an existing assets/Map.rbxm ready for the weather, and lets it look as neglected as it is.
	Nothing that is there already is moved or removed, and running this twice does nothing the second time.
	Run after patch-map-story:  lune run tools/patch-map-neglect

	Tags for the weather, which can be put on anything in Studio as well (docs/ATMOSPHERE.md):
	  Roof     keeps the rain out; it drips from its edges
	  Wet      ground that gets dark and shines
	  Puddle   a flat disc that grows with the rain
	  Window   a pane that rain runs down
	  Mirror   shows in the wet ground, as wide as its attribute MirrorWidth says
	The panes are changed from the material Glass to clear plastic, but only while they look as they were made:
	behind Glass, Roblox does not draw anything that is see-through itself, such as rain, fog or shapes that fade.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3 = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3
local Enum = roblox.Enum
local rgb, v = Color3.fromRGB, Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function change(instance, property: string, value: any)
	if instance[property] ~= value then
		instance[property] = value
		changes += 1
	end
end

local function attribute(instance, name: string, value: any)
	if instance:GetAttribute(name) == nil then
		instance:SetAttribute(name, value)
		changes += 1
	end
end

local function tag(instance, name: string)
	if not instance:HasTag(name) then
		instance:AddTag(name)
		changes += 1
	end
end

---------------------------------------------------------------- the weather

local TAGS = {
	Roof = "Roof",
	CanopyRoof = "Roof",
	OldShed = "Roof",
	Road = "Wet",
	SideLot = "Wet",
	BackLot = "Wet",
	Lot = "Wet",
	Ground = "Wet",
	Porch = "Wet",
	Puddle = "Puddle",
	FrontWallGlass = "Window",
	Highway = "Highway",
}
for _, part in map:GetDescendants() do
	local name = part:IsA("BasePart") and TAGS[part.Name]
	if name then
		tag(part, name)
	end
	if part.Name == "FrontWallGlass" or part.Name == "EntranceDoor" then
		if part.Material == Enum.Material.Glass and math.abs(part.Transparency - 0.6) < 0.01 then
			change(part, "Material", Enum.Material.SmoothPlastic)
			change(part, "Transparency", 0.8)
			change(part, "Reflectance", 0.06)
		end
	end
	if part.Name == "FrontWallGlass" then
		tag(part, "Mirror") -- the lit shop stands upside down in the wet lot
		attribute(part, "MirrorWidth", 14)
	end
end

---------------------------------------------------------------- old light

-- { x, z, how much weaker the tube gets at times }. See LightsController.
for _, lamp in
	{
		{ 28, 0, 0.14 },
		{ -8, 13, 0.2 },
		{ 3, -17, 0.22 },
		{ -23, -17, 0.28 },
		{ 2, 55, 0.18 },
		{ 3, -27.6, 0.18 },
	}
do
	for _, part in map:GetDescendants() do
		if part.Name == "LightFixture" then
			local at = part.CFrame.Position
			if math.abs(at.X - lamp[1]) < 0.5 and math.abs(at.Z - lamp[2]) < 0.5 then
				attribute(part, "Worn", lamp[3])
			end
		end
	end
end

-- Beside the building there was no place at all, so its walls were black. There the eyes are used to the dark.
-- More than LookConfig.SoftEdge from the walls, or it would be felt inside.
for name, box in
	{
		SideEast = { v(37, 30, 50), v(59.5, 15, -7) },
		SideWest = { v(45, 30, 50), v(-63.5, 15, -7) },
	}
do
	if not map.LightZones:FindFirstChild(name) then
		local zone = map.LightZones.Yard:Clone()
		zone.Name = name
		zone.Size = box[1]
		zone.CFrame = CFrame.new(box[2])
		zone.Parent = map.LightZones
		changes += 1
	end
end

---------------------------------------------------------------- where quiet scares can happen

--[[
	Boxes that nobody sees, in the folder Unease. Move, add or delete them in Studio as you like. Attributes:
	  Kind    Figure: people stand here, looking where the front of the box points. Group is the most of them
	          Passer: something goes past, along the X axis of the box. From is where it can be seen from
	          Steps: somebody walks here, along the X axis. Stone means outside
	          Sound: Sound is a name in SoundConfig
	          Moved: the thing called Thing (in Story) can be found here instead, exactly where the box is.
	                 After is the name of the box where it has to be before that
	  From    where the player is, for sounds: Store, Back, Security or Outside
	Players cannot walk to the Figure boxes, or are seen coming from far away.
]]
local unease = map:FindFirstChild("Unease")
if not unease then
	unease = Instance.new("Folder")
	unease.Name = "Unease"
	unease.Parent = map
	changes += 1
end

local function spot(name: string, size: any, at: any, attributes: { [string]: any })
	if unease:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Color = rgb(120, 90, 200)
	for key, value in attributes do
		part:SetAttribute(key, value)
	end
	part:AddTag("UneaseSpot")
	part.Parent = unease
	changes += 1
end

local ONE = v(1, 1, 1)
local GROUND = 0.1
-- Somebody stands at x, z with their face to a direction.
local function figure(
	name: string,
	x: number,
	z: number,
	faceX: number,
	faceZ: number,
	group: number,
	from: number
)
	local at = v(x, GROUND + 0.5, z)
	local attributes = { Kind = "Figure", Group = group, FromNight = from }
	spot(name, ONE, CFrame.lookAt(at, at + v(faceX, 0, faceZ)), attributes)
end
figure("FigureShelter", -20, 119.5, 0, 1, 4, 2)
figure("FigureLampWest", -83, 66, -1, 0.3, 2, 2)
figure("FigureRoadEast", 112, 98, 1, -0.2, 2, 2)
figure("FigureRoadWest", -109, 96, -1, 0.1, 3, 3)
figure("FigureShed", -13, -77, 0.2, -1, 1, 3)
figure("FigureEast", 79, -32, 1, 0.2, 2, 2)
figure("FigureTreesWest", -72, -24, -1, -0.2, 1, 3)
figure("FigureTreesBack", 36, -80, 0.3, -1, 4, 5)

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0)
spot("PasserEast", v(28, 1, 1), CFrame.new(22, 0.6, 24.5), { Kind = "Passer", From = "Store" })
spot("PasserWest", v(28, 1, 1), CFrame.new(-24, 0.6, 24.5), { Kind = "Passer", From = "Store" })
spot("PasserFence", v(30, 1, 1), CFrame.new(-24, 0.6, -63), { Kind = "Passer", From = "Yard" })
spot("PasserFenceEast", v(36, 1, 1), CFrame.new(40, 0.6, -63), { Kind = "Passer", From = "Yard" })

spot("StepsStorage", v(10, 1, 1), CFrame.new(-24, 1, -17), { Kind = "Steps", From = "Store,Back" })
spot("StepsBackroom", v(12, 1, 1), CFrame.new(1, 1, -17), { Kind = "Steps", From = "Store,Security" })
spot("StepsStore", v(16, 1, 1), CFrame.new(-8, 1, 4), { Kind = "Steps", From = "Back,Security" })
local above = { Kind = "Steps", From = "Store,Back,Security", Stone = true }
spot("StepsRoof", v(18, 1, 1), CFrame.new(-4, 15.5, -6), above)
spot("StepsRoofEast", v(14, 1, 1), CFrame.new(20, 15.5, -14) * ALONG_Z, above)
spot("StepsBehind", v(14, 1, 1), CFrame.new(-16, 0.6, -33), { Kind = "Steps", From = "Back", Stone = true })
spot(
	"StepsEastSide",
	v(14, 1, 1),
	CFrame.new(41, 0.6, -2) * ALONG_Z,
	{ Kind = "Steps", From = "Store,Security", Stone = true }
)
spot("StepsLot", v(16, 1, 1), CFrame.new(-58, 0.6, 46), { Kind = "Steps", From = "Outside", Stone = true })
spot("StepsYard", v(14, 1, 1), CFrame.new(-26, 0.6, -46), { Kind = "Steps", From = "Outside", Stone = true })

local function sound(name: string, file: string, x: number, y: number, z: number, from: string)
	spot(name, ONE, CFrame.new(x, y, z), { Kind = "Sound", Sound = file, From = from })
end
sound("SoundDumpster", "Clang", 18, 3, -34, "Store,Back,Security")
sound("SoundSide", "Clang", 62, 2, -36, "Store,Back,Security,Outside")
sound("SoundCanopy", "Clang", 16, 15, 48, "Store")
sound("SoundGate", "Rattle", 0, 4, -60, "Back,Security,Outside")
sound("SoundFence", "Rattle", 70, 4, -10, "Store,Outside")
sound("SoundShed", "Knock", 0, 5, -81, "Outside")
sound("SoundStorage", "Knock", -10, 5, -21, "Store")
sound("SoundCoolers", "Knock", -35, 4, 6, "Store,Back")
sound("SoundWindow", "Knock", -22, 6, 20.5, "Back")

-- The lost shoe comes to the other one, a little at a time.
local kept = map.Story.KeptShoe.CFrame
local lost = map.Story.LostShoe.CFrame
local function shoe(name: string, at: any, after: string?)
	spot(name, v(0.4, 0.4, 1), at, { Kind = "Moved", Thing = "LostShoe", After = after })
end
shoe("ShoeOnTheWay", CFrame.new(9.5, lost.Position.Y, 34) * CFrame.Angles(0, math.rad(20), 0))
shoe(
	"ShoeAtTheDoor",
	CFrame.new(5.6, lost.Position.Y + 0.15, 22.6) * CFrame.Angles(0, math.rad(8), 0),
	"ShoeOnTheWay"
)
shoe("ShoeBeside", kept * CFrame.new(-0.62, 0, 0.05), "ShoeAtTheDoor")
local frame = map.Story.ClerkFrame.CFrame
spot(
	"FrameCrooked",
	v(1, 1, 0.2),
	frame * CFrame.Angles(0, 0, math.rad(9)),
	{ Kind = "Moved", Thing = "ClerkFrame" }
)
local cup = map.Story.MugOneMore.CFrame
spot(
	"CupAtTheCounter",
	v(0.4, 0.4, 0.4),
	CFrame.new(22.7, 3.9 + (cup.Position.Y - 3.5), 12.6) * CFrame.Angles(0, math.rad(-70), 0),
	{ Kind = "Moved", Thing = "MugOneMore" }
)

fs.writeFile(PATH, roblox.serializeModel({ map }))
print(`{changes} changes`)
