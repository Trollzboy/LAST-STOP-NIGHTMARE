--[[
	Second art pass: puts the props of LastStopDetails.fbx into an existing assets/Map.rbxm. Nothing is moved,
	removed or restyled. Some of the map's own blocks get tags and attributes; everything else goes into a new
	folder, Details, as two kinds of parts:
	  unseen, never solid   for what hangs on a wall or lies flat
	  a plain solid block   for what can be bumped into. It is hidden once its prop is there
	Whatever is already there stays as it is, so changes made in Studio are kept, and running it twice does
	nothing the second time. To get rid of something, set its attribute Prop to "None"; deleted things come back.
	Run after patch-map-props:  lune run tools/patch-map-details
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3 = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local folder = map:FindFirstChild("Details")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Details"
	folder.Parent = map
	changes += 1
end

---------------------------------------------------------------- blocks that are there already

local function named(name: string)
	local found = {}
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and part.Name == name then
			table.insert(found, part)
		end
	end
	assert(#found > 0, `The map has no {name}`)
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

for _, post in named("SignPost") do
	mark(post, "RoadSign")
end
for _, name in { "RoadSignLeft", "RoadSignRight" } do -- their lit letters stay
	for _, part in named(name) do
		cover(part, "RoadSign")
	end
end
for _, sign in named("StoreSign") do
	mark(sign, "StoreSign", { PropCount = 3, PropStep = Vector3.xAxis * 10 })
end
for _, part in named("Fascia") do
	cover(part, "RoofEdge")
end
for _, part in named("OldShed") do
	mark(part, "Shed")
end
for _, name in { "TimeClockSign", "RestrictedSign" } do
	for _, sign in named(name) do
		mark(sign, "SignBoard", { PropScale = Vector3.new(sign.Size.X / 7, sign.Size.Y / 2.4, 1) })
	end
end
for name, turn in { EmergencyLightStore = 0, EmergencyLightBackroom = 0, EmergencyLightEntrance = 180 } do
	for _, part in named(name) do
		mark(part, "EmergencyLight", { PropKeep = true, PropTurn = turn, PropShadow = false })
	end
end

---------------------------------------------------------------- new parts

local v = Vector3.new

local function at(position, turn: number?)
	return CFrame.new(position) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

local function add(name: string, cframe, size, look)
	if folder:FindFirstChild(name) then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	if look then
		part.Color = look
	else
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		part.Transparency = 1
	end
	part.Parent = folder
	changes += 1
	return part
end

local function hang(name: string, prop: string, cframe, options)
	local part = add(name, cframe, v(0.2, 0.2, 0.2))
	if part then
		mark(part, prop, options)
	end
end

-- A solid block, its underside at `position`. `origin` is where its prop goes, if not in the middle of the block.
local function block(name: string, prop: string, position, turn: number, size, look, origin)
	local part = add(name, at(position + v(0, size.Y / 2, 0), turn), size, look)
	if part and not origin then
		mark(part, prop)
	elseif part then
		cover(part, prop)
		hang(name .. "Prop", prop, at(origin, turn))
	end
end

-- The same for props that were modelled standing on their origin.
local function stand(name: string, prop: string, position, turn: number, size, look)
	block(name, prop, position, turn, size, look, position)
end

-- Several copies filling the line from one point to another, each `long` studs unless stretched a little.
local function fill(name: string, prop: string, from, to, turn: number, long: number)
	local length = (to - from).Magnitude
	local count = math.max(1, math.round(length / long))
	hang(name, prop, at((from + to) / 2, turn), {
		PropCount = count,
		PropStep = Vector3.xAxis * (length / count),
		PropScale = v(length / count / long, 1, 1),
		PropShadow = false,
	})
end

---------------------------------------------------------------- canopy

for i, z in { 38.25, 44.75, 51.25, 57.75 } do
	fill(`CanopyDeck{i}`, "CanopyDeck", v(-10, 14.99, z), v(34, 14.99, z), 0, 11)
end
-- The long sides reach around the corners.
fill("CanopyEdgeRoad", "CanopyEdge", v(-10.32, 15.75, 61), v(34.32, 15.75, 61), 0, 5.5)
fill("CanopyEdgeStore", "CanopyEdge", v(-10.32, 15.75, 35), v(34.32, 15.75, 35), 180, 5.5)
fill("CanopyEdgeEast", "CanopyEdge", v(34, 15.75, 35), v(34, 15.75, 61), 90, 5.5)
fill("CanopyEdgeWest", "CanopyEdge", v(-10, 15.75, 35), v(-10, 15.75, 61), -90, 5.5)
hang("CanopyBadgeRoad", "CanopyBadge", at(v(12, 15.75, 61.4)))
hang("CanopyBadgeStore", "CanopyBadge", at(v(12, 15.75, 34.6), 180))
hang("CanopyBadgeEast", "CanopyBadge", at(v(34.4, 15.75, 48), 90))
hang("CanopyBadgeWest", "CanopyBadge", at(v(-10.4, 15.75, 48), -90))

---------------------------------------------------------------- roof

fill("RoofEdgeWest", "RoofEdge", v(-37, 13.75, 23.25), v(-15, 13.75, 23.25), 0, 74 / 12)
fill("RoofEdgeEast", "RoofEdge", v(15, 13.75, 23.25), v(37, 13.75, 23.25), 0, 74 / 12)
fill("RoofEdgeSign", "RoofEdgeLow", v(-15, 13.75, 23.25), v(15, 13.75, 23.25), 0, 74 / 12)
fill("GutterRear", "Gutter", v(-37, 14, -27), v(37, 14, -27), 180, 6.25)
fill("GutterEast", "Gutter", v(37, 14, -27), v(37, 14, 23), 90, 6.25)
fill("GutterWest", "Gutter", v(-37, 14, -27), v(-37, 14, 23), -90, 6.25)
hang("DownpipeWest", "Downpipe", at(v(-33, 6.85, -26.5), 180))
hang("DownpipeEast", "Downpipe", at(v(31, 6.85, -26.5), 180))
hang("RoofUnitWest", "RoofUnit", at(v(-18, 16.75, -23), 180))
hang("RoofUnitEast", "RoofUnit", at(v(20, 16.75, -22.5), 180))

---------------------------------------------------------------- ceilings

local WORN = { [2] = { [3] = true }, [4] = { [1] = true, [6] = true }, [1] = { [7] = true } } -- [row][column]
for row, z in { -21, -12, -3, 6, 15 } do
	local from = 1
	for column = 1, 9 do
		local isWorn = column <= 8 and WORN[row] ~= nil and WORN[row][column]
		if isWorn or column == 9 then
			local left, right = -35.5 + (from - 1) * 8.875, -35.5 + (column - 1) * 8.875
			if right > left then
				fill(`Ceiling{row}{from}`, "CeilingPanel", v(left, 13.28, z), v(right, 13.28, z), 0, 8.875)
			end
			from = column + 1
		end
		if isWorn then
			hang(`Ceiling{row}Worn{column}`, "CeilingWorn", at(v(-35.5 + (column - 0.5) * 8.875, 13.28, z)), {
				PropShadow = false,
			})
		end
	end
end
for row = 1, 3 do
	hang(`LobbyCeiling{row}`, "CeilingPanel", at(v(0, 11.48, -431.5 + (row - 0.5) * 23 / 3)), {
		PropCount = 4,
		PropStep = Vector3.xAxis * 8.75,
		PropScale = v(8.75 / 8.875, 1, 23 / 27),
		PropShadow = false,
	})
end

---------------------------------------------------------------- walls

-- North, south, west and east sides of a room, seen from inside, with gaps for doors and what stands there.
type Room = { x: { number }, z: { number }, north: { any }?, south: { any }?, west: { any }?, east: { any }? }
local function line(name: string, prop: string, y: number, long: number, room: Room)
	local x, z = room.x, room.z
	for i, gap in room.north or { x } do
		fill(`{name}North{i}`, prop, v(gap[1], y, z[1]), v(gap[2], y, z[1]), 0, long)
	end
	for i, gap in room.south or { x } do
		fill(`{name}South{i}`, prop, v(gap[1], y, z[2]), v(gap[2], y, z[2]), 180, long)
	end
	for i, gap in room.west or { z } do
		fill(`{name}West{i}`, prop, v(x[1], y, gap[1]), v(x[1], y, gap[2]), 90, long)
	end
	for i, gap in room.east or { z } do
		fill(`{name}East{i}`, prop, v(x[2], y, gap[1]), v(x[2], y, gap[2]), -90, long)
	end
end

line("ShopWall", "WallBase", 2, 4, {
	x = { -35.5, 35.5 },
	z = { -7.5, 19.5 },
	north = { { -35.5, -25.86 }, { -20.14, 0.14 }, { 5.86, 23.14 }, { 28.86, 35.5 } },
	south = { { -35.5, -4 }, { 4, 35.5 } },
	west = { { -7.5, -3 }, { 16.8, 19.5 } }, -- the coolers stand in between
	east = { { -7.5, 0 }, { 14, 19.5 } }, -- and the shelf behind the counter
})
line("StorageWall", "Skirting", 0.75, 4, {
	x = { -35.5, -10.5 },
	z = { -25.5, -8.5 },
	south = { { -35.5, -25.86 }, { -20.14, -10.5 } },
})
line("BackroomWall", "Skirting", 0.75, 4, {
	x = { -9.5, 15.5 },
	z = { -25.5, -8.5 },
	north = { { -9.5, 0.14 }, { 5.86, 15.5 } },
	south = { { -9.5, 0.14 }, { 5.86, 15.5 } },
})
line("SecurityWall", "Skirting", 0.75, 4, {
	x = { 16.5, 35.5 },
	z = { -25.5, -8.5 },
	south = { { 16.5, 23.14 }, { 28.86, 35.5 } },
})
line("LobbyWall", "WallBase", 2, 4, { x = { -17.5, 17.5 }, z = { -431.5, -408.5 } })

for name, item in
	{
		SignStorage = { "SignStaff", v(-23, 10.9, -7.5), 0 },
		SignBackroom = { "SignStaff", v(3, 12.2, -7.5), 0 },
		SignSecurity = { "SignSecurity", v(26, 10.9, -7.5), 0 },
		ShopClock = { "WallClock", v(15.4, 9.8, -7.5), 0 },
		ShopExtinguisher = { "Extinguisher", v(7.5, 4.3, -7.5), 0 },
		PosterOwl = { "PosterOwl", v(-17.4, 7.2, -7.5), 0 },
		PosterHighway = { "PosterHighway", v(11.2, 7, -7.5), 0 },
		SignSmile = { "SignSmile", v(19.6, 7.6, -7.5), 0 },
		StaffBoard = { "Noticeboard", v(10.8, 6.5, -8.5), 180 },
		Breakers = { "BreakerBox", v(7.5, 5.7, -25.5), 0 },
		SecurityClock = { "WallClock", v(26.5, 9.6, -25.5), 0 },
		LobbyBoard = { "Noticeboard", v(11.4, 6.3, -431.5), 0 },
		LobbyPoster = { "PosterOwl", v(17.5, 6.6, -427), -90 },
		LobbyPosterWest = { "PosterHighway", v(-17.5, 7, -420.5), 90 },
	}
do
	hang(name, item[1], at(item[2], item[3]), { PropShadow = false })
end

---------------------------------------------------------------- cameras

for i = 1, 4 do
	for _, marker in named(`Camera{i}`) do
		hang(`Camera{i}Body`, "SecurityCamera", marker.CFrame)
	end
end
-- Their arms, from the back of the camera to the wall
local function arm(name: string, camera: string, wall)
	local body = named(camera)[1].CFrame
	local back = body.Position - body.LookVector * 1.12
	local length = (wall - back).Magnitude
	hang(name, "CameraArm", CFrame.lookAt((back + wall) / 2, back), { PropScale = v(1, 1, length) })
end
arm("Camera1Arm", "Camera1", v(-35.4, 12.3, 19.1))
arm("Camera2Arm", "Camera2", v(-14.9, 13.35, 23.6))
arm("Camera3Arm", "Camera3", v(35.1, 12.35, -26.6))

---------------------------------------------------------------- what stands around

local STEEL, WOOD = Color3.fromRGB(104, 106, 104), Color3.fromRGB(128, 100, 70)
local RED, WHITE = Color3.fromRGB(124, 38, 34), Color3.fromRGB(178, 178, 170)
local DARK, GREEN = Color3.fromRGB(38, 40, 44), Color3.fromRGB(58, 70, 62)
local YELLOW = Color3.fromRGB(186, 150, 44)

block("SodaMachineFront", "SodaMachine", v(-34, 0.1, 22.15), 0, v(3.7, 7.6, 3), RED)
block("SodaMachineLobby", "SodaMachine", v(15.95, 0.5, -418), -90, v(3.7, 7.6, 3), RED)
block("IceChest", "IceChest", v(-22.5, 0.1, 22.25), 0, v(5.44, 3.6, 2.7), WHITE)
block("GasCage", "PropaneCage", v(37.85, 0.1, 10), 90, v(5, 5.5, 2.6), STEEL)
block("NewsBox", "NewsBox", v(9.1, 0.1, 21.6), 0, v(1.6, 3.98, 1.5), YELLOW)
block("PayPhone", "PayPhone", v(-10.3, 3.8, 20.95), 0, v(1.9, 3.2, 0.9), DARK, v(-10.3, 5.35, 20.5))
stand("LitterPorch", "LitterBin", v(11.8, 0.1, 22.1), 0, v(1.8, 3.4, 1.8), GREEN)
stand("LitterPumps", "LitterBin", v(25.6, 0.6, 48), 0, v(1.8, 3.4, 1.8), GREEN)
stand("LitterLobby", "LitterBin", v(-16.2, 0.5, -430), 90, v(1.8, 3.4, 1.8), GREEN)
stand("WaterCoolerBackroom", "WaterCooler", v(-8.5, 0.5, -9.4), 180, v(1.3, 4.9, 1.3), WHITE)
stand("WaterCoolerLobby", "WaterCooler", v(16.4, 0.5, -430.6), 0, v(1.3, 4.9, 1.3), WHITE)
stand("BreakChairSouth", "BreakChair", v(11, 0.5, -15.7), 8, v(1.6, 3.4, 1.8), WOOD)
stand("BreakChairNorth", "BreakChair", v(12.7, 0.5, -9.6), 180, v(1.6, 3.4, 1.8), WOOD)
stand("OfficeChair", "OfficeChair", v(30.8, 0.5, -19.6), 206, v(1.9, 3.8, 1.9), DARK)
stand("MopBucket", "MopBucket", v(-11.95, 0.5, -10.2), 180, v(1.9, 1.9, 1.2), YELLOW)
stand("WetFloorSign", "WetFloorSign", v(-5.6, 0.5, 17.6), 18, v(1.2, 2.3, 1), YELLOW)
stand("PalletLoad", "PalletLoad", v(-33.4, 0.5, -16.4), 90, v(3.9, 4.2, 3.8), WOOD)
stand("PalletPile", "PalletPile", v(-20, 0.1, -28.9), 0, v(3.9, 2.7, 3.9), WOOD)
stand("Tyres", "Tyres", v(-10, 0.1, -28.5), 0, v(3, 3, 2.9), DARK)
hang("DoorMat", "FloorMat", at(v(0, 0.5, 17.2)), { PropShadow = false })

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
