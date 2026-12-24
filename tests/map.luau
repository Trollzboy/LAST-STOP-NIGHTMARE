-- Checks the saved map, so Studio edits cannot silently break the game.   Run: lune run tests/map
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local MapTags = require("../src/shared/Config/MapTags")
local Flicker = require("../src/shared/Logic/Flicker")
local ShelfLayout = require("../src/shared/Logic/ShelfLayout")
local Products = require("./load")("src/shared/Config/Products")
local case, equal = Check.case, Check.equal

local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
local parts, tagged = {}, {}
for _, instance in map:GetDescendants() do
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	end
	for _, tag in instance:GetTags() do
		tagged[tag] = tagged[tag] or {}
		table.insert(tagged[tag], instance)
	end
end

-- Whether a point, padded by `radius`, is inside a part. Handles rotated parts.
local function contains(part, point, radius: number, halfHeight: number): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local s = part.Size / 2
	return math.abs(p.X) < s.X + radius and math.abs(p.Y) < s.Y + halfHeight and math.abs(p.Z) < s.Z + radius
end

-- The first solid part a standing character (feet at floorY) would overlap.
local function blocker(x: number, floorY: number, z: number, radius: number, ignoreDoors: boolean)
	local centre = roblox.Vector3.new(x, floorY + 3.1, z)
	for _, part in parts do
		if
			part.CanCollide
			and not part:HasTag(MapTags.Boundary)
			and not (ignoreDoors and part:HasTag(MapTags.Door))
		then
			if contains(part, centre, radius, 2.4) then
				return part
			end
		end
	end
	return nil
end

case("every tag is present, and no unknown tags are used", function()
	local known = {}
	for _, tag in MapTags do
		known[tag] = true
		assert(tagged[tag], `Nothing is tagged {tag}`)
	end
	for tag in tagged do
		assert(known[tag], `Unknown tag {tag}`)
	end
end)

case("expected number of key objects", function()
	for tag, count in
		{
			LobbySpawn = 4,
			ShiftSpawn = 4,
			FuelPump = 2,
			CCTVCamera = 4,
			Shelf = 10,
			QueueSlot = 5,
			Register = 1,
			Generator = 1,
			SecurityConsole = 1,
			SupplyCrate = 1,
			AutoDoor = 2,
			Boundary = 4,
		}
	do
		equal(#tagged[tag], count, tag)
	end
end)

case("every part is anchored, and the part count suits phones", function()
	for _, part in parts do
		assert(part.Anchored, `{part:GetFullName()} is not anchored`)
	end
	assert(#parts < 1500, `{#parts} parts`)
	print(`        ({#parts} parts)`)
end)

case("lights suit phones: few in total, few with shadows", function()
	local shadows, total = 0, 0
	for _, instance in map:GetDescendants() do
		if instance:IsA("Light") then
			total += 1
			shadows += if instance.Shadows then 1 else 0
			assert(instance.Range <= 60, "Roblox caps light range at 60")
		end
	end
	assert(shadows <= 4, `{shadows} shadow lights`)
	assert(total <= 30, `{total} lights`)
end)

case("faulty lights each have their own id, and a light", function()
	local seen = {}
	for _, part in tagged[MapTags.FlickerLight] do
		local id = part:GetAttribute("FlickerId")
		assert(id and id >= 1 and id <= Flicker.MaxId and id % 1 == 0, `{part:GetFullName()}: bad FlickerId`)
		assert(not seen[id], `FlickerId {id} is used twice, so two lights would flash together`)
		seen[id] = true
		local lights = 0
		for _, child in part:GetChildren() do
			lights += if child:IsA("Light") then 1 else 0
		end
		equal(lights, 1, `lights in {part:GetFullName()}`)
	end
end)

case("decoration never gets in the way", function()
	for _, part in map.Decor:GetChildren() do
		assert(not (part.CanCollide or part.CanQuery or part.CanTouch), `{part.Name} is solid`)
	end
end)

case("spawns are clear of obstacles", function()
	for _, tag in { MapTags.LobbySpawn, MapTags.ShiftSpawn } do
		for _, pad in tagged[tag] do
			local p = pad.CFrame.Position
			local hit = blocker(p.X, p.Y, p.Z, 1.4, false)
			assert(not hit, `{pad.Name} overlaps {hit and hit:GetFullName()}`)
		end
	end
end)

case("interactables have what they need", function()
	for _, part in tagged[MapTags.Interactable] do
		assert(type(part:GetAttribute("Kind")) == "string", `{part:GetFullName()} has no Kind`)
	end
	for _, part in tagged[MapTags.Door] do
		assert(part:HasTag(MapTags.Interactable), `{part:GetFullName()} is a door but not Interactable`)
		equal(part:GetAttribute("Kind"), "Door")
		assert(math.abs(part:GetAttribute("HingeOffset")) <= part.Size.X, "hinge is on the door")
	end
end)

case("open doors do not swing into anything solid", function()
	for _, part in tagged[MapTags.Door] do
		local hinge = roblox.CFrame.new(part:GetAttribute("HingeOffset"), 0, 0)
		local swing = roblox.CFrame.Angles(0, math.rad(part:GetAttribute("OpenAngle")), 0)
		local opened = part.CFrame * hinge * swing * hinge:Inverse()
		for t = -0.3, 0.45, 0.15 do
			local offset = if part:GetAttribute("HingeOffset") < 0 then t else -t
			local point = (opened * roblox.CFrame.new(offset * part.Size.X, 0, 0)).Position
			for _, other in parts do
				if other ~= part and other.CanCollide and contains(other, point, 0, 0) then
					error(`{part.Name} opens into {other:GetFullName()}`)
				end
			end
		end
	end
end)

local points, links = {}, {}
for _, part in tagged[MapTags.Waypoint] do
	points[part:GetAttribute("WaypointId")] = part.CFrame.Position
	links[part:GetAttribute("WaypointId")] = {}
end
for _, part in tagged[MapTags.Waypoint] do
	local id = part:GetAttribute("WaypointId")
	for other in part:GetAttribute("Links"):gmatch("[^,]+") do
		assert(points[other], `Waypoint {id} links to unknown {other}`)
		links[id][other] = true
		links[other][id] = true
	end
end

case("every waypoint can be reached from every other", function()
	local seen, stack = {}, { (next(points)) }
	while #stack > 0 do
		local id = table.remove(stack)
		if not seen[id] then
			seen[id] = true
			for other in links[id] do
				table.insert(stack, other)
			end
		end
	end
	for id in points do
		assert(seen[id], `{id} is cut off`)
	end
end)

local function walkClear(from, to, label)
	local steps = math.max(1, math.ceil((to - from).Magnitude))
	for i = 0, steps do
		local p = from:Lerp(to, i / steps)
		local hit = blocker(p.X, 0.5, p.Z, 1.2, true)
		assert(not hit, `{label} is blocked by {hit and hit:GetFullName()} at {p}`)
	end
end

case("customer paths do not cross solid objects", function()
	for id, others in links do
		for other in others do
			walkClear(points[id], points[other], `{id} to {other}`)
		end
	end
end)

case("the queue is reachable, clear and evenly spaced", function()
	local slots = {}
	for _, part in tagged[MapTags.QueueSlot] do
		slots[part:GetAttribute("Slot")] = part.CFrame.Position
	end
	walkClear(points.QueueTail, slots[#slots], "tail to last slot")
	for i = 2, #slots do
		walkClear(slots[i], slots[i - 1], `slot {i}`)
		assert((slots[i] - slots[i - 1]).Magnitude >= 3, "slots too close")
	end
	walkClear(slots[1], points.QueueExit, "first slot to exit")
end)

case("player routes through every door are clear", function()
	local v = roblox.Vector3.new
	walkClear(v(3, 1, -12), v(3, 1, -5), "backroom to store")
	walkClear(v(3, 1, -12), v(3, 1, -30), "backroom to rear lot")
	walkClear(v(-23, 1, -5), v(-23, 1, -14), "store to storage")
	walkClear(v(26, 1, -5), v(26, 1, -19), "store to security room")
	walkClear(v(18, 1, 16), v(28, 1, 16.5), "around the counter")
	walkClear(v(28, 1, 16.5), v(28, 1, 8), "behind the counter")
	walkClear(v(-29, 1, 14), v(-29, 1, -5), "refrigerator aisle")
end)

case("every product has a shelf customers can reach", function()
	local seen = {}
	for _, display in tagged[MapTags.Shelf] do
		local product =
			assert(Products.ByDisplay[display:GetAttribute("DisplayId")], "display without a product")
		assert(not seen[product.Id], `{product.Name} is on two shelves`)
		seen[product.Id] = true
		-- Both ends of the area customers may pick a spot in.
		for _, roll in { 0, 0.5, 0.999 } do
			local x, z = ShelfLayout.standing(
				display.Size.X,
				display.Size.Z,
				display:GetAttribute("Facing"),
				function()
					return roll
				end
			)
			local spot = (display.CFrame * roblox.CFrame.new(x, 0, z)).Position
			spot = roblox.Vector3.new(spot.X, 1.5, spot.Z)
			local nearest, distance = nil, math.huge
			for id, position in points do
				if (position - spot).Magnitude < distance then
					nearest, distance = id, (position - spot).Magnitude
				end
			end
			walkClear(points[nearest], spot, `{nearest} to {product.Name}`)
			-- Players restocking from here must be within reach.
			assert((spot - display.CFrame.Position).Magnitude < 9, `{product.Name} is out of reach`)
		end
	end
	for _, product in Products.List do
		assert(seen[product.Id], `{product.Name} has no shelf`)
	end
end)

case("customer spawns are waypoints, outside the map edge", function()
	for _, spawn in tagged[MapTags.CustomerSpawn] do
		local at = assert(points[spawn:GetAttribute("WaypointId")], `{spawn.Name} is not at a waypoint`)
		assert(math.abs(at.X) > 110, `{spawn.Name} would let players see customers appear`)
	end
end)

case("vehicle lanes are complete and clear", function()
	local lanes, stops = {}, {}
	for _, part in tagged[MapTags.VehicleNode] do
		local lane = part:GetAttribute("PumpId")
		lanes[lane] = lanes[lane] or {}
		lanes[lane][part:GetAttribute("Order")] = part.CFrame.Position
		if part:GetAttribute("Stop") then
			assert(not stops[lane], `Lane {lane} stops twice`)
			stops[lane] = part.CFrame.Position
		end
	end
	for _, pump in tagged[MapTags.FuelPump] do
		local stop = assert(stops[pump:GetAttribute("PumpId")], `{pump.Name} has no stop`)
		assert((stop - pump.CFrame.Position).Magnitude < 12, `Cars stop too far from {pump.Name}`)
	end
	equal(#lanes, 2)
	for lane, nodes in lanes do
		for i = 2, #nodes do
			local steps = math.ceil((nodes[i] - nodes[i - 1]).Magnitude)
			for s = 0, steps do
				local p = nodes[i - 1]:Lerp(nodes[i], s / steps)
				for _, part in parts do
					if part.CanCollide and part.Transparency < 1 then
						local hit = contains(part, roblox.Vector3.new(p.X, 3, p.Z), 3.2, 1.8)
						assert(not hit, `Lane {lane} hits {part:GetFullName()} at {p}`)
					end
				end
			end
		end
	end
end)

Check.finish()
