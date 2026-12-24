--[[
	Builds the greybox map and writes assets/Map.rbxm.
	Run:  lune run tools/generate-map

	WARNING: this overwrites assets/Map.rbxm. Once the map is being edited in Studio, do not run it again.

	Axes: the store front faces +Z (pumps, then the road). The back lot is at -Z. 1 unit = 1 stud.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Color3, Enum, UDim2 = roblox.Color3, roblox.Enum, roblox.UDim2
local Material = Enum.Material

local rgb = Color3.fromRGB
local COLOR = {
	Ground = rgb(58, 66, 52),
	Asphalt = rgb(62, 63, 68),
	Road = rgb(48, 49, 54),
	Paint = rgb(206, 200, 170),
	Wall = rgb(176, 168, 150),
	Interior = rgb(196, 194, 184),
	Trim = rgb(150, 62, 48),
	Floor = rgb(166, 164, 156),
	Roof = rgb(74, 74, 80),
	Metal = rgb(124, 128, 134),
	DarkMetal = rgb(66, 69, 76),
	Wood = rgb(124, 92, 64),
	Door = rgb(92, 104, 112),
	Glass = rgb(150, 178, 188),
	Lamp = rgb(255, 244, 214),
	Trunk = rgb(62, 48, 40),
	Leaves = rgb(36, 52, 42),
	Marker = rgb(255, 0, 255),
}

local FLOOR_Y = 0.5 -- top of the station and lobby floors
local WALL_HEIGHT = 13
local LOBBY_Z = -420

---------------------------------------------------------------- helpers

local function model(name: string, parent: any?)
	local m = Instance.new("Model")
	m.Name = name
	-- Always loaded on every client, so CCTV and teleports never show missing geometry.
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	return m
end

local map = model("Map")
local ground = model("Ground", map)
local store = model("Store", map)
local forecourt = model("Forecourt", map)
local surroundings = model("Surroundings", map)
local lobby = model("Lobby", map)
local markers = model("Markers", map)

local function apply(part, props)
	for key, value in props or {} do
		if key == "Tags" then
			for _, tag in value do
				part:AddTag(tag)
			end
		elseif key == "Attributes" then
			for name, attribute in value do
				part:SetAttribute(name, attribute)
			end
		else
			part[key] = value
		end
	end
end

-- A part from its centre and size.
local function block(parent, name: string, position, size, color, material, props)
	local part = Instance.new(if props and props.ClassName then props.ClassName else "Part")
	if props then
		props = table.clone(props)
		props.ClassName = nil
	end
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Color = color
	part.Material = material
	apply(part, props)
	part.Parent = parent
	return part
end

-- A part from its lowest and highest corners.
local function span(parent, name: string, x1, y1, z1, x2, y2, z2, color, material, props)
	return block(
		parent,
		name,
		Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2),
		Vector3.new(x2 - x1, y2 - y1, z2 - z1),
		color,
		material,
		props
	)
end

-- An invisible, non-solid position marker. Later phases read its position, facing, tag and attributes.
local function marker(tag: string, name: string, position, attributes, lookAt)
	local part = block(markers, name, position, Vector3.new(1, 1, 1), COLOR.Marker, Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Tags = { tag },
		Attributes = attributes or {},
	})
	if lookAt then
		part.CFrame = CFrame.lookAt(position, lookAt)
	end
	return part
end

--[[
	A wall along X or Z with openings.
	opening = { at = centre along the wall, width, bottom?, top, glass? }
]]
local function wall(parent, name: string, axis: string, fixed, from, to, openings, color, floorY, height)
	floorY = floorY or FLOOR_Y
	height = height or WALL_HEIGHT
	color = color or COLOR.Wall
	local top = floorY + height
	local function piece(suffix, a1, y1, a2, y2, c, m, props)
		if a2 - a1 < 0.01 or y2 - y1 < 0.01 then
			return
		end
		if axis == "X" then
			span(parent, name .. suffix, a1, y1, fixed - 0.5, a2, y2, fixed + 0.5, c, m, props)
		else
			span(parent, name .. suffix, fixed - 0.5, y1, a1, fixed + 0.5, y2, a2, c, m, props)
		end
	end
	table.sort(openings, function(a, b)
		return a.at < b.at
	end)
	local cursor = from
	for _, o in openings do
		local left, right = o.at - o.width / 2, o.at + o.width / 2
		local bottom, head = floorY + (o.bottom or 0), floorY + o.top
		piece("", cursor, floorY, left, top, color, Material.Concrete)
		piece("Sill", left, floorY, right, bottom, color, Material.Concrete)
		piece("Header", left, head, right, top, color, Material.Concrete)
		if o.glass then
			piece("Glass", left, bottom, right, head, COLOR.Glass, Material.Glass, { Transparency = 0.65 })
		end
		cursor = right
	end
	piece("", cursor, floorY, to, top, color, Material.Concrete)
end

local DOOR_WIDTH, DOOR_HEIGHT = 5, 9

-- A hinged door filling an opening in a wall that runs along X.
local function door(parent, name: string, label: string, x, z, openAngle)
	span(
		parent,
		name,
		x - DOOR_WIDTH / 2 + 0.05,
		FLOOR_Y + 0.05,
		z - 0.2,
		x + DOOR_WIDTH / 2 - 0.05,
		FLOOR_Y + DOOR_HEIGHT - 0.05,
		z + 0.2,
		COLOR.Door,
		Material.Metal,
		{
			Tags = { "Interactable", "Door" },
			Attributes = {
				Kind = "Door",
				ActionText = "Open",
				ObjectText = label,
				HingeOffset = -DOOR_WIDTH / 2,
				OpenAngle = openAngle,
				Range = 8,
			},
		}
	)
end

local function ceilingLight(parent, x, y, z, range, brightness, shadows)
	local fixture = block(
		parent,
		"LightFixture",
		Vector3.new(x, y, z),
		Vector3.new(6, 0.3, 1.2),
		COLOR.Lamp,
		Material.Neon,
		{ CanCollide = false, CastShadow = false }
	)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = COLOR.Lamp
	light.Shadows = shadows == true
	light.Parent = fixture
end

local function sign(parent, name: string, position, size, face: string, text: string, color, textColor)
	local board = block(parent, name, position, size, color, Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId[face]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.FontFace = roblox.Font.fromEnum(Enum.Font.GothamBold)
	label.TextColor3 = textColor
	label.Parent = gui
	return board
end

local function spawnPoint(parent, tag: string, name: string, x, z, faceX, faceZ)
	local pad = span(
		parent,
		name,
		x - 1.5,
		FLOOR_Y,
		z - 1.5,
		x + 1.5,
		FLOOR_Y + 0.2,
		z + 1.5,
		COLOR.Marker,
		Material.SmoothPlastic,
		{
			ClassName = "SpawnLocation",
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
			Neutral = true,
			Duration = 0,
			Tags = { tag },
		}
	)
	local y = FLOOR_Y + 0.1
	pad.CFrame = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + faceX, y, z + faceZ))
end

---------------------------------------------------------------- ground and road

span(ground, "Ground", -700, -4, -700, 700, 0, 700, COLOR.Ground, Material.Grass)
span(ground, "Lot", -80, 0, 20, 70, 0.1, 84, COLOR.Asphalt, Material.Asphalt)
span(ground, "BackLot", -40, 0, -60, 40, 0.1, -26, COLOR.Asphalt, Material.Asphalt)
span(ground, "SideLot", 36, 0, -60, 70, 0.1, 20, COLOR.Asphalt, Material.Asphalt)
span(ground, "Road", -700, 0, 84, 700, 0.1, 110, COLOR.Road, Material.Asphalt)
for x = -340, 340, 20 do
	span(ground, "RoadDash", x - 4, 0.1, 96.6, x + 4, 0.16, 97.4, COLOR.Paint, Material.SmoothPlastic, {
		CastShadow = false,
		CanCollide = false,
	})
end

---------------------------------------------------------------- store shell

local X1, X2, BACK, DIVIDER, FRONT = -36, 36, -26, -8, 20
local ROOF_Y = FLOOR_Y + WALL_HEIGHT

span(store, "Floor", X1 - 0.5, 0, BACK - 0.5, X2 + 0.5, FLOOR_Y, FRONT + 0.5, COLOR.Floor, Material.Marble)
span(store, "Roof", X1 - 1, ROOF_Y, BACK - 1, X2 + 1, ROOF_Y + 1, FRONT + 3, COLOR.Roof, Material.Concrete)
span(
	store,
	"Fascia",
	X1 - 1,
	ROOF_Y - 1.5,
	FRONT + 3,
	X2 + 1,
	ROOF_Y + 2,
	FRONT + 3.5,
	COLOR.Trim,
	Material.Metal
)
span(store, "Porch", -8, 0, FRONT + 0.5, 8, 0.3, FRONT + 6, COLOR.Floor, Material.Concrete)

wall(store, "FrontWall", "X", FRONT, X1, X2, {
	{ at = -22, width = 20, bottom = 3, top = 10, glass = true },
	{ at = 0, width = 8, top = 9.5 },
	{ at = 20, width = 20, bottom = 3, top = 10, glass = true },
})
local rearOpenings = { { at = 3, width = DOOR_WIDTH, top = DOOR_HEIGHT } }
wall(store, "BackWall", "X", BACK, X1, X2, rearOpenings)
wall(store, "WestWall", "Z", X1, BACK, FRONT, {})
wall(store, "EastWall", "Z", X2, BACK, FRONT, {})
wall(store, "Divider", "X", DIVIDER, X1, X2, {
	{ at = -23, width = DOOR_WIDTH, top = DOOR_HEIGHT },
	{ at = 3, width = DOOR_WIDTH, top = DOOR_HEIGHT },
	{ at = 26, width = DOOR_WIDTH, top = DOOR_HEIGHT },
}, COLOR.Interior)
wall(store, "StorageWall", "Z", -10, BACK, DIVIDER, {}, COLOR.Interior)
wall(store, "SecurityWall", "Z", 16, BACK, DIVIDER, {}, COLOR.Interior)

door(store, "StorageDoor", "Storage", -23, DIVIDER, 95)
door(store, "BackroomDoor", "Backroom", 3, DIVIDER, 95)
door(store, "SecurityDoor", "Security Room", 26, DIVIDER, 95)
door(store, "RearDoor", "Rear Exit", 3, BACK, 95)

sign(
	store,
	"StoreSign",
	Vector3.new(0, ROOF_Y + 3.6, FRONT + 3.2),
	Vector3.new(30, 4.5, 0.6),
	"Back",
	"LAST STOP 24/7",
	COLOR.DarkMetal,
	rgb(255, 196, 96)
)

for _, x in { -26, -8, 10, 28 } do
	for _, z in { 0, 13 } do
		-- Two of the eight cast shadows: enough for depth, cheap enough for phones.
		ceilingLight(store, x, ROOF_Y - 0.4, z, 24, 0.9, z == 13 and (x == -8 or x == 28))
	end
end
ceilingLight(store, -23, ROOF_Y - 0.4, -17, 20, 0.6)
ceilingLight(store, 3, ROOF_Y - 0.4, -17, 20, 0.6)
ceilingLight(store, 26, ROOF_Y - 0.4, -17, 18, 0.5)

---------------------------------------------------------------- store interior

-- Counter: cashier stands on the east side, customers queue on the west side.
span(store, "Counter", 20.5, FLOOR_Y, 1, 23.5, FLOOR_Y + 3.4, 13.5, COLOR.Wood, Material.Wood)
span(store, "Register", 21.2, FLOOR_Y + 3.4, 7, 22.8, FLOOR_Y + 5, 9, COLOR.DarkMetal, Material.Metal, {
	Tags = { "Register" },
})
span(
	store,
	"Handbook",
	21.4,
	FLOOR_Y + 3.4,
	2,
	22.6,
	FLOOR_Y + 3.6,
	3.6,
	COLOR.Trim,
	Material.SmoothPlastic,
	{
		Tags = { "Handbook" },
	}
)
span(store, "CounterShelf", 33.5, FLOOR_Y, 0, 35.5, FLOOR_Y + 7, 14, COLOR.Wood, Material.Wood)

-- Three double-sided shelf units plus four refrigerators: one display per MVP product.
local displayNumber = 0
local function display(name: string, x1, y1, z1, x2, y2, z2, color, material, facing)
	displayNumber += 1
	span(store, name, x1, y1, z1, x2, y2, z2, color, material, {
		Tags = { "Shelf" },
		Attributes = { DisplayId = displayNumber, Facing = facing },
	})
end
for _, x in { -24, -16, -8 } do
	span(store, "ShelfBase", x - 1.5, FLOOR_Y, -2, x + 1.5, FLOOR_Y + 1, 10, COLOR.DarkMetal, Material.Metal)
	span(store, "ShelfSpine", x - 0.2, FLOOR_Y + 1, -2, x + 0.2, FLOOR_Y + 6, 10, COLOR.Metal, Material.Metal)
	for _, y in { 2.4, 4.2, 6 } do
		span(
			store,
			"ShelfBoard",
			x - 1.5,
			FLOOR_Y + y - 0.2,
			-2,
			x + 1.5,
			FLOOR_Y + y,
			10,
			COLOR.Metal,
			Material.Metal
		)
	end
	display(
		"ShelfWest",
		x - 1.4,
		FLOOR_Y + 1,
		-1.8,
		x - 0.3,
		FLOOR_Y + 2,
		9.8,
		COLOR.Wood,
		Material.Wood,
		"West"
	)
	display(
		"ShelfEast",
		x + 0.3,
		FLOOR_Y + 1,
		-1.8,
		x + 1.4,
		FLOOR_Y + 2,
		9.8,
		COLOR.Wood,
		Material.Wood,
		"East"
	)
end
for i = 0, 3 do
	local z = -3 + i * 5
	display(
		"Refrigerator",
		-35.5,
		FLOOR_Y,
		z,
		-32.5,
		FLOOR_Y + 8.5,
		z + 4.8,
		COLOR.Metal,
		Material.Metal,
		"East"
	)
	span(
		store,
		"RefrigeratorGlass",
		-32.5,
		FLOOR_Y + 1,
		z + 0.3,
		-32.35,
		FLOOR_Y + 8,
		z + 4.5,
		COLOR.Glass,
		Material.Glass,
		{
			Transparency = 0.4,
			CanCollide = false,
		}
	)
end

-- Storage
for _, x in { -34, -30.5 } do
	span(store, "Crate", x - 1.5, FLOOR_Y, -25, x + 1.5, FLOOR_Y + 3, -22, COLOR.Wood, Material.WoodPlanks)
end
span(store, "Crate", -34, FLOOR_Y + 3, -25, -31, FLOOR_Y + 6, -22, COLOR.Wood, Material.WoodPlanks)
span(store, "StorageRack", -14, FLOOR_Y, -25, -11, FLOOR_Y + 8, -14, COLOR.Metal, Material.Metal)

-- Backroom
span(store, "Generator", 10, FLOOR_Y, -25, 15, FLOOR_Y + 5, -20, COLOR.DarkMetal, Material.DiamondPlate, {
	Tags = { "Generator" },
})
span(store, "Locker", -9.4, FLOOR_Y, -25, -6.4, FLOOR_Y + 8, -21, COLOR.Door, Material.Metal)
span(store, "BreakTable", 9, FLOOR_Y + 2.6, -14, 14, FLOOR_Y + 3, -10.5, COLOR.Wood, Material.Wood)
span(store, "BreakTableLeg", 11, FLOOR_Y, -12.75, 12, FLOOR_Y + 2.6, -11.75, COLOR.Wood, Material.Wood)

-- Security room
span(store, "SecurityDesk", 20, FLOOR_Y, -25.4, 33, FLOOR_Y + 3, -22, COLOR.DarkMetal, Material.Metal)
for i, x in { 22, 26.5, 31 } do
	span(
		store,
		"Monitor" .. i,
		x - 1.9,
		FLOOR_Y + 3.4,
		-25,
		x + 1.9,
		FLOOR_Y + 6.2,
		-24.6,
		rgb(24, 30, 34),
		Material.Glass,
		{
			Tags = if i == 2 then { "SecurityConsole" } else {},
		}
	)
end

---------------------------------------------------------------- forecourt

-- Canopy and pump island. Cars use the lane on either side of the island.
span(forecourt, "CanopyRoof", -10, 15, 35, 34, 16.5, 61, COLOR.Trim, Material.Metal)
span(forecourt, "Island", -8, 0.1, 46.5, 32, 0.6, 49.5, COLOR.Floor, Material.Concrete)
for _, x in { -6, 30 } do
	span(forecourt, "CanopyPillar", x - 0.75, 0.6, 47.25, x + 0.75, 15, 48.75, COLOR.Metal, Material.Metal)
end
for i, x in { 4, 20 } do
	span(forecourt, "FuelPump" .. i, x - 1.5, 0.6, 47, x + 1.5, 7, 49, COLOR.Trim, Material.Metal, {
		Tags = { "FuelPump" },
		Attributes = { PumpId = i },
	})
	span(
		forecourt,
		"PumpScreen",
		x - 1,
		4.4,
		46.9,
		x + 1,
		5.8,
		49.1,
		rgb(30, 36, 40),
		Material.Glass,
		{ CanCollide = false }
	)
end
for _, x in { 2, 22 } do
	for _, z in { 41, 55 } do
		ceilingLight(forecourt, x, 14.8, z, 30, 1, x == 2 and z == 41)
	end
end

-- Parking bays on the west side
for i = 0, 4 do
	local x = -72 + i * 9
	span(forecourt, "BayLine", x - 0.2, 0.1, 24, x + 0.2, 0.16, 40, COLOR.Paint, Material.SmoothPlastic, {
		CastShadow = false,
		CanCollide = false,
	})
end
for _, x in { -76, 64 } do
	span(forecourt, "LampPost", x - 0.4, 0, 61.6, x + 0.4, 18, 62.4, COLOR.DarkMetal, Material.Metal)
	ceilingLight(forecourt, x, 18.2, 62, 38, 1)
end
span(forecourt, "SignPost", 57, 0, 77.5, 58, 20, 78.5, COLOR.DarkMetal, Material.Metal)
for _, face in { "Left", "Right" } do
	local offset = if face == "Left" then -0.3 else 0.3
	sign(
		forecourt,
		"RoadSign" .. face,
		Vector3.new(57.5 + offset, 22, 78),
		Vector3.new(0.5, 7, 12),
		face,
		"LAST STOP\n24/7 FUEL",
		COLOR.DarkMetal,
		rgb(255, 196, 96)
	)
end

---------------------------------------------------------------- back lot and surroundings

ceilingLight(store, 3, 11, BACK - 1.6, 26, 0.7)
span(surroundings, "Dumpster", 14, 0.1, -36, 22, 5, -31, rgb(58, 82, 66), Material.Metal)

local function fence(x1, z1, x2, z2)
	span(
		surroundings,
		"Fence",
		x1,
		0,
		z1,
		x2,
		8,
		z2,
		COLOR.Metal,
		Material.DiamondPlate,
		{ Transparency = 0.35 }
	)
end
fence(-40, -60.2, -8, -59.8)
fence(8, -60.2, 70, -59.8)
fence(-40.2, -60, -39.8, -27)
fence(69.8, -60, 70.2, 20)
-- Closed off for a later night.
span(surroundings, "RestrictedGate", -8, 0, -60.3, 8, 9, -59.7, COLOR.DarkMetal, Material.CorrodedMetal)
sign(
	surroundings,
	"RestrictedSign",
	Vector3.new(0, 5.5, -59.5),
	Vector3.new(7, 2.6, 0.2),
	"Back",
	"NO ENTRY\nSTAFF INCLUDED",
	rgb(196, 180, 150),
	rgb(120, 30, 24)
)
span(surroundings, "OldShed", -9, 0, -96, 9, 11, -80, COLOR.Trunk, Material.WoodPlanks)

-- Highway in the distance
span(surroundings, "Highway", -600, 24, 330, 600, 27, 350, COLOR.Road, Material.Concrete)
for x = -560, 560, 80 do
	span(surroundings, "HighwayPillar", x - 4, 0, 336, x + 4, 24, 344, COLOR.Roof, Material.Concrete)
	block(
		surroundings,
		"HighwayLamp",
		Vector3.new(x + 30, 36, 340),
		Vector3.new(2, 1, 2),
		rgb(255, 190, 110),
		Material.Neon,
		{
			CanCollide = false,
			CastShadow = false,
		}
	)
end

-- Trees, placed by a fixed formula so every build is identical.
local function tree(x, z, height)
	span(
		surroundings,
		"Trunk",
		x - 0.8,
		0,
		z - 0.8,
		x + 0.8,
		height * 0.45,
		z + 0.8,
		COLOR.Trunk,
		Material.Wood
	)
	for i = 0, 2 do
		local half = height * (0.24 - i * 0.065)
		local y = height * (0.3 + i * 0.22)
		span(
			surroundings,
			"Leaves",
			x - half,
			y,
			z - half,
			x + half,
			y + height * 0.24,
			z + half,
			COLOR.Leaves,
			Material.Grass,
			{
				CanCollide = false,
				CastShadow = false,
			}
		)
	end
end
local seed = 7
local function random(low, high)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return low + (seed / 2147483648) * (high - low)
end
for i = 0, 15 do
	tree(-150 + i * 20 + random(-6, 6), random(-150, -108), random(26, 44))
	tree(-150 + i * 20 + random(-6, 6), random(132, 176), random(26, 44))
end
for i = 0, 6 do
	tree(random(-150, -100), -80 + i * 24, random(26, 44))
	tree(random(92, 150), -80 + i * 24, random(26, 44))
end

-- Invisible edges, so nobody wanders into the dark.
for _, edge in { { -92, -70, -91, 116 }, { 82, -70, 83, 116 }, { -92, -71, 83, -70 }, { -92, 115, 83, 116 } } do
	span(
		surroundings,
		"Boundary",
		edge[1],
		0,
		edge[2],
		edge[3],
		60,
		edge[4],
		COLOR.Marker,
		Material.SmoothPlastic,
		{
			Transparency = 1,
			CastShadow = false,
			CanQuery = false,
		}
	)
end

---------------------------------------------------------------- lobby: the staff bunkhouse

local L = LOBBY_Z
span(lobby, "Floor", -18.5, 0, L - 12.5, 18.5, FLOOR_Y, L + 12.5, COLOR.Wood, Material.WoodPlanks)
span(lobby, "Roof", -19, FLOOR_Y + 11, L - 13, 19, FLOOR_Y + 12, L + 13, COLOR.Roof, Material.Concrete)
wall(lobby, "NorthWall", "X", L - 12, -18, 18, {}, COLOR.Interior, FLOOR_Y, 11)
wall(lobby, "SouthWall", "X", L + 12, -18, 18, {
	{ at = 0, width = 14, bottom = 3.5, top = 8, glass = true },
}, COLOR.Interior, FLOOR_Y, 11)
wall(lobby, "WestWall", "Z", -18, L - 12, L + 12, {}, COLOR.Interior, FLOOR_Y, 11)
wall(lobby, "EastWall", "Z", 18, L - 12, L + 12, {}, COLOR.Interior, FLOOR_Y, 11)
ceilingLight(lobby, -8, FLOOR_Y + 10.6, L, 26, 0.8)
ceilingLight(lobby, 8, FLOOR_Y + 10.6, L, 26, 0.8)
for i = 0, 3 do
	local x = -15 + i * 3.2
	span(lobby, "Locker", x, FLOOR_Y, L + 9, x + 3, FLOOR_Y + 8, L + 11.5, COLOR.Door, Material.Metal)
end
span(lobby, "Bench", -15.5, FLOOR_Y + 1.4, L - 6, -13, FLOOR_Y + 2, L + 5, COLOR.Wood, Material.Wood)
span(
	lobby,
	"BenchBase",
	-14.75,
	FLOOR_Y,
	L - 5,
	-13.75,
	FLOOR_Y + 1.4,
	L + 4,
	COLOR.DarkMetal,
	Material.Metal
)
span(
	lobby,
	"TimeClock",
	-1.5,
	FLOOR_Y + 3,
	L - 11.5,
	1.5,
	FLOOR_Y + 6.5,
	L - 10.8,
	COLOR.DarkMetal,
	Material.Metal,
	{
		Tags = { "Interactable" },
		Attributes = {
			Kind = "TimeClock",
			ActionText = "Clock in or out",
			ObjectText = "Time Clock",
			Range = 9,
		},
	}
)
sign(
	lobby,
	"TimeClockSign",
	Vector3.new(0, FLOOR_Y + 8.4, L - 11.4),
	Vector3.new(12, 2.4, 0.2),
	"Back",
	"NIGHT SHIFT: CLOCK IN HERE",
	rgb(196, 180, 150),
	rgb(60, 40, 30)
)

for i = 1, 4 do
	spawnPoint(lobby, "LobbySpawn", "LobbySpawn" .. i, -7.5 + (i - 1) * 5, L + 4, 0, -1)
	spawnPoint(store, "ShiftSpawn", "ShiftSpawn" .. i, -5 + (i - 1) * 4, -12, 0, 1)
end

---------------------------------------------------------------- markers for later phases

local WALK_Y = FLOOR_Y + 1
local function waypoint(id: string, x, z, links: string)
	marker("Waypoint", "Waypoint_" .. id, Vector3.new(x, WALK_Y, z), { WaypointId = id, Links = links })
end
-- Links are listed once and apply in both directions.
waypoint("LotWest", -45, 48, "PathWest")
waypoint("LotEast", 55, 74, "PathEast")
waypoint("PathWest", -22, 30, "Front")
waypoint("PathEast", 42, 29, "Front")
waypoint("Front", 0, 28, "Entrance")
waypoint("Entrance", 0, 14, "FrontB,QueueTail")
waypoint("FrontA", -29, 14, "FrontB,AisleA")
waypoint("FrontB", -20, 14, "AisleB,FrontC")
waypoint("FrontC", -12, 14, "AisleC,Entrance")
waypoint("AisleA", -29, 4, "BackA")
waypoint("AisleB", -20, 4, "BackB")
waypoint("AisleC", -12, 4, "BackC")
waypoint("BackA", -29, -5, "BackB")
waypoint("BackB", -20, -5, "BackC")
waypoint("BackC", -12, -5, "BackD")
waypoint("BackD", 0, -5, "QueueTail")
waypoint("QueueTail", 0, 8, "")
waypoint("QueueExit", 18, 14, "Entrance")

for i = 1, 5 do
	local position = Vector3.new(18 - (i - 1) * 3.8, WALK_Y, 8)
	marker("QueueSlot", "QueueSlot" .. i, position, { Slot = i }, position + Vector3.new(1, 0, 0))
end
marker("CustomerSpawn", "CustomerSpawnWest", Vector3.new(-45, WALK_Y, 48), { WaypointId = "LotWest" })
marker("CustomerSpawn", "CustomerSpawnEast", Vector3.new(55, WALK_Y, 74), { WaypointId = "LotEast" })

-- Each pump has its own lane, driven in Order. The car stops at the node with Stop = true.
local lanes = {
	{
		{ -300, 91 },
		{ -62, 91 },
		{ -34, 60 },
		{ -26, 41 },
		{ 4, 41, true },
		{ 46, 41 },
		{ 48, 91 },
		{ 320, 91 },
	},
	{ { -300, 91 }, { -62, 91 }, { -24, 55 }, { 20, 55, true }, { 44, 60 }, { 48, 91 }, { 320, 91 } },
}
for lane, nodes in lanes do
	for i, node in nodes do
		marker("VehicleNode", `Vehicle_{lane}_{i}`, Vector3.new(node[1], 1.5, node[2]), {
			PumpId = lane,
			Order = i,
			Stop = node[3] == true,
		})
	end
end

local cameras = {
	{ "Store Floor", Vector3.new(-34, 12, 18.5), Vector3.new(0, 2, 0) },
	{ "Fuel Pumps", Vector3.new(-14, 13, 25), Vector3.new(16, 2, 50) },
	{ "Rear Exit", Vector3.new(34, 12, -28), Vector3.new(0, 1, -42) },
	{ "Parking Lot", Vector3.new(-34, 13, 24), Vector3.new(-62, 1, 58) },
}
for i, camera in cameras do
	marker("CCTVCamera", "Camera" .. i, camera[2], { CameraId = i, Label = camera[1] }, camera[3])
end

marker("HidingSpot", "HidingSpotLocker", Vector3.new(-5, WALK_Y + 1.5, -23), { Label = "Locker" })
marker(
	"HidingSpot",
	"HidingSpotStorage",
	Vector3.new(-27, WALK_Y + 1.5, -23.5),
	{ Label = "Behind the crates" }
)
marker("HidingSpot", "HidingSpotDumpster", Vector3.new(25, WALK_Y + 1.5, -33), { Label = "Dumpster" })

fs.writeDir("assets")
fs.writeFile("assets/Map.rbxm", roblox.serializeModel({ map }))
print(`Wrote assets/Map.rbxm with {#map:GetDescendants()} instances`)
