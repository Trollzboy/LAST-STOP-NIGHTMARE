--[[
	Marks where the three ghosts can stand, and the two things players can use to wake one of them (docs/CAST.md).
	Everything is unseen and in the folder Ghosts, so deleting that folder takes all of it away again. Only the node in
	front of the storage door is with the others, in HuntNodes. Nothing that was there before is changed, and running
	this twice does nothing the second time.
	Run after patch-map-motel:  lune run tools/patch-map-ghosts

	GhostSpot, with the attribute Who: a name in GhostConfig.Kinds. Feet on the ground. The mechanic looks along the
	front of the part (-Z); the others turn to whoever is there.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local folder = map:FindFirstChild("Ghosts")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Ghosts"
	folder.Parent = map
	changes += 1
end

local function add(
	name: string,
	size: any,
	where: any,
	tag: string,
	attributes: { [string]: any },
	home: any?
)
	if (home or folder):FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = where
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part:AddTag(tag)
	for key, value in attributes do
		part:SetAttribute(key, value)
	end
	part.Parent = home or folder
	changes += 1
end

local GROUND, WALK = 0.1, 0.3 -- the lot, and the walk along the motel
local SPOTS = {
	-- The ends of the walk, the far line of the lot, and the edges of the light
	LateCheckout = {
		{ -87, WALK, 14.8, 90 },
		{ -90, GROUND, 24, 60 },
		{ -72, GROUND, 58, 0 },
		{ -84, GROUND, 70, 30 },
		{ -56, GROUND, 73, 0 },
		{ -34, GROUND, 76, 0 },
		{ -8, GROUND, 79, 0 },
		{ 22, GROUND, 79, 0 },
		{ 66, GROUND, 66, -30 },
		{ 76, GROUND, 40, -90 },
		{ 77, GROUND, 6, -90 },
		{ 60, GROUND, -28, 180 },
	},
	-- Doorways and dark corners
	Vacancy = {
		{ -85.9, WALK, 13.1, 90 },
		{ -78.9, WALK, 13.1, 90 },
		{ -64.9, WALK, 13.1, 90 },
		{ -44.2, GROUND, 4, 0 },
		{ -44, GROUND, -13, 0 },
		{ -82, GROUND, -9, 180 },
		{ -58, GROUND, -9, 180 },
		{ -20, GROUND, -33, 90 },
		{ 25, GROUND, -36, 90 },
		{ 42.5, GROUND, 9, 90 },
		{ 34, GROUND, 24, 90 },
		{ -38.4, GROUND, 25, -90 },
	},
	-- Beside something that is as high as he is when he crouches
	BayThree = {
		{ -23.4, GROUND, -30, 200 },
		{ -7, GROUND, -30.5, 160 },
		{ 12.6, GROUND, -35, 150 },
		{ 24, GROUND, -33.5, 200 },
		{ -30.4, GROUND, -50, 230 },
		{ -38.4, GROUND, -36, 230 },
		{ 41.8, GROUND, 11, 250 },
		{ 39.4, GROUND, -16, 250 },
		{ -8.2, GROUND, 47, 70 },
		{ 32.2, GROUND, 49, 290 },
		{ 7, GROUND, 48.6, 250 },
		{ 17, GROUND, 47.2, 100 },
		{ 28, GROUND, 47, 20 },
		{ -43.6, GROUND, 10.5, 180 },
	},
}
for who, list in SPOTS do
	for i, spot in list do
		local where = CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, math.rad(spot[4]), 0)
		add(`{who}{i}`, Vector3.new(0.4, 0.4, 0.4), where, "GhostSpot", { Who = who })
	end
end

add("GuestBook", Vector3.new(1.5, 0.3, 1.1), CFrame.new(-54.8, 3.98, 3.5), "Interactable", {
	Kind = "GuestBook",
	ActionText = "Read it",
	ObjectText = "Guest book",
	Range = 7,
	SecondKey = true, -- Arthur stands right behind it
})
add("Room14", Vector3.new(2.6, 3, 0.4), CFrame.new(-85.9, 4.2, 12.3), "Interactable", {
	Kind = "Room14",
	ActionText = "Knock",
	ObjectText = "Room 14",
	Range = 7,
})

-- Without it the only way into the storage room led through a shelf.
add("StorageDoor", Vector3.new(1, 1, 1), CFrame.new(-23, 3.2, -5), "HuntNode", {}, map.HuntNodes)

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
