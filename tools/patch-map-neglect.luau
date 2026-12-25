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
local LOTS = { rgb(46, 47, 51), rgb(62, 63, 67) }
local GROUNDS = {
	Road = { rgb(38, 39, 43), rgb(66, 67, 71) },
	Lot = LOTS,
	SideLot = LOTS,
	BackLot = LOTS,
	Ground = { rgb(46, 54, 40), rgb(62, 70, 54) },
}
local function near(a, b): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
end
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
	-- Asphalt this dark showed nothing at all at night. As worn as this road is, it is grey.
	local worn = GROUNDS[part.Name]
	if worn and part.Parent.Name == "Ground" and near(part.Color, worn[1]) then
		change(part, "Color", worn[2])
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

---------------------------------------------------------------- what nobody looks after

--[[
	Everything in the folder Neglect. None of it is solid or in the way, and nothing hangs in front of a page, a
	prompt or a camera. As in patch-map-story: `hang` is unseen and carries a prop of LastStopNeglect.fbx, and
	`plain` is a simple shape for as long as that file is not imported. Stains and weeds have no simple shape.
	To get rid of something, set its attribute Prop to "None": deleted things come back.
]]
local neglect = map:FindFirstChild("Neglect")
if not neglect then
	neglect = Instance.new("Folder")
	neglect.Name = "Neglect"
	neglect.Parent = map
	changes += 1
end

local function add(name: string, size: any, at: any)
	if neglect:FindFirstChild(name) then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = neglect
	changes += 1
	return part
end

local function at(x: number, y: number, z: number, turn: number?)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

local function hang(name: string, prop: string, where: any, options: { [string]: any }?)
	local part = add(name, v(0.2, 0.2, 0.2), where)
	if part then
		part.Transparency = 1
		part:SetAttribute("Prop", prop)
		part:AddTag("Prop")
		for key, value in options or {} do
			part:SetAttribute(key, value)
			if key == "FromNight" then
				part:AddTag("Scene")
			end
		end
	end
end

local function plain(name: string, prop: string, where: any, size: any, color: any)
	local part = add(name, size, where)
	if part then
		part.Color = color
		part:SetAttribute("CoveredBy", prop)
		part:AddTag("PropCover")
	end
end

-- The bus stop across the road, which the station is named after. The wall is pale, so whoever stands there is dark.
local STOP = at(-20, 0, 121.2)
local GREY, RUST, WOOD = rgb(150, 154, 138), rgb(74, 60, 50), rgb(62, 50, 40)
hang("BusShelter", "BusShelter", STOP)
plain("BusShelterWall", "BusShelter", STOP * CFrame.new(0, 4.2, 2.1), v(9.6, 6.2, 0.2), GREY)
plain("BusShelterSide", "BusShelter", STOP * CFrame.new(-4.9, 4, 0.1), v(0.2, 5.8, 3.7), GREY)
plain("BusShelterRoof", "BusShelter", STOP * CFrame.new(0, 8.2, -0.1), v(10.6, 0.2, 5.4), RUST)
plain("BusShelterBench", "BusShelter", STOP * CFrame.new(0, 1.8, 1.3), v(8.2, 0.2, 1.1), WOOD)
for i, x in { -4.9, 4.9 } do
	plain(`BusShelterPost{i}`, "BusShelter", STOP * CFrame.new(x, 4.1, -1.9), v(0.3, 7.8, 0.3), RUST)
end
hang("BusSign", "BusSign", at(-27.4, 0, 118.2, 12) * CFrame.Angles(0, 0, math.rad(5)))

-- Its lamp still burns. No wire has come this far since 1989, so it does not go out with the power either.
local lamp = add("ShelterLamp", v(2.9, 0.08, 0.38), STOP * CFrame.new(0.6, 7.72, 0.7))
if lamp then
	lamp.Material = Enum.Material.Neon
	lamp.Color = rgb(226, 232, 190)
	local light = Instance.new("PointLight")
	light.Color = rgb(214, 226, 178)
	light.Range = 15
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = lamp
end

-- The power line follows the road from the east and ends at the fourth pole.
for i, pole in { { 126, 1 }, { 88, 0 }, { 50, -1.5 }, { 12, 3 }, { -26, -5 }, { -64, 9 }, { -102, -3 } } do
	local where = at(pole[1], 0, 131, 90) * CFrame.Angles(0, 0, math.rad(pole[2]))
	hang(`PowerPole{i}`, "PowerPole", where)
	plain(`PowerPole{i}Post`, "PowerPole", where * CFrame.new(0, 12.5, 0), v(0.8, 25, 0.8), WOOD)
	plain(`PowerPole{i}Arm`, "PowerPole", where * CFrame.new(0, 22.6, 0), v(6.2, 0.4, 0.4), WOOD)
end
for i, x in { 107, 69, 31 } do
	hang(`PowerLines{i}`, "PowerLines", at(x, 0, 131), { PropShadow = false })
end
hang("TornWire", "TornWire", at(12, 0, 131, 180), { PropShadow = false })

-- The last bus left its stop and got this far. "9 HOLLOW CREEK".
local BUS = at(50, -0.12, 124.8, -97) * CFrame.Angles(0, 0, math.rad(-3))
hang("LastBus", "LastBus", BUS)
plain("LastBusBody", "LastBus", BUS * CFrame.new(0, 5, 0), v(8, 8, 30), rgb(62, 66, 58))

-- { x, z, how big, whether it is dry }: where nobody walks, and where nobody weeds.
for i, w in
	{
		-- across the road
		{ -88, 114.5, 1, true },
		{ -79, 117, 1.2, true },
		{ -69, 113.6, 0.9, false },
		{ -58, 116, 1.2, true },
		{ -48, 113.8, 1, true },
		{ -38, 116.5, 1.1, true },
		{ -30.5, 121, 1, true },
		{ -27, 124.5, 1.2, true },
		{ -13.2, 119.4, 0.9, true },
		{ -10, 125, 1.3, true },
		{ -2, 114.4, 0.9, false },
		{ 8, 117, 1.2, true },
		{ 19, 113.8, 1, true },
		{ 28, 116.4, 1.1, true },
		{ 35.5, 120.6, 1.1, true },
		{ 43, 119.2, 0.9, true },
		{ 54, 120, 1, false },
		{ 61, 121.8, 1.1, true },
		{ 68, 117, 1.2, true },
		{ 78, 114, 1, true },
		-- both ends of the lot
		{ -84, 32, 1, true },
		{ -87, 50, 1.2, true },
		{ -83.5, 66, 0.9, false },
		{ -86, 79, 1.1, true },
		{ 74, 31, 1, true },
		{ 77, 47, 1.2, true },
		{ 73.5, 60, 0.9, false },
		{ 79, 73, 1.1, true },
		-- along the walls
		{ -46, 17, 0.9, false },
		{ -44.5, 5, 0.9, true },
		{ -38, -7, 0.65, false },
		{ -38.4, -21, 0.8, false },
		{ -48, -4, 1.1, true },
		{ -57, 9, 1, true },
		{ -63, -13, 1.2, true },
		{ -46, -21, 1, false },
		{ 37.6, 1, 0.5, false },
		{ 37.7, -13, 0.55, true },
		{ 37.5, -23, 0.5, false },
		{ -26.5, -27.7, 0.5, false },
		{ 27.4, -27.7, 0.5, true },
		-- along the fence, and behind it
		{ 68.4, 14, 0.7, false },
		{ 68.6, -3, 0.6, true },
		{ 68.3, -22, 0.75, true },
		{ 68.6, -39, 0.6, false },
		{ 68, -54, 0.8, true },
		{ 56, -58.4, 0.7, false },
		{ 41, -58.6, 0.6, true },
		{ 27, -58.4, 0.7, true },
		{ 14, -58.6, 0.6, false },
		{ -13, -58.5, 0.7, true },
		{ -25, -58.6, 0.6, false },
		{ -30, -64, 1.1, true },
		{ -15, -66, 1.2, true },
		{ 13, -65, 1.1, true },
		{ 31, -67, 1.2, true },
		{ 50, -64.5, 1, false },
		{ 65, -66, 1.2, true },
		{ -10.8, -83, 1, false },
		{ 10.8, -86, 1.1, true },
	}
do
	hang(`Weeds{i}`, if w[4] then "WeedsDry" else "Weeds", at(w[1], 0, w[2], i * 137 % 360), {
		PropScale = v(w[3], w[3], w[3]),
		PropShadow = false,
	})
end

-- Old needles and leaves lie wherever the wind leaves them. { x, z, how big, how high the ground is }
for i, l in
	{
		{ -28.6, 23.4, 0.7, 0.15 },
		{ -13.2, 22.6, 0.8, 0.15 },
		{ 33.6, 22.8, 0.8, 0.15 },
		{ 9.4, -28.6, 0.8, 0.15 },
		{ 39, -25.5, 0.9, 0.15 },
		{ 66.4, -56.6, 1.2, 0.15 },
		{ -34, 60, 1.3, 0.15 },
		{ 52, 26, 1.1, 0.15 },
		{ -8.4, 49.4, 0.6, 0.15 },
		{ 1.8, 15.2, 0.45, 0.5 }, -- somebody has carried it in
		{ -20, 119.6, 1.1, 0.25 },
	}
do
	hang(
		`Litter{i}`,
		"Litter",
		at(l[1], l[4] + 0.01, l[2], i * 83 % 360),
		{ PropScale = v(l[3], 1, l[3]), PropShadow = false }
	)
end

-- What water did: under the gutters, under the leaking panels of the ceiling, and in the corners.
-- { prop, x, y, z, turn, wide, tall }. Turned 0 looks towards the road, 90 to the east.
for i, s in
	{
		{ "StainRuns", 36.53, 10.4, -17, 90, 1.2, 1 },
		{ "StainRuns", 36.53, 10.9, 3, 90, 1, 0.8 },
		{ "StainRuns", 36.53, 10.6, 14.5, 90, 0.9, 0.9 },
		{ "StainRuns", -36.53, 10.4, -18.5, -90, 1.1, 1 },
		{ "StainRuns", -36.53, 10.8, 11, -90, 1.3, 0.85 },
		{ "StainRuns", -27, 10.4, -26.53, 180, 1.2, 1 },
		{ "StainRuns", -12, 10.7, -26.53, 180, 0.95, 0.9 },
		{ "StainRuns", 20, 10.5, -26.53, 180, 1.1, 0.95 },
		{ "StainRuns", 33, 10.4, 20.53, 0, 0.7, 0.55 },
		{ "StainRuns", -8, 10.4, 20.53, 0, 0.9, 0.55 },
		{ "StainRuns", -10.53, 11, -12, -90, 0.6, 0.75 }, -- under a leak
		{ "StainRuns", -31, 11.2, -7.47, 0, 0.8, 0.65 },
		{ "StainRuns", -12, 11.1, -7.47, 0, 0.9, 0.7 },
		{ "StainRuns", -9.47, 10.8, -12.6, 90, 0.8, 0.8 },
		{ "StainMould", 15.47, 11.4, -22.6, -90, 1.1, 0.7 },
		{ "StainMould", -35.47, 10.6, -22.4, 90, 1.1, 1 },
		{ "StainMould", -35.47, 11.4, 2, 90, 1.5, 0.7 },
		{ "StainMould", -4.2, 11.2, -25.47, 0, 1.2, 0.8 },
		{ "StainMould", 19, 11.2, -25.47, 0, 1, 0.8 }, -- under a leak
		{ "StainMould", 35.47, 11.2, 17.2, -90, 0.9, 0.8 },
		{ "StainMould", -36.53, 1.9, -2, -90, 1.6, 0.7 },
		{ "StainMould", -14.6, 1.8, -26.53, 180, 1.5, 0.65 },
		{ "StainMould", -17.47, 9.4, -429, 90, 1.2, 0.9 },
		{ "RustRun", 35, 9.9, -26.54, 180, 0.8, 1 }, -- from the arm of camera 3
		{ "RustRun", -33.9, 11.3, -26.54, 180, 0.7, 0.9 },
		{ "RustRun", 7.5, 3.3, -25.46, 0, 0.8, 0.6 }, -- from the breaker box
		{ "RustRun", -36.54, 11.4, -9, -90, 0.9, 0.9 },
		{ "RustRun", 36.54, 11.3, -8, 90, 0.9, 0.9 },
	}
do
	hang(`{s[1]}{i}`, s[1], at(s[2], s[3], s[4], s[5]), {
		PropScale = v(s[6], s[7], 1),
		PropShadow = false,
	})
end

-- Paths that have been walked for thirty years, and the leaks. { x, z, how big }
for i, f in
	{
		{ 0.4, 14, 1 },
		{ 18.9, 9.5, 0.8 },
		{ 3, -5.4, 0.8 },
		{ -23, -5.6, 0.75 },
		{ -29.6, 7, 1 },
		{ 13.3, 6, 0.7 },
		{ 3, -22.6, 0.8 },
		{ 9, -19.8, 0.75 },
		{ -23, -11, 0.8 },
		{ 26, -11.5, 0.7 },
		{ 0, -423, 1.1 },
		{ -6, -415, 0.9 },
	}
do
	hang(
		`StainFloor{i}`,
		"StainFloor",
		at(f[1], 0.51, f[2], i * 97 % 360),
		{ PropScale = v(f[3], 1, f[3]), PropShadow = false }
	)
end
for i, c in
	{
		{ -32, 41, 10, 1.2 },
		{ -57, 62, 80, 1.3 },
		{ 34, 72, -20, 1.2 },
		{ -8, 70, 170, 1 },
		{ 50, -8, 75, 1.2 },
		{ 57, -44, 20, 1 },
		{ -9, -37, -15, 1 },
		{ 27, -46, 60, 1.1 },
		{ -44, 98, 95, 1.4 },
		{ 14, 95, 15, 1.4 },
		{ 66, 100, 80, 1.3 },
		{ -20, 105, 5, 1.2 },
	}
do
	hang(
		`Crack{i}`,
		"Crack",
		at(c[1], 0.155, c[2], c[3]),
		{ PropScale = v(c[4], 1, c[4]), PropShadow = false }
	)
end

local wall = { PropShadow = false }
hang("CreeperWest", "Creeper", at(-36.5, 0, -14, -90), { PropScale = v(1.25, 1.2, 1), PropShadow = false })
hang("CreeperRear", "Creeper", at(-28.2, 0, -26.5, 180), wall)
hang("CreeperShelter", "Creeper", STOP * at(5.02, 0.1, 0.4, 90), {
	PropScale = v(0.55, 0.85, 1),
	PropShadow = false,
})

-- One for each pane, thin enough in the middle to look through.
for i, x in { 12.5, 17.5, 22.5, 27.5, -29.5, -24.5, -19.5, -14.5 } do
	hang(`WindowDirt{i}`, "WindowDirt", at(x, 7, 20.52), {
		PropScale = v(if i % 2 == 0 then 1 else 1.02, 1, 1),
		PropShadow = false,
	})
end
-- Two small hands, as high as a child of the four can reach. From outside.
hang("HandPrints", "HandPrints", at(-14.7, 4.7, 20.56), { FromNight = 3, PropShadow = false })
-- Somebody pushed it under the handle of the rear exit.
hang("BrokenChair", "BrokenChair", at(7.4, 0.5, -24, 8))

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
