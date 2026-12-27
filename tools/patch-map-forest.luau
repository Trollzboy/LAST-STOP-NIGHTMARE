--[[
	Puts an existing assets/Map.rbxm into a forest: trees that close in on the station from every side, a road
	that runs into them, broken ground, and two cars that nobody came back for.
	Nothing that is there already is moved or removed, and running this twice does nothing the second time.
	Run after patch-map-neglect:  lune run tools/patch-map-forest

	Everything is in the folder Forest, and all of it is only to be looked at: nothing is solid, and there is no
	simple shape for as long as LastStopForest.fbx is not imported. The parts are unseen and carry a prop.
	To get rid of something, set its attribute Prop to "None": deleted things come back.

	From the station outwards, each ring is cheaper than the one before it:
	  whole trees (1,300 to 1,600 triangles), bushes, ferns, stumps      where a flashlight reaches
	  Spruce      a tree painted on three crossed cards (24)             from 112 studs
	  SpruceGroup four or five of those in one mesh                      from 122 studs
	  TreeWall    forty studs of forest painted on one bent card (8)     from 150 studs
	Players cannot get beyond the parts called Boundary: x -92 to 82 and z -70 to 116.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local v = Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local forest = map:FindFirstChild("Forest")
if not forest then
	forest = Instance.new("Folder")
	forest.Name = "Forest"
	forest.Parent = map
	changes += 1
end

-- Every second one of what there is most of. Phones leave these out: see PropController.
local THINNED = { Spruce = true, SpruceGroup = true, Bush = true, Fern = true }

local function hang(name: string, prop: string, where: any, size: any?, shadow: boolean?)
	if forest:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = v(0.2, 0.2, 0.2)
	part.CFrame = where
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part:SetAttribute("Prop", prop)
	if size then
		part:SetAttribute("PropScale", if typeof(size) == "number" then v(size, size, size) else size)
	end
	if not shadow then
		part:SetAttribute("PropShadow", false)
	end
	local kind, number = name:match("^(%a+)(%d+)$")
	if THINNED[kind] and tonumber(number) % 2 == 0 then
		part:SetAttribute("PropExtra", true)
	end
	part:AddTag("Prop")
	part.Parent = forest
	changes += 1
end

local function at(x: number, y: number, z: number, turn: number?)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

-- The same numbers every time, so that running this again changes nothing.
local seed = 1989
local function dice(low: number, high: number): number
	seed = (seed * 16807) % 2147483647
	return low + (high - low) * (seed / 2147483647)
end

---------------------------------------------------------------- the ground rises

local banks: { { number } } = {} -- x, z, how big, turn
-- How high the ground is there. The sum in the brackets is swell() in tools/props/woods.py.
local function ground(x: number, z: number): number
	local top = 0
	for _, b in banks do
		local turn = math.rad(b[4])
		local dx, dz = (x - b[1]) / (20 * b[3]), (z - b[2]) / (20 * b[3])
		local u = dx * math.cos(turn) - dz * math.sin(turn)
		local w = dx * math.sin(turn) + dz * math.cos(turn)
		if math.abs(u) < 1 and math.abs(w) < 1 then
			local rise = (1 - u * u) ^ 1.5 * (1 - w * w) ^ 1.5 * (0.82 + 0.18 * math.sin(2.6 * u + 1.7 * w))
			top = math.max(top, (rise * 7 - 0.35) * b[3])
		end
	end
	return top
end

for i, b in
	{
		-- behind the station
		{ -128, -150, 1.7, 20 },
		{ -70, -158, 1.9, 75 },
		{ -12, -160, 1.6, 140 },
		{ 44, -156, 1.9, 200 },
		{ 104, -150, 1.8, 260 },
		-- east and west of it
		{ 152, -96, 1.7, 40 },
		{ 146, -34, 1.5, 100 },
		{ 156, 22, 1.7, 10 },
		{ -156, -92, 1.8, 310 },
		{ -148, -30, 1.4, 55 },
		{ -158, 24, 1.7, 170 },
		-- across the road
		{ -136, 182, 1.8, 15 },
		{ -74, 176, 1.5, 230 },
		{ -14, 186, 1.6, 95 },
		{ 108, 180, 1.7, 160 },
		{ 164, 176, 1.5, 285 },
		-- where the road goes
		{ 218, 46, 1.6, 65 },
		{ 236, 154, 1.7, 120 },
		{ -222, 44, 1.7, 215 },
		{ -232, 152, 1.6, 350 },
	}
do
	table.insert(banks, b)
	hang(`Bank{i}`, "Bank", at(b[1], 0, b[2], b[4]), b[3])
end

---------------------------------------------------------------- the wall of trees

-- { from x, from z, to x, to z }: walls of forest side by side, each a little in front of or behind the next.
local walls = 0
for _, w in
	{
		{ -160, -168, 160, -168 },
		{ -190, -198, 190, -198 },
		{ 168, -164, 168, 58 },
		{ 198, -190, 198, 40 },
		{ -170, -164, -170, 58 },
		{ -200, -190, -200, 40 },
		-- Between these two the lights of the new highway can be seen.
		{ -190, 184, -14, 184 },
		{ 72, 184, 190, 184 },
		{ -200, 212, -30, 212 },
		{ 90, 212, 200, 212 },
		-- The road runs between them until the fog has it.
		{ 172, 62, 420, 66 },
		{ 172, 136, 420, 132 },
		{ -172, 62, -420, 66 },
		{ -172, 136, -420, 132 },
	}
do
	local from, to = v(w[1], 0, w[2]), v(w[3], 0, w[4])
	local along = to - from
	local count = math.ceil(along.Magnitude / 41)
	for k = 0, count - 1 do
		walls += 1
		local p = from + along * ((k + 0.5) / count)
		local turn = math.deg(math.atan2(-along.Z, along.X)) + dice(-13, 13)
		local out = along.Unit:Cross(v(0, 1, 0)) * dice(-5, 5)
		local x, z = p.X + out.X, p.Z + out.Z
		local high = dice(0.95, 1.32)
		hang(
			`TreeWall{walls}`,
			if walls % 2 == 0 then "TreeWallA" else "TreeWallB",
			at(x, ground(x, z) * 0.6 - 0.8, z, turn),
			v(dice(1.15, 1.35) * if dice(0, 1) < 0.5 then 1 else 1.04, high, 1)
		)
	end
end

---------------------------------------------------------------- where nothing may stand

-- Whatever the game puts out there needs room: people who only stand, those who hunt, and what is there already.
local kept = {}
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") or part:FindFirstAncestor("Forest") then
		continue
	end
	local p = part.CFrame.Position
	local isMark = part:HasTag("UneaseSpot") or part:HasTag("GhostSpot") or part:HasTag("CreatureSpot")
	local prop = part:GetAttribute("Prop")
	if isMark and part:GetAttribute("Kind") ~= "Sound" then
		table.insert(kept, { p.X, p.Z, 6 })
	elseif prop == "PineA" or prop == "PineB" then
		table.insert(kept, { p.X, p.Z, 7 })
	elseif prop == "PowerPole" then
		table.insert(kept, { p.X, p.Z, 3 })
	elseif part:HasTag("TitleShot") and p.Z > 100 then
		table.insert(kept, { p.X, p.Z, 11 })
	end
end
local BOXES = { -- from x, from z, to x, to z
	{ -470, 70, 470, 112 }, -- the road, and the path of whoever comes on foot
	{ -93, -71, 83, 117 }, -- where players walk
	{ -46, 104, -14, 128 }, -- what the title screen sees of the station
	{ -34, 112, -8, 128 }, -- the bus stop
	{ 32, 114, 70, 136 }, -- the last bus
	{ -14, -98, 14, -70 }, -- the shed
	{ -100, 4, -64, 24 }, -- the motel
	{ 86, 46, 106, 72 }, -- the pickup
	{ -62, -92, -40, -70 }, -- the saloon
}
local function isFree(x: number, z: number, room: number): boolean
	for _, b in BOXES do
		if x > b[1] - room and x < b[3] + room and z > b[2] - room and z < b[4] + room then
			return false
		end
	end
	for _, k in kept do
		if (x - k[1]) ^ 2 + (z - k[2]) ^ 2 < (k[3] + room) ^ 2 then
			return false
		end
	end
	return true
end

-- Puts `count` things into the ring between two boxes around the station, as evenly as chance allows.
local MIDDLE = v(-5, 0, 23)
local function scatter(
	name: string,
	count: number,
	near: any,
	far: any,
	room: number,
	make: (any, number) -> ()
)
	local made, tries = 0, 0
	while made < count and tries < count * 60 do
		tries += 1
		local x, z = dice(-far.X, far.X), dice(-far.Z, far.Z)
		if (math.abs(x) > near.X or math.abs(z) > near.Z) and isFree(MIDDLE.X + x, MIDDLE.Z + z, room) then
			made += 1
			x, z = MIDDLE.X + x, MIDDLE.Z + z
			table.insert(kept, { x, z, room })
			make(v(x, ground(x, z), z), made)
		end
	end
	if made < count then
		print(`{name}: only {made} of {count} found room`)
	end
end

---------------------------------------------------------------- trees

-- By hand, because these are the ones a flashlight finds. { x, z, how big, turn, which }
for i, t in
	{
		{ -104, 34, 1, 20, "DeadTreeA" },
		{ -98, -20, 1.05, 200, "DeadTreeB" },
		{ -82, -82, 1.1, 80, "DeadTreeA" },
		{ -28, -84, 0.95, 150, "DeadTreeB" },
		{ 22, -86, 1.05, 310, "DeadTreeA" },
		{ 62, -80, 1.1, 30, "DeadTreeB" },
		{ 92, -56, 1, 100, "DeadTreeA" },
		{ 93, 4, 1.05, 240, "DeadTreeB" },
		{ 100, 36, 1.1, 10, "DeadTreeA" },
		{ 85, 126, 1, 130, "DeadTreeB" },
		{ 14, 122, 1.05, 60, "DeadTreeA" },
		{ -56, 124, 0.95, 280, "DeadTreeB" },
		{ -108, 122, 1.1, 170, "DeadTreeA" },
	}
do
	table.insert(kept, { t[1], t[2], 6 })
	hang(`DeadTree{i}`, t[5], at(t[1], 0, t[2], t[4]), t[3], true)
end
-- The first pines stood on trunks of plain blocks, so their middle is this far above their roots.
local ROOTS = 8.3
scatter("Pine", 16, v(93, 0, 100), v(116, 0, 124), 7, function(p, i)
	local size = dice(0.85, 1.2)
	hang(
		`Pine{i}`,
		if i % 2 == 0 then "PineA" else "PineB",
		at(p.X, p.Y + ROOTS * size - 0.3, p.Z, dice(0, 360)),
		size
	)
end)
scatter("SpruceGroup", 46, v(122, 0, 132), v(168, 0, 170), 9, function(p, i)
	hang(
		`SpruceGroup{i}`,
		if i % 2 == 0 then "SpruceGroupA" else "SpruceGroupB",
		at(p.X, p.Y - 0.8, p.Z, dice(0, 360)),
		dice(0.85, 1.2)
	)
end)
scatter("Spruce", 40, v(110, 0, 120), v(150, 0, 152), 4, function(p, i)
	local size = dice(0.75, 1.3)
	hang(
		`Spruce{i}`,
		if i % 2 == 0 then "SpruceA" else "SpruceB",
		at(p.X, p.Y - 0.5, p.Z, dice(0, 360)) * CFrame.Angles(math.rad(dice(-3, 3)), 0, math.rad(dice(-3, 3))),
		v(size * dice(0.9, 1.15), size, size)
	)
end)
-- Both sides of the road, until the fog has it.
local beside = 0
for x = 138, 310, 27 do
	for _, east in { 1, -1 } do
		for _, side in { 50, 134 } do
			beside += 1
			local out = if side < 90 then -1 else 1
			local px, pz = east * (x + dice(-7, 7)), side + out * dice(0, 8)
			hang(
				`RoadSpruce{beside}`,
				if beside % 3 == 0 then "SpruceGroupA" else "SpruceGroupB",
				at(px, ground(px, pz) - 0.8, pz, dice(0, 360)),
				dice(0.85, 1.25)
			)
		end
	end
end

---------------------------------------------------------------- below them

scatter("Stump", 7, v(89, 0, 95), v(112, 0, 118), 2, function(p, i)
	hang(`Stump{i}`, "Stump", at(p.X, p.Y, p.Z, dice(0, 360)), dice(0.7, 1.05))
end)
scatter("Bush", 34, v(89, 0, 95), v(118, 0, 122), 3, function(p, i)
	local size = dice(0.75, 1.25)
	hang(`Bush{i}`, if i % 3 == 0 then "Bush" else "BushBare", at(p.X, p.Y, p.Z, dice(0, 360)), size)
end)
scatter("Fern", 18, v(88, 0, 94), v(112, 0, 116), 2, function(p, i)
	hang(`Fern{i}`, "Fern", at(p.X, p.Y, p.Z, dice(0, 360)), dice(0.7, 1.1))
end)
for i, t in
	{
		{ -90, -76, 1, 35 },
		{ 34, -90, 0.95, 170 },
		{ 90, -30, 1, 75 },
		{ -114, 6, 1.05, 100 },
		{ -72, 128, 1, 12 },
		{ 104, 122, 0.95, 160 },
	}
do
	hang(`FallenTrunk{i}`, "FallenTrunk", at(t[1], -0.1, t[2], t[4]), t[3], true)
end

---------------------------------------------------------------- nobody came back for them

-- It left the road at night and met this tree.
hang(
	"WreckPickup",
	"WreckPickup",
	at(96, -0.1, 59, -142) * CFrame.Angles(math.rad(-2), 0, math.rad(4)),
	nil,
	true
)
hang("WreckTree", "PineB", at(101.4, ROOTS * 1.1 - 0.3, 66.9, 40), 1.1, true)
hang("WreckSaloon", "WreckSaloon", at(-51, -0.15, -81, 118) * CFrame.Angles(0, 0, math.rad(-3)), nil, true)

---------------------------------------------------------------- broken ground

-- Slabs of the first station, 1961. Older than the asphalt, and it shows. { which, x, z, turn, how big }
for i, s in
	{
		{ "BrokenSlabA", -84, 58, 88, 1 },
		{ "BrokenSlabB", -84.6, 72, 10, 0.95 },
		{ "BrokenSlabA", 77, 30, 95, 0.9 },
		{ "BrokenSlabB", 77, 14, 40, 0.95 },
		{ "BrokenSlabB", 76.6, 66, 200, 0.9 },
		{ "BrokenSlabA", -52, -40, 5, 0.9 },
		{ "BrokenSlabB", -50, -54, 120, 0.85 },
		{ "BrokenSlabB", 24, -66, 75, 0.9 },
		{ "BrokenSlabA", 60, 114.6, 2, 0.8 },
	}
do
	hang(`BrokenSlab{i}`, s[1], at(s[2], -0.06, s[3], s[4]), s[5])
end
-- The road crumbles into the ground on its far side, and the lot at its ends. { x, z, turn }
for i, e in
	{
		{ -110, 111.6, 0 },
		{ -88, 111.9, 3 },
		{ -64, 111.6, -2 },
		{ -8, 111.8, 2 },
		{ 16, 111.6, 0 },
		{ 38, 111.9, -3 },
		{ 84, 111.7, 2 },
		{ 108, 111.6, 0 },
		{ -83, 82.4, 180 },
		{ -119, 82.2, 183 },
		{ 90, 82.3, 178 },
		{ 111, 82.2, 180 },
		{ -81.6, 40, -90 },
		{ 71.4, 44, 90 },
		{ 71.6, 63, 92 },
	}
do
	hang(`LotEdge{i}`, "LotEdge", at(e[1], 0.03, e[2], e[3]))
end
-- { which, x, z, turn, how big }
for i, g in
	{
		{ "CrackWeb", -66, 38, 20, 1.2 },
		{ "CrackWeb", 58, 68, 110, 1.3 },
		{ "CrackWeb", -22, 74, 200, 1.1 },
		{ "CrackWeb", 44, -34, 300, 1.1 },
		{ "CrackWeb", -30, 96, 60, 1.3 },
		{ "CrackWeb", 46, 98, 150, 1.4 },
		{ "CrackWeb", -92, 97, 240, 1.4 },
		{ "CrackWeb", 118, 96, 330, 1.4 },
		{ "CrackWeb", 54, 2, 45, 1.1 },
		{ "Pothole", -46, 70, 30, 1 },
		{ "Pothole", 62, 40, 100, 1.15 },
		{ "Pothole", -6, 100, 170, 1.2 },
		{ "Pothole", 86, 103, 220, 1.3 },
		{ "Pothole", -62, 104, 280, 1.1 },
		{ "Pothole", 58, -26, 340, 0.9 },
		{ "Moss", -39, 14, 0, 0.8 },
		{ "Moss", -39.5, -16, 80, 1 },
		{ "Moss", 40, -16, 150, 0.8 },
		{ "Moss", 66, -52, 210, 1 },
		{ "Moss", -74, 74, 260, 1.1 },
		{ "Moss", 68, 26, 310, 1 },
		{ "Moss", -34, -56, 25, 1 },
		{ "Moss", 30, 83, 95, 1 },
		{ "Moss", -56, 83, 145, 1.1 },
		{ "LeafDrift", -72, 26, 15, 1 },
		{ "LeafDrift", 64, 56, 75, 1.1 },
		{ "LeafDrift", -40, 28, 130, 0.9 },
		{ "LeafDrift", 42, 24, 190, 0.9 },
		{ "LeafDrift", -76, 90, 250, 1.2 },
		{ "LeafDrift", 34, 106, 300, 1.2 },
		{ "LeafDrift", 64, -40, 40, 1 },
		{ "LeafDrift", -24, -52, 100, 1 },
		{ "LeafDrift", 6, 80, 160, 0.9 },
	}
do
	-- Each lies a hair higher than the one before it, so that none flickers where two meet.
	local isRoad = g[3] > 84 and g[3] < 110
	hang(
		`Ground{i}`,
		g[1],
		at(g[2], (if isRoad then 0.165 else 0.16) + i * 0.0008, g[3], g[4]),
		v(g[5], 1, g[5])
	)
end
-- The rail beside the road is older than the forest. { x, z, turn }
for i, r in
	{
		{ -128, 113.4, 180 },
		{ -144, 113.5, 180 },
		{ 116, 113.4, 180 },
		{ 132, 113.5, 180 },
		{ 148, 113.4, 180 },
	}
do
	hang(`Guardrail{i}`, "Guardrail", at(r[1], -0.1, r[2], r[3]), nil, i % 2 == 0)
end

fs.writeFile(PATH, roblox.serializeModel({ map }))
print(`{changes} changes, {#forest:GetChildren()} things`)
