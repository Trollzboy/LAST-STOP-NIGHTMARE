--[[
	The second lighting pass on an existing assets/Map.rbxm: each place gets its own colour of light, and the
	game is told where the places are, what hangs in the air and which lamps have a visible beam.
	Nothing is moved or removed. A lamp is changed only while it still looks as the first pass left it, so
	anything restyled in Studio is left alone, and running this twice does nothing the second time.
	Run after patch-map-title:  lune run tools/patch-map-light

	What it adds, and how to change it in Studio (docs/LIGHTING.md has more):
	  LightZones  invisible boxes. Place says which look in LookConfig applies inside
	  AirZones    invisible boxes. Effect ("Mist" or "Dust") says what drifts there
	  on lamps    Shadow<Place>, with the tag PlaceShadow: from 1 to 4, this lamp casts shadows while you are
	              in that place, 1 first
	              BeamLength, BeamWidth, Moths, with the tag LampBeam: the light in the air under it
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3, Instance = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Instance
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function sameColor(a, b): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

---------------------------------------------------------------- lamps

local OLD_FLUORESCENT = Color3.fromRGB(230, 242, 234)
local OLD_BULB = Color3.fromRGB(255, 210, 156)
local OLD_SCREEN = Color3.fromRGB(150, 190, 230)
local OLD_SODIUM = Color3.fromRGB(255, 172, 92)
local OLD_CANOPY = Color3.fromRGB(224, 236, 255)
local OLD_LOBBY = Color3.fromRGB(255, 224, 184)
local OLD_COOLER = Color3.fromRGB(206, 232, 255)
local OLD_SIGN = Color3.fromRGB(255, 238, 214)

-- Warm where people belong, cold where you are on your own, sodium orange at the edges of the dark.
local COUNTER = Color3.fromRGB(255, 230, 196)
local AISLE = Color3.fromRGB(214, 240, 230)
local COOLER = Color3.fromRGB(172, 216, 255)
local HALL = Color3.fromRGB(255, 206, 150)
local STORAGE = Color3.fromRGB(244, 220, 160)
local SCREEN = Color3.fromRGB(140, 198, 208)
local SODIUM = Color3.fromRGB(255, 158, 76)
local CANOPY = Color3.fromRGB(206, 226, 255)
local LOBBY = Color3.fromRGB(255, 212, 160)
local SIGN = Color3.fromRGB(255, 212, 166)

-- x and z of the fixture, then { colour, brightness, range } before and after.
-- `shadow` is the order in which lamps get shadows in each place: never more than four at once.
local LAMPS = {
	-- Sales floor: warm over the counter, cold over the aisles
	{ 28, 13, { OLD_FLUORESCENT, 1, 24 }, { COUNTER, 1.05, 24 }, shadow = { Store = 1 } },
	{ 28, 0, { OLD_FLUORESCENT, 0.8, 24 }, { COUNTER, 0.9, 24 }, shadow = { Security = 3 } },
	{
		10,
		13,
		{ OLD_FLUORESCENT, 1, 24 },
		{ AISLE, 1, 24 },
		shadow = { Store = 2, Outside = 4, Canopy = 4 },
	},
	{ 10, 0, { OLD_FLUORESCENT, 0.9, 24 }, { AISLE, 0.9, 24 }, shadow = { Back = 3, Security = 4 } },
	{
		-8,
		13,
		{ OLD_FLUORESCENT, 1, 24 },
		{ AISLE, 1, 24 },
		shadow = { Store = 3, Outside = 3, Canopy = 3 },
	},
	{ -8, 0, { OLD_FLUORESCENT, 0.8, 24 }, { AISLE, 0.85, 24 }, shadow = { Back = 4 } },
	{ -26, 13, { OLD_FLUORESCENT, 0.9, 24 }, { AISLE, 0.85, 24 }, shadow = { Store = 4 } },
	{ -26, 0, { OLD_FLUORESCENT, 0.7, 24 }, { AISLE, 0.55, 24 } },
	-- Back rooms and rear door
	{ 3, -17, { OLD_BULB, 0.6, 20 }, { HALL, 0.68, 24 }, shadow = { Back = 1, Security = 2, Yard = 2 } },
	{ -23, -17, { OLD_BULB, 0.55, 20 }, { STORAGE, 0.8, 24 }, shadow = { Back = 2, Yard = 3 } },
	{ 26, -17, { OLD_SCREEN, 0.5, 18 }, { SCREEN, 0.75, 22 }, shadow = { Security = 1, Yard = 4 } },
	{
		3,
		-27.6,
		{ OLD_SODIUM, 1.3, 34 },
		{ SODIUM, 1.9, 44 },
		shadow = { Yard = 1 },
		beam = { 10, 9 },
		moths = true,
	},
	-- Canopy: cold, and no longer four times as bright as the store
	{
		2,
		41,
		{ OLD_CANOPY, 2, 36 },
		{ CANOPY, 1.5, 36 },
		shadow = { Canopy = 1, Outside = 1 },
		beam = { 14, 15 },
	},
	{ 22, 41, { OLD_CANOPY, 2, 36 }, { CANOPY, 1.5, 36 }, beam = { 14, 15 } },
	{ 2, 55, { OLD_CANOPY, 2, 36 }, { CANOPY, 1.5, 36 }, beam = { 14, 15 } },
	{
		22,
		55,
		{ OLD_CANOPY, 2, 36 },
		{ CANOPY, 1.5, 36 },
		shadow = { Canopy = 2, Outside = 2 },
		beam = { 14, 15 },
	},
	-- Lamp posts
	{
		64,
		62,
		{ OLD_SODIUM, 2.5, 48 },
		{ SODIUM, 2.7, 58 },
		angle = { 115, 128 },
		beam = { 17.5, 26 },
		moths = true,
	},
	{
		-76,
		62,
		{ OLD_SODIUM, 2.5, 48 },
		{ SODIUM, 2.7, 58 },
		angle = { 115, 128 },
		beam = { 17.5, 26 },
		moths = true,
	},
	-- Lobby
	{ 8, -420, { OLD_LOBBY, 0.9, 26 }, { LOBBY, 1, 28 }, shadow = { Lobby = 1 } },
	{ -8, -420, { OLD_LOBBY, 0.9, 26 }, { LOBBY, 1, 28 }, shadow = { Lobby = 2 } },
}

local function retune(light, from, to): boolean
	local isOld = sameColor(light.Color, from[1])
		and math.abs(light.Brightness - from[2]) < 0.001
		and math.abs(light.Range - from[3]) < 0.001
	if isOld then
		light.Color, light.Brightness, light.Range = to[1], to[2], to[3]
		changes += 1
	end
	return isOld
end

for _, fixture in map:GetDescendants() do
	if fixture.Name ~= "LightFixture" then
		continue
	end
	local at = fixture.CFrame.Position
	for _, lamp in LAMPS do
		if math.abs(at.X - lamp[1]) + math.abs(at.Z - lamp[2]) > 0.5 then
			continue
		end
		local from, to = lamp[3], lamp[4]
		local light = fixture:FindFirstChildOfClass("SpotLight")
			or fixture:FindFirstChildOfClass("PointLight")
		if light and retune(light, from, to) then
			if sameColor(fixture.Color, from[1]) then
				fixture.Color = to[1]
			end
			if lamp.angle and math.abs(light.Angle - lamp.angle[1]) < 0.01 then
				light.Angle = lamp.angle[2]
			end
			for place, order in lamp.shadow or {} do
				fixture:SetAttribute(`Shadow{place}`, order)
				fixture:AddTag("PlaceShadow")
			end
			if lamp.beam then
				fixture:AddTag("LampBeam")
				fixture:SetAttribute("BeamLength", lamp.beam[1])
				fixture:SetAttribute("BeamWidth", lamp.beam[2])
				fixture:SetAttribute("Moths", lamp.moths == true)
			end
		end
		-- The soft light in every direction under the canopy.
		local fill = light and light:IsA("SpotLight") and fixture:FindFirstChildOfClass("PointLight")
		if fill then
			retune(fill, { OLD_CANOPY, 0.7, 30 }, { CANOPY, 0.55, 30 })
		end
	end
end

for _, part in map:GetDescendants() do
	if part.Name == "RefrigeratorGlass" then
		local light = part:FindFirstChildOfClass("PointLight")
		if light then
			retune(light, { OLD_COOLER, 0.6, 9 }, { COOLER, 0.9, 13 })
		end
	elseif part.Name == "SignGlow" then
		local light = part:FindFirstChildOfClass("PointLight")
		if light then
			retune(light, { OLD_SIGN, 0.9, 30 }, { SIGN, 1, 30 })
		end
	elseif part:HasTag("EmergencyLight") then -- reaches the counter and the coolers now
		local light = part:FindFirstChildOfClass("PointLight")
		if light and math.abs(light.Range - 28) < 0.001 then
			light.Range = 40
			changes += 1
		end
	end
end

---------------------------------------------------------------- places and air

local function group(name: string)
	local model = map:FindFirstChild(name)
	if not model then
		model = Instance.new("Model") -- a model, so that it can be kept loaded wherever the player is
		model.Name = name
		model.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
		model.Parent = map
		changes += 1
	end
	return model
end

local function box(parent, name: string, low, high, tag: string, attribute: string, value: string)
	if parent:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = high - low
	part.CFrame = CFrame.new((low + high) / 2)
	part:SetAttribute(attribute, value)
	part:AddTag(tag)
	part.Parent = parent
	changes += 1
end

local zones = group("LightZones")
for _, zone in
	{
		{ "Store", Vector3.new(-36, 0, -8), Vector3.new(36, 14, 20) },
		{ "Back", Vector3.new(-36, 0, -26), Vector3.new(16, 14, -8) },
		{ "Security", Vector3.new(16, 0, -26), Vector3.new(36, 14, -8) },
		{ "Canopy", Vector3.new(-10, 0, 35), Vector3.new(34, 15, 61) },
		{ "Yard", Vector3.new(-40, 0, -100), Vector3.new(70, 30, -32) },
		{ "Lobby", Vector3.new(-18, 0, -432), Vector3.new(18, 12, -408) },
	}
do
	box(zones, zone[1], zone[2], zone[3], "LightZone", "Place", zone[1])
end

local air = group("AirZones")
for _, zone in
	{
		{ "MistWest", "Mist", Vector3.new(-80, 0.2, 26), Vector3.new(-24, 2.2, 82) },
		{ "MistEast", "Mist", Vector3.new(42, 0.2, 26), Vector3.new(74, 2.2, 82) },
		{ "MistRoad", "Mist", Vector3.new(-90, 0.2, 86), Vector3.new(90, 2.2, 124) },
		{ "MistYard", "Mist", Vector3.new(-38, 0.2, -58), Vector3.new(66, 2.2, -36) },
		{ "MistGate", "Mist", Vector3.new(-34, 0.2, -98), Vector3.new(34, 2.2, -64) },
		{ "DustStore", "Dust", Vector3.new(-34, 2, -6), Vector3.new(34, 11, 18) },
		{ "DustBack", "Dust", Vector3.new(-34, 2, -25), Vector3.new(34, 11, -9) },
		{ "DustLobby", "Dust", Vector3.new(-16, 2, -430), Vector3.new(16, 10, -410) },
	}
do
	box(air, zone[1], zone[3], zone[4], "AirZone", "Effect", zone[2])
end

if changes == 0 then
	print("Nothing to do: the map already has the new light")
else
	fs.writeFile(PATH, roblox.serializeModel({ map }))
	print(`Changed or added {changes} things in {PATH}`)
end
