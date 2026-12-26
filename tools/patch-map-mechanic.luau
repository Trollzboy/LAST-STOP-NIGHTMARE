--[[
	Puts the bench with the car parts in front of the store, under the east window (docs/MECHANIC.md): a block to bump
	into, a mark for each thing to take, and the detailed bench of LastStopWork.fbx over them. Everything is new and in
	the folder Work. Running this twice does nothing the second time.
	Run after patch-map-rooms:  lune run tools/patch-map-mechanic
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3, Enum = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local v, rgb = Vector3.new, Color3.fromRGB
local PATH = "assets/Map.rbxm"
local X, Z = 21, 21.55 -- its middle; its back is against the wall
local TOP = 2.9
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local folder = map:FindFirstChild("Work")
if not folder then
	folder = roblox.Instance.new("Folder")
	folder.Name = "Work"
	folder.Parent = map
	changes += 1
end

local function add(name: string, size: any, at: any, options: { [string]: any }): any
	if folder:FindFirstChild(name) then
		return nil
	end
	local part = roblox.Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, at
	part.Anchored, part.CanTouch = true, false
	part.CanCollide = options.Solid == true
	part.CanQuery = options.Solid == true
	part.CastShadow = options.Solid == true
	part.Transparency = if options.Color then 0 else 1
	if options.Color then
		part.Color, part.Material = options.Color, options.Material
	end
	if options.Round then
		part.Shape = Enum.PartType.Cylinder
	end
	part:AddTag(options.Tag)
	for key, value in options.Attributes do
		part:SetAttribute(key, value)
	end
	part.Parent = folder
	changes += 1
	return part
end

local COVERED = { CoveredBy = "PartsBench" }
add("PartsBenchProp", v(0.2, 0.2, 0.2), CFrame.new(X, 0.1, Z), {
	Tag = "Prop",
	Attributes = { Prop = "PartsBench" },
})
add("PartsBenchBlock", v(7, TOP - 0.1, 1.7), CFrame.new(X, TOP / 2 + 0.05, Z), {
	Tag = "PropCover",
	Attributes = COVERED,
	Solid = true,
	Color = rgb(92, 72, 52),
	Material = Enum.Material.WoodPlanks,
})
-- Until the detailed bench is imported, one of each lies there as a plain shape.
local function lying(name: string, size: any, at: any, color: any, material: any, isRound: boolean?)
	add(name, size, at, {
		Tag = "PropCover",
		Attributes = COVERED,
		Color = color,
		Material = material,
		Round = isRound,
	})
end
lying(
	"BenchBattery",
	v(1.3, 1, 0.8),
	CFrame.new(X - 2.3, TOP + 0.5, Z),
	rgb(36, 36, 40),
	Enum.Material.SmoothPlastic
)
lying(
	"BenchWheel",
	v(0.8, 2.2, 2.2),
	CFrame.new(X, TOP + 0.4, Z) * CFrame.Angles(0, 0, math.pi / 2),
	rgb(26, 26, 28),
	Enum.Material.Rubber,
	true
)
lying(
	"BenchOil",
	v(0.9, 1.3, 0.55),
	CFrame.new(X + 2.3, TOP + 0.65, Z),
	rgb(188, 138, 40),
	Enum.Material.SmoothPlastic
)

for name, x in { Battery = X - 2.3, Tyre = X, Oil = X + 2.3 } do
	add(`Parts{name}Use`, v(1.6, 1, 1.4), CFrame.new(x, TOP + 0.45, Z), {
		Tag = "PartsBench",
		Attributes = { Part = name },
	})
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
