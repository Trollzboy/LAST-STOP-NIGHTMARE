--[[
	Adds what Phase 2 needs to an existing assets/Map.rbxm, and changes nothing else, so it is safe
	to use on a map that has been edited in Studio. Running it twice does nothing the second time.
	Run:  lune run tools/patch-map-phase2
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function all(predicate)
	local found = {}
	for _, instance in map:GetDescendants() do
		if predicate(instance) then
			table.insert(found, instance)
		end
	end
	return found
end
local function tagged(tag: string)
	return all(function(i)
		return i:HasTag(tag)
	end)
end
local function newPart(parent, name: string, cframe, size, transparency: number)
	local part = roblox.Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = cframe
	part.Size = size
	part.Transparency = transparency
	part.Parent = parent
	changes += 1
	return part
end

-- 1. The map edge gets a tag so customers can be let through it.
for _, part in
	all(function(i)
		return i.Name == "Boundary" and i:IsA("BasePart") and not i:HasTag("Boundary")
	end)
do
	part:AddTag("Boundary")
	changes += 1
end

-- 2. A supply crate in the storage room.
if #tagged("SupplyCrate") == 0 then
	local crates = all(function(i)
		return i.Name == "Crate"
	end)
	assert(#crates > 0, 'No part named "Crate" found. Tag one part "SupplyCrate" by hand.')
	-- The easternmost crate, which is the easiest to reach.
	table.sort(crates, function(a, b)
		return a.CFrame.X > b.CFrame.X
	end)
	crates[1]:AddTag("SupplyCrate")
	crates[1].Name = "SupplyCrate"
	changes += 1
end

-- 3. Sliding glass doors in front of the entrance.
if #tagged("AutoDoor") == 0 then
	for _, side in { -1, 1 } do
		local door = newPart(
			map:FindFirstChild("Store") or map,
			"EntranceDoor",
			CFrame.new(side * 2.02, 5.2, 20.65),
			Vector3.new(4, 9.3, 0.2),
			0.55
		)
		door.Color = roblox.Color3.fromRGB(150, 178, 188)
		door.Material = Enum.Material.Glass
		door:AddTag("AutoDoor")
		door:SetAttribute("SlideOffset", side * 3.8)
	end
end

-- 4. Customers now walk in from the dark along the road instead of appearing in the parking lot.
local markers = map:FindFirstChild("Markers") or map
local waypointIds = {}
for _, part in tagged("Waypoint") do
	waypointIds[part:GetAttribute("WaypointId")] = part
end
local spawns = tagged("CustomerSpawn")
for id, spec in { RoadWest = { -140, "LotWest" }, RoadEast = { 140, "LotEast" } } do
	if not waypointIds[id] then
		local position = CFrame.new(spec[1], 1.5, 79)
		local marker = newPart(markers, "Waypoint_" .. id, position, Vector3.new(1, 1, 1), 1)
		marker:AddTag("Waypoint")
		marker:SetAttribute("WaypointId", id)
		marker:SetAttribute("Links", spec[2])
		for _, spawn in spawns do
			if spawn:GetAttribute("WaypointId") == spec[2] then
				spawn:SetAttribute("WaypointId", id)
				spawn.CFrame = position
			end
		end
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes made to {PATH}`)
