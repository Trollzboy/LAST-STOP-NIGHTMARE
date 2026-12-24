--[[
	Adds what the campaign needs to an existing assets/Map.rbxm: invisible spots where the pages of the story can
	lie. Nothing existing is moved, removed or restyled. Anything already there is left alone, so running it twice
	does nothing the second time.
	Run after patch-map-props:  lune run tools/patch-map-campaign

	To add a spot in Studio: a small anchored part that is invisible and not solid, tagged PageSpot, with the
	attribute Area ("Store", "Back" or "Outside"). The page lies the way the part is turned.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local GAP = 0.05 -- from the surface
-- How to turn a page: lying on something, or pinned to a wall that faces this way.
local LYING = CFrame.Angles(0, math.rad(20), 0)
local FACING = {
	North = CFrame.Angles(math.rad(-90), 0, 0), -- the wall looks towards -Z
	South = CFrame.Angles(math.rad(90), 0, 0),
	East = CFrame.Angles(0, 0, math.rad(-90)) * CFrame.Angles(0, math.rad(90), 0),
}
local EYE = 5.2

local SPOTS = {
	{ "PageEntranceWall", "Store", Vector3.new(-9, EYE, 19.5 - GAP), FACING.North },
	{ "PageWindowWall", "Store", Vector3.new(7, EYE, 19.5 - GAP), FACING.North },
	{ "PageCoolerCorner", "Store", Vector3.new(-33.6, 0.5 + GAP, 18.1), LYING },
	{ "PageAisleWall", "Store", Vector3.new(-12, EYE, -7.5 + GAP), FACING.South },
	{ "PageOfficeWall", "Store", Vector3.new(32.5, EYE, -7.5 + GAP), FACING.South },

	{ "PageBreakTable", "Back", Vector3.new(10.2, 3.5 + GAP, -12.9), LYING },
	{ "PageBackroomWall", "Back", Vector3.new(-9.5 + GAP, EYE, -14.5), FACING.East },
	{ "PageStorageWall", "Back", Vector3.new(-31, EYE, -8.5 - GAP), FACING.North },
	{ "PageRack", "Back", Vector3.new(-15.6, 0.5 + GAP, -16), LYING },
	{ "PageSecurityWall", "Back", Vector3.new(16.5 + GAP, EYE, -14), FACING.East },

	{ "PagePillarWest", "Outside", Vector3.new(-6, EYE, 47.25 - GAP), FACING.North },
	{ "PagePillarEast", "Outside", Vector3.new(30, EYE, 47.25 - GAP), FACING.North },
	{ "PageRearWall", "Outside", Vector3.new(11, EYE, -26.5 - GAP), FACING.North },
	{ "PagePorchWall", "Outside", Vector3.new(33, EYE, 20.5 + GAP), FACING.South },
}

local folder = map:FindFirstChild("PageSpots")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "PageSpots"
	folder.Parent = map
	changes += 1
end
for _, spot in SPOTS do
	if not folder:FindFirstChild(spot[1]) then
		local part = Instance.new("Part")
		part.Name = spot[1]
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 0.1, 1.3)
		part.CFrame = CFrame.new(spot[3]) * spot[4]
		part:SetAttribute("Area", spot[2])
		part:AddTag("PageSpot")
		part.Parent = folder
		changes += 1
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
