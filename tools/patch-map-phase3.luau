--[[
	Adds what Phase 3 needs to an existing assets/Map.rbxm. Nothing existing is moved, removed or restyled:
	  - tags on the lights that go out in a blackout, and on the rear exit
	  - what players look at from each hiding place
	  - three emergency lights, off until a blackout
	  - invisible points the Attendant walks between, and the edges it appears at
	Anything already there is left alone, so running it twice does nothing the second time.
	Run after patch-map-look:  lune run tools/patch-map-phase3
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3, Instance, Enum =
	roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Instance, roblox.Enum
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function tag(part, name: string)
	if not part:HasTag(name) then
		part:AddTag(name)
		changes += 1
	end
end

---------------------------------------------------------------- the station's power

local STREET_LAMP_HEIGHT = 17 -- the lamp posts by the road are not on the station's power
for _, area in { map.Store, map.Forecourt } do
	for _, instance in area:GetDescendants() do
		if instance:IsA("Light") then
			local part = instance:FindFirstAncestorWhichIsA("BasePart")
			if part.Name == "StoreSign" or part.CFrame.Position.Y < STREET_LAMP_HEIGHT then
				tag(part, "PowerLight")
			end
		end
	end
end
for _, part in map:GetDescendants() do
	if part.Name == "RearDoor" and part:HasTag("Door") then
		tag(part, "RearDoor")
	end
end

-- What someone hiding there looks at.
local VIEWS = {
	HidingSpotLocker = Vector3.new(4, 4, -14),
	HidingSpotStorage = Vector3.new(-22, 4, -9),
	HidingSpotDumpster = Vector3.new(4, 3, -34),
}
for name, view in VIEWS do
	local spot = map:FindFirstChild(name, true)
	if not spot:GetAttribute("View") then
		spot:SetAttribute("View", view)
		changes += 1
	end
end

local EMERGENCY = {
	{ "EmergencyLightStore", Vector3.new(3, 10.6, -7.3) },
	{ "EmergencyLightEntrance", Vector3.new(0, 11.4, 19.3) },
	{ "EmergencyLightBackroom", Vector3.new(9, 10.2, -25.3) },
}
for _, spec in EMERGENCY do
	if not map.Decor:FindFirstChild(spec[1]) then
		local part = Instance.new("Part")
		part.Name = spec[1]
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Size = Vector3.new(2.2, 0.7, 0.4)
		part.CFrame = CFrame.new(spec[2])
		part.Color = Color3.fromRGB(196, 58, 40)
		part.Material = Enum.Material.Neon
		part:AddTag("EmergencyLight")
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 92, 66)
		light.Brightness = 0.9
		light.Range = 28
		light.Enabled = false
		light.Parent = part
		part.Parent = map.Decor
		changes += 1
	end
end

---------------------------------------------------------------- the Attendant's routes

local NODE_HEIGHT = 3.2 -- roughly waist height: lines between nodes must clear counters and crates
local NODES = {
	-- front lot
	{ "Front", 0, 27 },
	{ "FrontWest", -28, 28 },
	{ "FrontEast", 34, 27 },
	{ "PumpsNear", 12, 36 },
	{ "PumpsFar", 12, 60 },
	{ "LotWest", -50, 36 },
	{ "LotEast", 52, 34 },
	{ "RoadWest", -45, 66 },
	{ "RoadEast", 44, 62 },
	-- around the building
	{ "SideEast", 48, 2 },
	{ "CornerEast", 48, -36 },
	{ "RearEast", 34, -46 },
	{ "RearDumpster", 28, -30 },
	{ "RearMiddle", 8, -44 },
	{ "RearDoor", 3, -31 },
	{ "RearWest", -22, -38 },
	{ "SideWest", -52, 0 },
	{ "CornerWest", -56, -40 },
	{ "FenceEast", 76, 14 }, -- the strip behind the east fence
	{ "FenceEastRear", 76, -26 },
	-- the store
	{ "Entrance", 0, 14 },
	{ "FrontAisleA", -12, 14 },
	{ "FrontAisleB", -20, 14 },
	{ "FrontAisleC", -29, 14 },
	{ "BackAisleA", -12, -5 },
	{ "BackAisleB", -20, -5 },
	{ "BackAisleC", -29, -5 },
	{ "StoreMiddle", 12, 2 },
	{ "StoreBack", 3, -5 },
	{ "CounterBack", 28, -4 },
	{ "CounterFront", 28, 16 },
	{ "CounterStaff", 28, 8 },
	-- the back rooms
	{ "Backroom", 3, -13 },
	{ "BackroomRear", 3, -21 },
	{ "Storage", -23, -13 },
	{ "StorageRear", -27, -20 },
	{ "Security", 26, -14 },
}
local SPAWNS = {
	{ "SpawnWest", -62, 58 },
	{ "SpawnEast", 62, 44 },
	{ "SpawnRear", 14, -54 },
}
local function addNode(name: string, x: number, z: number, isSpawn: boolean)
	local folder = map:FindFirstChild("HuntNodes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "HuntNodes"
		folder.Parent = map
		changes += 1
	end
	if folder:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(x, NODE_HEIGHT, z)
	part:AddTag("HuntNode")
	if isSpawn then
		part:AddTag("HuntSpawn")
	end
	part.Parent = folder
	changes += 1
end
for _, node in NODES do
	addNode(node[1], node[2], node[3], false)
end
for _, node in SPAWNS do
	addNode(node[1], node[2], node[3], true)
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
