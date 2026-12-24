--[[
	Lighting and materials pass on an existing assets/Map.rbxm. Nothing moves and nothing is removed.
	Only parts and lights that still have their original look are changed, so anything restyled in Studio
	is left alone, and running it twice does nothing the second time.
	Run after patch-map-phase2:  lune run tools/patch-map-look
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3, Enum = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function sameColor(a, b): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

---------------------------------------------------------------- materials

-- { part names, original material and colour, new material and colour }
local REPAINT = {
	{
		"BackWall BackWallHeader EastWall WestWall FrontWall FrontWallHeader FrontWallSill",
		{ "Concrete", 176, 168, 150 },
		{ "Brick", 150, 143, 128 }, -- painted block, inside and out
	},
	{
		"Divider DividerHeader SecurityWall StorageWall",
		{ "Concrete", 196, 194, 184 },
		{ "Plaster", 172, 168, 152 },
	},
	{ -- the lobby
		"EastWall WestWall NorthWall SouthWall SouthWallHeader SouthWallSill",
		{ "Concrete", 196, 194, 184 },
		{ "Plaster", 158, 160, 148 },
	},
	{ "Floor", { "Marble", 166, 164, 156 }, { "CeramicTiles", 150, 148, 140 } },
	{ "Floor", { "WoodPlanks", 124, 92, 64 }, { "WoodPlanks", 92, 68, 48 } },
	{
		"Counter CounterShelf BreakTable BreakTableLeg Bench",
		{ "Wood", 124, 92, 64 },
		{ "Wood", 96, 70, 48 },
	},
	{ "ShelfEast ShelfWest", { "Wood", 124, 92, 64 }, { "Cardboard", 140, 108, 76 } },
	{ "CanopyRoof Fascia FuelPump1 FuelPump2", { "Metal", 150, 62, 48 }, { "Metal", 126, 50, 40 } },
	{ "Island Porch", { "Concrete", 166, 164, 156 }, { "Pavement", 138, 136, 130 } },
	{ "BayLine RoadDash", { "SmoothPlastic", 206, 200, 170 }, { "Concrete", 166, 160, 134 } }, -- worn paint
	{ "Lot BackLot SideLot", { "Asphalt", 62, 63, 68 }, { "Asphalt", 46, 47, 51 } },
	{ "Road", { "Asphalt", 48, 49, 54 }, { "Asphalt", 38, 39, 43 } },
	{ "Ground", { "Grass", 58, 66, 52 }, { "LeafyGrass", 46, 54, 40 } },
	{ "Leaves", { "Grass", 36, 52, 42 }, { "LeafyGrass", 30, 42, 32 } },
	{ "Dumpster", { "Metal", 58, 82, 66 }, { "CorrodedMetal", 62, 86, 70 } },
	{ "RearDoor", { "Metal", 92, 104, 112 }, { "CorrodedMetal", 96, 104, 108 } },
	{ "SignPost", { "Metal", 66, 69, 76 }, { "CorrodedMetal", 84, 84, 88 } },
}

local rules = {}
for _, rule in REPAINT do
	for name in rule[1]:gmatch("%S+") do
		rules[name] = rules[name] or {}
		table.insert(rules[name], rule)
	end
end
for _, part in map:GetDescendants() do
	for _, rule in rules[part.Name] or {} do
		local from, to = rule[2], rule[3]
		if
			part:IsA("BasePart")
			and part.Material.Name == from[1]
			and sameColor(part.Color, Color3.fromRGB(from[2], from[3], from[4]))
		then
			part.Material = Enum.Material[to[1]]
			part.Color = Color3.fromRGB(to[2], to[3], to[4])
			changes += 1
			break
		end
	end
end

---------------------------------------------------------------- lights

local FLUORESCENT = Color3.fromRGB(230, 242, 234)
local BULB = Color3.fromRGB(255, 210, 156)
local SCREEN_GLOW = Color3.fromRGB(150, 190, 230)
local SODIUM = Color3.fromRGB(255, 172, 92)
local CANOPY = Color3.fromRGB(224, 236, 255)
local LOBBY = Color3.fromRGB(255, 224, 184)

-- Found by where the fixture hangs. `angle` turns the light into a cone pointing down, and `fill` adds a
-- soft light in every direction, so the canopy and storefront do not vanish into the dark.
local LIGHTS = {
	-- Sales floor
	{ x = 28, z = 13, color = FLUORESCENT, brightness = 1, range = 24, shadows = true },
	{ x = 28, z = 0, color = FLUORESCENT, brightness = 0.8, range = 24 },
	{ x = 10, z = 13, color = FLUORESCENT, brightness = 1, range = 24 },
	{ x = 10, z = 0, color = FLUORESCENT, brightness = 0.9, range = 24 },
	{ x = -8, z = 13, color = FLUORESCENT, brightness = 1, range = 24, shadows = true },
	{ x = -8, z = 0, color = FLUORESCENT, brightness = 0.8, range = 24 },
	{ x = -26, z = 13, color = FLUORESCENT, brightness = 0.9, range = 24 },
	{ x = -26, z = 0, color = FLUORESCENT, brightness = 0.7, range = 24, flicker = 1 },
	-- Back rooms and rear door
	{ x = 3, z = -17, color = BULB, brightness = 0.6, range = 20, flicker = 2 },
	{ x = -23, z = -17, color = BULB, brightness = 0.55, range = 20 },
	{ x = 26, z = -17, color = SCREEN_GLOW, brightness = 0.5, range = 18 },
	{ x = 3, z = -27.6, color = SODIUM, brightness = 1.3, range = 34, shadows = true },
	-- Canopy
	{ x = 2, z = 41, color = CANOPY, brightness = 2, range = 36, angle = 130, shadows = true, fill = 0.7 },
	{ x = 22, z = 41, color = CANOPY, brightness = 2, range = 36, angle = 130, fill = 0.7 },
	{ x = 2, z = 55, color = CANOPY, brightness = 2, range = 36, angle = 130 },
	{ x = 22, z = 55, color = CANOPY, brightness = 2, range = 36, angle = 130, flicker = 3 },
	-- Lamp posts
	{ x = 64, z = 62, color = SODIUM, brightness = 2.5, range = 48, angle = 115 },
	{ x = -76, z = 62, color = SODIUM, brightness = 2.5, range = 48, angle = 115, flicker = 4 },
	-- Lobby
	{ x = 8, z = -420, color = LOBBY, brightness = 0.9, range = 26 },
	{ x = -8, z = -420, color = LOBBY, brightness = 0.9, range = 26 },
}
local ORIGINAL_LIGHT = Color3.fromRGB(255, 244, 214)

local function addGlow(part, color, brightness: number, range: number)
	local light = roblox.Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = part
	changes += 1
end

local fixtures = {}
for _, instance in map:GetDescendants() do
	if instance.Name == "LightFixture" then
		table.insert(fixtures, instance)
	end
end
for _, fixture in fixtures do
	local old = fixture:FindFirstChildOfClass("PointLight")
	if not old or not sameColor(old.Color, ORIGINAL_LIGHT) then
		continue
	end
	for _, look in LIGHTS do
		local at = fixture.CFrame.Position
		if math.abs(at.X - look.x) + math.abs(at.Z - look.z) < 0.5 then
			local light = old
			if look.angle then
				light = roblox.Instance.new("SpotLight")
				light.Face = Enum.NormalId.Bottom
				light.Angle = look.angle
				light.Parent = fixture
				old:Destroy()
			end
			light.Color = look.color
			light.Brightness = look.brightness
			light.Range = look.range
			light.Shadows = look.shadows == true
			fixture.Color = look.color
			if look.fill then
				addGlow(fixture, look.color, look.fill, 30)
			end
			if look.flicker then
				fixture:AddTag("FlickerLight")
				fixture:SetAttribute("FlickerId", look.flicker)
			end
			changes += 1
		end
	end
end

-- The refrigerators glow.
for _, glass in map:GetDescendants() do
	if glass.Name == "RefrigeratorGlass" and not glass:FindFirstChildOfClass("PointLight") then
		addGlow(glass, Color3.fromRGB(206, 232, 255), 0.6, 9)
	end
end

-- The store sign lights the storefront. The light hangs in front, or it would not reach the trim.
local storeSign = map:FindFirstChild("StoreSign", true)
if storeSign and not storeSign:FindFirstChild("SignGlow") then
	local mount = roblox.Instance.new("Attachment")
	mount.Name = "SignGlow"
	mount.CFrame = CFrame.new(0, -2, 3)
	mount.Parent = storeSign
	addGlow(mount, Color3.fromRGB(255, 238, 214), 0.9, 30)
end

-- Station signs are lit from inside. The warning sign out back is not.
for name, look in
	{ StoreSign = { 0, 2 }, RoadSignLeft = { 0, 2 }, RoadSignRight = { 0, 2 }, RestrictedSign = { 1, 1 } }
do
	local sign = map:FindFirstChild(name, true)
	local gui = sign and sign:FindFirstChildOfClass("SurfaceGui")
	if gui and math.abs(gui.LightInfluence - 0.2) < 0.01 then
		gui.LightInfluence, gui.Brightness = look[1], look[2]
		changes += 1
	end
end

---------------------------------------------------------------- wear and weather

if not map:FindFirstChild("Decor") then
	local decor = roblox.Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map

	local function decoration(name: string, cframe, size, material, color)
		local part = roblox.Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = cframe
		part.Size = size
		part.Material = material
		part.Color = color
		part.Parent = decor
		changes += 1
		return part
	end

	decoration(
		"Ceiling",
		CFrame.new(0, 13.4, -3),
		Vector3.new(71, 0.2, 45),
		Enum.Material.Plaster,
		Color3.fromRGB(128, 126, 116)
	)

	-- Puddles and oil stains: a few overlapping flat discs each. { x, z, size, is oil }
	local seed = 7
	local function roll(low: number, high: number): number
		seed = seed * 16807 % 2147483647
		return low + (high - low) * seed / 2147483647
	end
	for _, spill in
		{
			{ -16, 35, 3.2 },
			{ -27, 64, 4.2 },
			{ 40, 62, 4.6 },
			{ 50, 32, 3.4 },
			{ 9, -37, 3 },
			{ -14, -47, 4 },
			{ 4, 42.5, 1.1, true },
			{ 21, 53.5, 1.3, true },
		}
	do
		local x, z, size, isOil = spill[1], spill[2], spill[3], spill[4]
		for _ = 1, 4 do
			local width = size * roll(0.9, 1.7)
			local disc = decoration(
				if isOil then "OilStain" else "Puddle",
				CFrame.new(x + roll(-size, size) * 0.8, 0.115, z + roll(-size, size) * 0.5)
					* CFrame.Angles(0, 0, math.pi / 2),
				Vector3.new(0.04, width, width),
				Enum.Material.SmoothPlastic,
				if isOil then Color3.fromRGB(20, 19, 20) else Color3.fromRGB(30, 32, 37)
			)
			disc.Shape = Enum.PartType.Cylinder
			disc.Reflectance = if isOil then 0.06 else 0.18
		end
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes made to {PATH}`)
