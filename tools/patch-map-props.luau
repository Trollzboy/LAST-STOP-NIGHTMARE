--[[
	Marks which blocks of an existing assets/Map.rbxm are drawn as detailed props. Nothing is moved, removed
	or restyled: parts only get tags and attributes (see src/client/Controllers/PropController.luau), plus
	one invisible part that holds the small things on the counter.
	Without the imported props the map looks exactly as before.
	A part that already has a Prop is left alone, so changes made in Studio stay, and running it twice does
	nothing the second time. To keep a block as it is, give it the attribute Prop = "None".
	Run after patch-map-phase3:  lune run tools/patch-map-props
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

-- Invisible parts are markers for the game's code, some with the same name as the thing they mark.
local function named(area, names: string)
	local found = {}
	for _, part in area:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and table.find(names:split(" "), part.Name) then
			table.insert(found, part)
		end
	end
	return found
end

local function mark(part, prop: string, options: { [string]: any }?)
	if part:GetAttribute("Prop") then
		return
	end
	part:SetAttribute("Prop", prop)
	for name, value in options or {} do
		part:SetAttribute(name, value)
	end
	part:AddTag("Prop")
	changes += 1
end

local function cover(part, prop: string)
	if not part:GetAttribute("CoveredBy") then
		part:SetAttribute("CoveredBy", prop)
		part:AddTag("PropCover")
		changes += 1
	end
end

-- Several copies filling a length, each `long` studs unless stretched a little.
local function row(length: number, long: number, axis)
	local count = math.max(1, math.round(length / long))
	return { PropCount = count, PropStep = axis * (length / count) }, length / count / long
end

---------------------------------------------------------------- one block, one prop

for name, prop in
	{
		FuelPump1 = "FuelPump",
		FuelPump2 = "FuelPump",
		CanopyPillar = "CanopyPillar",
		LampPost = "LampPost",
		ShelfEast = "ShelfCartons",
		ShelfWest = "ShelfCartons",
		Refrigerator = "Cooler",
		Register = "Register",
		Handbook = "Handbook",
		CounterShelf = "BackShelf",
		Generator = "Generator",
		StorageRack = "Rack",
		Crate = "Crate",
		SupplyCrate = "SupplyCrate",
		BreakTable = "BreakTable",
		SecurityDesk = "SecurityDesk",
		Monitor1 = "Monitors",
		Monitor2 = "Monitors",
		Monitor3 = "Monitors",
		StorageDoor = "Door",
		BackroomDoor = "Door",
		SecurityDoor = "Door",
		RearDoor = "RearDoor",
		Dumpster = "Dumpster",
		RestrictedGate = "Gate",
		TimeClock = "TimeClock",
		Bench = "Bench",
	}
do
	for _, part in named(map, name) do
		mark(part, prop)
	end
end

-- Blocks that are part of the same thing
for name, prop in
	{
		PumpScreen = "FuelPump",
		ShelfSpine = "Shelf",
		ShelfBoard = "Shelf",
		BreakTableLeg = "BreakTable",
		BenchBase = "Bench",
	}
do
	for _, part in named(map, name) do
		cover(part, prop)
	end
end

---------------------------------------------------------------- frames around what stays visible

for _, part in named(map, "LightFixture") do
	mark(part, "LightHousing", { PropKeep = true })
end
for _, part in named(map, "DividerHeader BackWallHeader") do
	mark(part, "DoorCasing", { PropKeep = true })
end
for _, part in named(map, "EntranceDoor") do
	mark(part, "EntranceFrame", { PropKeep = true })
end
for _, part in named(map, "FrontWallGlass SouthWallGlass") do
	local options, wide = row(part.Size.X, 5, Vector3.xAxis)
	options.PropKeep = true
	if math.abs(wide - 1) > 0.01 or math.abs(part.Size.Y - 7) > 0.01 then
		options.PropScale = Vector3.new(wide, part.Size.Y / 7, 1)
	end
	mark(part, "WindowFrame", options)
end

---------------------------------------------------------------- rows

for _, part in named(map, "ShelfBase") do
	mark(part, "Shelf", (row(part.Size.Z, 4, Vector3.zAxis)))
end
for _, part in named(map, "Counter") do
	local options, wide = row(part.Size.Z, 12.5 / 3, Vector3.zAxis)
	if math.abs(wide - 1) > 0.01 then
		options.PropScale = Vector3.new(1, 1, wide)
	end
	mark(part, "Counter", options)
end
for _, part in named(map, "Island") do
	mark(part, "Island", (row(part.Size.X, 4, Vector3.xAxis)))
end
for _, part in named(map, "Fence") do
	-- The barbed wire leans outwards, away from the station.
	local isAlongX = part.Size.X > part.Size.Z
	local length = math.max(part.Size.X, part.Size.Z)
	local options, wide = row(length, 8, if isAlongX then Vector3.xAxis else Vector3.zAxis)
	local position = part.CFrame.Position
	if isAlongX then
		options.PropTurn = if position.Z > 0 then 180 else 0
	else
		options.PropTurn = if position.X > 0 then -90 else 90
	end
	options.PropScale = Vector3.new(wide, 1, 1)
	mark(part, "Fence", options)
end

---------------------------------------------------------------- turned or stretched

for _, part in named(map, "Locker") do -- the mesh is 3 wide and 2.5 deep
	if part.Size.Z > part.Size.X then
		local scale = Vector3.new(part.Size.Z / 3, part.Size.Y / 8, part.Size.X / 2.5)
		mark(part, "Locker", { PropTurn = 90, PropScale = scale })
	else
		mark(part, "Locker", { PropTurn = 180 })
	end
end

-- A tree is a trunk with three blocks of leaves above it. The meshes are 36 high, with 16.2 of that trunk.
local trunks = named(map, "Trunk")
local kinds = {}
for i, trunk in trunks do
	local size = trunk.Size.Y / 16.2
	kinds[trunk] = if i % 2 == 0 then "PineA" else "PineB"
	mark(trunk, kinds[trunk], { PropTurn = i * 137 % 360, PropScale = Vector3.new(size, size, size) })
end
for _, leaves in named(map, "Leaves") do
	local best, nearest = nil, math.huge
	for _, trunk in trunks do
		local away = trunk.CFrame.Position - leaves.CFrame.Position
		local distance = Vector3.new(away.X, 0, away.Z).Magnitude
		if distance < nearest then
			best, nearest = trunk, distance
		end
	end
	if best and nearest < 1 then
		cover(leaves, kinds[best])
	end
end

---------------------------------------------------------------- small things on the counter

if not map:FindFirstChild("CounterClutter", true) then
	local counter = map:FindFirstChild("Counter", true)
	if counter then
		local spot = Instance.new("Part")
		spot.Name = "CounterClutter"
		spot.Anchored = true
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.Transparency = 1
		spot.Size = Vector3.new(1, 1, 1)
		spot.CFrame = counter.CFrame
		spot.Parent = counter.Parent
		mark(spot, "CounterClutter")
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
