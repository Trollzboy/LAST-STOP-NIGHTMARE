-- Checks the saved map, so Studio edits cannot silently break the game.   Run: lune run tests/map
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local MapTags = require("../src/shared/Config/MapTags")
local Flicker = require("../src/shared/Logic/Flicker")
local NightConfig = require("../src/shared/Config/NightConfig")
local Scenes = require("../src/shared/Logic/Scenes")
local ShelfLayout = require("../src/shared/Logic/ShelfLayout")
local PropManifest = require("./load")("src/shared/Config/PropManifest")
local Swing = require("./load")("src/shared/Logic/Swing")
local PageConfig = require("../src/shared/Config/PageConfig")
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
			CCTVCamera = 5,
			Shelf = 10,
			QueueSlot = 5,
			Register = 1,
			Generator = 1,
			SecurityConsole = 1,
			SupplyCrate = 1,
			AutoDoor = 2,
			Boundary = 4,
			Handbook = 1,
			RearDoor = 1,
			EmergencyLight = 3,
			HuntSpawn = 3,
			HidingSpot = 3,
			PageSpot = 14,
			LightZone = 10,
			AirZone = 8,
			Highway = 1,
			LampBeam = 7,
		}
	do
		equal(#tagged[tag], count, tag)
	end
end)

case("every part is anchored, and the part count suits phones", function()
	for _, part in parts do
		assert(part.Anchored, `{part:GetFullName()} is not anchored`)
	end
	-- An unseen part that nothing can touch is only a place where a model goes. It is neither drawn nor bumped into.
	local places = 0
	for _, part in parts do
		if part.Transparency >= 1 and not (part.CanCollide or part.CanQuery or part.CanTouch) then
			places += 1
		end
	end
	assert(#parts - places < 1200, `{#parts - places} parts to draw or to bump into`)
	assert(places < 1400, `{places} places`)
	print(`        ({#parts - places} parts, and {places} places for models and events)`)
end)

case("lights suit phones: few lit at once, few with shadows", function()
	local shadows, lamps = 0, {}
	for _, instance in map:GetDescendants() do
		if instance:IsA("Light") then
			table.insert(lamps, instance:FindFirstAncestorWhichIsA("BasePart"))
			shadows += if instance.Shadows then 1 else 0
			assert(instance.Range <= 60, "Roblox caps light range at 60")
		end
	end
	assert(shadows <= 4, `{shadows} shadow lights`) -- the game moves them around, but never has more
	-- A lamp that is off costs nothing: the red ones while there is power, those of another night, and those of
	-- the lobby or of the station while the camera is in the other one (LightsController)
	for night in NightConfig do
		for _, off in { MapTags.EmergencyLight, MapTags.PowerLight } do
			local lit = { Lobby = 0, Station = 0 }
			for _, part in lamps do
				local isLit = not part:HasTag(off) and Scenes.isThere(part:GetAttributes(), night, 4)
				local where = if part.CFrame.Position.Z < -300 then "Lobby" else "Station"
				lit[where] += if isLit then 1 else 0
			end
			for where, count in lit do
				assert(count <= 30, `{count} lights in the {where} on night {night} while every {off} is off`)
			end
		end
	end
	assert(#lamps <= 36, `{#lamps} lights in all`)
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

case("the boxes for light and air are invisible, in nobody's way, and always loaded", function()
	for _, name in { "LightZones", "AirZones" } do
		equal(tostring(map[name].ModelStreamingMode):match("%w+$"), "Persistent", name)
		for _, box in map[name]:GetChildren() do
			assert(box.Transparency == 1 and not box.CastShadow, box.Name)
			assert(not (box.CanCollide or box.CanQuery or box.CanTouch), `{box.Name} is solid`)
		end
	end
	local function placeOf(position): string
		for _, zone in tagged[MapTags.LightZone] do
			if contains(zone, position, 0, 0) then
				return zone:GetAttribute("Place")
			end
		end
		return "Outside"
	end
	for tag, place in
		{
			Register = "Store",
			Generator = "Back",
			SecurityConsole = "Security",
			LobbySpawn = "Lobby",
			FuelPump = "Canopy",
		}
	do
		for _, part in tagged[tag] do
			equal(placeOf(part.CFrame.Position), place, part.Name)
		end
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
		local offset, degrees = part:GetAttribute("HingeOffset"), part:GetAttribute("OpenAngle")
		for _, way in { 1, -1 } do -- it opens to both sides
			local hinge = Swing.hinge(part.Size, offset, degrees, way)
			-- Not into anything while it turns, and not into its own frame at the end.
			for turn = 5, degrees, 15 do
				local at = part.CFrame * Swing.at(hinge, math.rad(turn) * way)
				for t = -0.48, 0.48, 0.06 do
					for _, face in { -0.45, 0.45 } do
						local point =
							at:PointToWorldSpace(roblox.Vector3.new(t * part.Size.X, 0, face * part.Size.Z))
						for _, other in parts do
							if other ~= part and other.CanCollide and contains(other, point, 0, 0) then
								error(`{part.Name} at {turn} degrees goes into {other:GetFullName()}`)
							end
						end
					end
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

---------------------------------------------------------------- the campaign

case("pages: enough spots of each kind, on something, within reach and apart from other prompts", function()
	local perArea, spots = {}, tagged[MapTags.PageSpot]
	for _, spot in spots do
		local area = spot:GetAttribute("Area")
		perArea[area] = (perArea[area] or 0) + 1
		assert(spot.Transparency == 1 and not (spot.CanCollide or spot.CanQuery or spot.CanTouch), spot.Name)

		-- A sheet of paper there is not inside anything, and what holds it is right behind it.
		local at, up = spot.CFrame.Position, spot.CFrame.UpVector
		local behind, inside = false, nil
		for _, part in parts do
			if part.CanCollide and part.Transparency < 1 then
				inside = inside or (contains(part, at + up * 0.03, 0, 0) and part)
				behind = behind or contains(part, at - up * 0.1, 0, 0)
			end
		end
		assert(not inside, `{spot.Name} is inside {inside and inside:GetFullName()}`)
		assert(behind, `{spot.Name} hangs in the air`)

		-- Somewhere to stand in front of it.
		local front = if math.abs(up.Y) > 0.5 then nil else at + up * 2.5
		local canReach = false
		for angle = 0, 345, 15 do
			local a = math.rad(angle)
			local x = if front then front.X else at.X + math.cos(a) * 3
			local z = if front then front.Z else at.Z + math.sin(a) * 3
			canReach = canReach or blocker(x, 0.5, z, 1.2, false) == nil
		end
		assert(canReach, `nobody can stand at {spot.Name}`)

		-- Only one prompt for the same key is offered at a time, so they must not be on top of each other.
		for _, tag in
			{
				"Interactable",
				"Register",
				"Handbook",
				"SecurityConsole",
				"Generator",
				"SupplyCrate",
				"HidingSpot",
			}
		do
			for _, other in tagged[MapTags[tag]] do
				local gap = (other.CFrame.Position - at).Magnitude
				assert(gap > 4, `{spot.Name} is {gap} from {other.Name}`)
			end
		end
		for _, other in spots do
			assert(
				other == spot or (other.CFrame.Position - at).Magnitude > 4,
				`{spot.Name} and {other.Name}`
			)
		end
	end
	for _, page in PageConfig do
		local sameNight = 0
		for _, other in PageConfig do
			sameNight += if other.Night == page.Night and other.Area == page.Area then 1 else 0
		end
		assert((perArea[page.Area] or 0) >= sameNight + 2, `{page.Id}: too few spots of kind {page.Area}`)
	end
end)

---------------------------------------------------------------- Phase 3

-- The same test the game makes with raycasts (server/Entities/HuntMap), done with plain geometry.
local WALK_HEIGHT, HALF_WIDTH, LONGEST_LINK = 3.2, 1.1, 45
local solids = {}
for _, part in parts do
	if part.CanCollide and not part:HasTag(MapTags.Boundary) and not part:HasTag(MapTags.Door) then
		local half = part.Size / 2
		if math.abs(part.CFrame.Position.Y - WALK_HEIGHT) < half.Magnitude then
			table.insert(solids, part)
		end
	end
end
local function segmentHits(part, from, to): boolean
	local a, b = part.CFrame:PointToObjectSpace(from), part.CFrame:PointToObjectSpace(to)
	local half, enter, exit = part.Size / 2, 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, delta, limit = a[axis], b[axis] - a[axis], half[axis]
		if math.abs(delta) < 1e-6 then
			if math.abs(start) > limit then
				return false
			end
		else
			local t1, t2 = (-limit - start) / delta, (limit - start) / delta
			enter, exit = math.max(enter, math.min(t1, t2)), math.min(exit, math.max(t1, t2))
		end
	end
	return enter <= exit
end
local function huntClear(from, to): (boolean, any)
	local line = roblox.Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if line.Magnitude < 0.1 then
		return true
	end
	local side = roblox.Vector3.new(-line.Z, 0, line.X).Unit * HALF_WIDTH
	for _, offset in { roblox.Vector3.zero, side, -side } do
		local start = roblox.Vector3.new(from.X, WALK_HEIGHT, from.Z) + offset
		for _, part in solids do
			if segmentHits(part, start, start + line) then
				return false, part
			end
		end
	end
	return true
end
local nodes = {}
for _, part in tagged[MapTags.HuntNode] do
	table.insert(nodes, { name = part.Name, at = part.CFrame.Position })
end

case("the Attendant can reach every point of its map, from every place it appears", function()
	for _, node in nodes do
		equal(node.at.Y, nodes[1].at.Y, `{node.name} height`)
		local hit = blocker(node.at.X, 0.5, node.at.Z, HALF_WIDTH, true)
		assert(not hit, `{node.name} is inside {hit and hit:GetFullName()}`)
	end
	local seen, stack = {}, { nodes[1] }
	while #stack > 0 do
		local node = table.remove(stack)
		if not seen[node] then
			seen[node] = true
			for _, other in nodes do
				if (other.at - node.at).Magnitude <= LONGEST_LINK and huntClear(node.at, other.at) then
					table.insert(stack, other)
				end
			end
		end
	end
	for _, node in nodes do
		assert(seen[node], `{node.name} is cut off`)
	end
	for _, spawn in tagged[MapTags.HuntSpawn] do
		assert(spawn:HasTag(MapTags.HuntNode), `{spawn.Name} must also be a HuntNode`)
	end
end)

case("there is nowhere to stand that the Attendant cannot get to", function()
	-- Every free spot inside the map edge has a node with a clear line to it.
	local checked, lost = 0, {}
	for x = -88, 80, 4 do
		for z = -56, 112, 4 do
			local spot = roblox.Vector3.new(x, WALK_HEIGHT, z)
			if not blocker(x, 0.5, z, 1.3, true) then
				checked += 1
				local found = false
				table.sort(nodes, function(a, b)
					return (a.at - spot).Magnitude < (b.at - spot).Magnitude
				end)
				for _, node in nodes do
					if huntClear(spot, node.at) then
						found = true
						break
					end
				end
				if not found then
					table.insert(lost, `({x}, {z})`)
				end
			end
		end
	end
	assert(#lost == 0, `{#lost} of {checked} spots: {table.concat(lost, " ", 1, math.min(#lost, 60))}`)
end)

case("title: every camera shot is in the open, turned to the station, and always loaded", function()
	local shots, orders = tagged[MapTags.TitleShot], {}
	for _, shot in shots do
		local where = shot:GetFullName()
		equal(shot.Transparency, 1, where)
		assert(not shot.CanCollide and not shot.CanQuery and not shot.CanTouch, `{where} is in the way`)
		equal(tostring(shot.Parent.ModelStreamingMode):match("%w+$"), "Persistent", where)
		local order, view = shot:GetAttribute("Order"), shot:GetAttribute("FieldOfView")
		assert(order and not orders[order], `{where} has the order of another`)
		orders[order] = true
		assert(view >= 25 and view <= 70, `{where} has a field of view of {view}`)
		assert(#(shot:GetAttribute("Caption") or "") > 0, `{where} has no caption`)
		local drift = shot:GetAttribute("Drift")
		assert(drift.Magnitude > 0.3 and drift.Magnitude < 12, `{where} drifts {drift.Magnitude} studs`)
		equal(math.round(shot.CFrame.RightVector.Y * 1000), 0, `{where} is tilted`)
		-- The whole way of the camera, one second longer than a shot.
		for step = 0, 22 do
			local at = shot.CFrame * roblox.CFrame.new(drift * step / 20)
			for _, part in parts do
				assert(
					part == shot or part.Transparency >= 1 or not contains(part, at.Position, 0.3, 0.3),
					`{where} goes through {part:GetFullName()}`
				)
			end
		end
	end
end)

case("hiding places and jobs can be reached, and each hiding place is somewhere different", function()
	local inside = {}
	for _, spot in tagged[MapTags.HidingSpot] do
		assert(#spot:GetAttribute("Label") > 0, `{spot.Name} needs a Label`)
		local view = spot:GetAttribute("View")
		assert(view and (view - spot.CFrame.Position).Magnitude > 8, `{spot.Name} needs a View`)
		for _, other in inside do
			assert((other.CFrame.Position - spot.CFrame.Position).Magnitude > 15, "hiding places too close")
		end
		table.insert(inside, spot)
	end
	-- Somewhere to stand within the prompt's range of each.
	for tag, range in { HidingSpot = 8, Generator = 9, SecurityConsole = 9, Handbook = 8 } do
		for _, part in tagged[tag] do
			local at, ok = part.CFrame.Position, false
			for angle = 0, 350, 10 do
				for distance = 2, range - 1.5, 0.5 do
					local x = at.X + math.cos(math.rad(angle)) * distance
					local z = at.Z + math.sin(math.rad(angle)) * distance
					ok = ok or not blocker(x, 0.5, z, 1.2, false)
				end
			end
			assert(ok, `Nowhere to stand near {part.Name}`)
		end
	end
end)

case("a blackout turns off the station's lights and turns on the emergency ones", function()
	local out = 0
	for _, part in tagged[MapTags.PowerLight] do
		local lights = 0
		for _, instance in part:GetDescendants() do
			lights += if instance:IsA("Light") then 1 else 0
		end
		-- A sign may have nothing but its lit letters.
		local hasLetters = part:FindFirstChildWhichIsA("SurfaceGui") ~= nil
		assert(lights > 0 or hasLetters, `{part:GetFullName()} has no light`)
		assert(not part:FindFirstAncestor("Lobby"), "the lobby keeps its lights")
		out += lights
	end
	assert(out >= 20, `only {out} lights go out`)
	for _, part in tagged[MapTags.EmergencyLight] do
		equal(part:FindFirstChildOfClass("PointLight").Enabled, false, `{part.Name} starts off`)
	end
end)

case("neglect: nothing of it is in anybody's way, and only the bus shelter's lamp burns", function()
	local folder, props, lights = map.Neglect, {}, {}
	for _, thing in folder:GetDescendants() do
		if thing:IsA("Light") then
			table.insert(lights, thing.Parent.Name)
		elseif thing:IsA("BasePart") then
			local name = thing.Name
			assert(thing.Anchored, `{name} would fall`)
			assert(not (thing.CanCollide or thing.CanQuery or thing.CanTouch), `{name} is in the way`)
			local prop = thing:GetAttribute("Prop")
			if prop and prop ~= "None" then
				assert(PropManifest[prop], `{name}: there is no model "{prop}"`)
				props[prop] = (props[prop] or 0) + 1
			end
		end
	end
	equal(#lights, 1, "lamps")
	equal(lights[1], "ShelterLamp")
	assert(
		not folder.ShelterLamp:HasTag(MapTags.PowerLight),
		"no wire reaches the shelter: a blackout cannot either"
	)
	for _, prop in
		{ "BusShelter", "LastBus", "PowerPole", "TornWire", "Weeds", "StainRuns", "WindowDirt", "Crack" }
	do
		assert(props[prop], `no {prop}`)
	end
	-- Somebody leant on the window from outside, but not before the players have settled in.
	equal(folder.HandPrints:GetAttribute("FromNight"), 3)
	assert(folder.HandPrints:HasTag(MapTags.Scene), "only what has the tag Scene waits for its night")
	-- A dirty window may hide nothing: all of it is thinner than a finger and on the glass.
	for _, thing in folder:GetChildren() do
		if thing:GetAttribute("Prop") == "WindowDirt" then
			local z = math.abs(thing.CFrame.Position.Z - 20)
			assert(z < 0.7, `{thing.Name} hangs {z} studs from the window`)
		end
	end
end)

case("forest: only to look at, out of everybody's way, and cheap enough", function()
	local sizes = {}
	for _, file in fs.readDir("assets/props") do
		if file:match("^LastStop.*%.json$") then
			for name, prop in require("@lune/serde").decode("json", fs.readFile(`assets/props/{file}`)) do
				sizes[name] = prop
			end
		end
	end
	-- Whatever is flat enough to walk over may lie where people walk. Nothing else may.
	local FLAT = {
		CrackWeb = 0.1,
		Pothole = 0.1,
		Moss = 0.1,
		LeafDrift = 0.1,
		LotEdge = 0.35,
		BrokenSlabA = 0.6,
		BrokenSlabB = 0.6,
	}
	local triangles, phone, count, wrong = 0, 0, {}, {}
	for _, thing in map.Forest:GetChildren() do
		local name, prop = thing.Name, thing:GetAttribute("Prop")
		assert(thing.Anchored, `{name} would fall`)
		assert(not (thing.CanCollide or thing.CanQuery or thing.CanTouch), `{name} is in the way`)
		equal(#thing:GetChildren(), 0, `{name} carries something`)
		if prop == "None" then
			continue
		end
		local size = assert(sizes[prop], `{name}: there is no model "{prop}"`)
		count[prop] = (count[prop] or 0) + 1
		triangles += size.triangles
		phone += if thing:GetAttribute("PropExtra") then 0 else size.triangles
		local p, scale = thing.CFrame.Position, thing:GetAttribute("PropScale") or roblox.Vector3.one
		-- With both feet on the ground: neither in the air nor in up to the branches.
		local foot = p.Y + (size.middle[2] - size.size[2] / 2) * scale.Y
		assert(foot > -4, `{name} is {-foot} deep in the ground`)
		local isOnBank = false
		for _, bank in map.Forest:GetChildren() do
			if bank:GetAttribute("Prop") == "Bank" then
				local away = (bank.CFrame.Position - p) * roblox.Vector3.new(1, 0, 1)
				isOnBank = isOnBank or away.Magnitude < 28.3 * bank:GetAttribute("PropScale").X
			end
		end
		assert(isOnBank or foot < 0.2, `{name} hangs {foot} over the ground`)
		if FLAT[prop] then
			local high = p.Y + (size.middle[2] + size.size[2] / 2) * scale.Y
			assert(high <= FLAT[prop] + 0.16, `{name} stands {high} high where people walk`)
			continue
		end
		-- The road, and the way of whoever comes on foot. The trunk counts, not the branches above it.
		local isInRoad = math.abs(p.X) < 460 and p.Z > 77 and p.Z < 112
		local isInside = p.X > -92 and p.X < 82 and p.Z > -70 and p.Z < 116
		if isInRoad or isInside then
			table.insert(wrong, `{name} at {p}`)
		end
		if prop ~= "Bank" and not prop:find("^TreeWall") and prop ~= "Guardrail" then
			for _, tag in { "UneaseSpot", "GhostSpot", "CreatureSpot" } do
				for _, spot in tagged[tag] or {} do
					local gap = (spot.CFrame.Position - p) * roblox.Vector3.new(1, 0, 1)
					if gap.Magnitude < 4 and spot:GetAttribute("Kind") ~= "Sound" then
						table.insert(wrong, `{name} hides {spot.Name}`)
					end
				end
			end
		end
	end
	equal(table.concat(wrong, "\n"), "")
	for prop, least in
		{
			SpruceA = 15,
			SpruceB = 15,
			SpruceGroupA = 25,
			SpruceGroupB = 25,
			TreeWallA = 35,
			TreeWallB = 35,
			WreckSaloon = 1,
			WreckPickup = 1,
			Bank = 15,
		}
	do
		assert((count[prop] or 0) >= least, `{prop}: {count[prop]}`)
	end
	assert(triangles < 100_000, `{triangles} triangles`)
	assert(phone < triangles, "phones have as much to draw as everybody else")
	print(`      {triangles} triangles, {phone} on phones`)
end)

--[[
	Where players can get to, by walking and by jumping (7.2 studs, Roblox's normal jump): from spot to spot on a
	grid, over the tops of everything solid. Doors count as open. It does not know running jumps over a gap.
]]
local GRID, WIDE, DEEP = 0.5, 130, 440
local BODY, FOOT, TALL, JUMP = 0.8, 0.79, 4.6, 7.2
local columns: { [number]: { [number]: any } } = {}
local function column(ix: number, iz: number): any
	local row = columns[ix] or {}
	columns[ix] = row
	row[iz] = row[iz] or { blocks = {}, tops = {}, core = {} }
	return row[iz]
end

local function fillColumns()
	for _, part in parts do
		if not part.CanCollide or part:HasTag(MapTags.Door) or part:HasTag(MapTags.AutoDoor) then
			continue
		end
		local p, half = part.CFrame.Position, part.Size / 2
		local a, b, c = part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector
		local wide = math.abs(a.X) * half.X + math.abs(b.X) * half.Y + math.abs(c.X) * half.Z
		local high = math.abs(a.Y) * half.X + math.abs(b.Y) * half.Y + math.abs(c.Y) * half.Z
		local deep = math.abs(a.Z) * half.X + math.abs(b.Z) * half.Y + math.abs(c.Z) * half.Z
		local isUpright = math.abs(b.Y) > 0.999 -- only turned about its own height; others count as their outline
		local low, top = p.Y - high, p.Y + high
		-- Plain numbers from here: reading a vector a million times is slow.
		local px, pz, ax, az, cx, cz, hx, hz = p.X, p.Z, a.X, a.Z, c.X, c.Z, half.X, half.Z
		local isFence = part:HasTag(MapTags.Boundary)
		for ix = math.floor((px - wide - 1) / GRID), math.ceil((px + wide + 1) / GRID) do
			for iz = math.floor((pz - deep - 1) / GRID), math.ceil((pz + deep + 1) / GRID) do
				local dx, dz = ix * GRID - px, iz * GRID - pz
				local u, v, U, V = math.abs(dx), math.abs(dz), wide, deep
				if isUpright then
					u, v, U, V = math.abs(dx * ax + dz * az), math.abs(dx * cx + dz * cz), hx, hz
				end
				if
					u < U + BODY
					and v < V + BODY
					and math.abs(ix * GRID) <= WIDE
					and math.abs(iz * GRID) <= DEEP
				then
					local at = column(ix, iz)
					table.insert(at.blocks, { low, top })
					if u < U + 0.3 and v < V + 0.3 then
						table.insert(at.core, { low, top })
					end
					if not isFence and u < U + FOOT and v < V + FOOT then
						table.insert(at.tops, { top, low, part.Name })
					end
				end
			end
		end
	end
end

-- The heights at which someone can stand at a spot of the grid.
local function standing(ix: number, iz: number): { any }
	local at = columns[ix] and columns[ix][iz]
	if not at then
		return {}
	elseif at.spots then
		return at.spots
	end
	at.spots = {}
	for _, top in at.tops do
		local y, isFree = top[1], true
		for _, block in at.blocks do
			isFree = isFree and not (block[2] > y + 1 and block[1] < y + TALL)
		end
		for _, other in at.tops do -- something lies on it
			isFree = isFree and not (other[1] > y + 0.05 and other[1] <= y + 1 and other[2] >= y - 0.05)
		end
		for _, spot in at.spots do
			isFree = isFree and math.abs(spot.y - y) >= 0.05
		end
		if isFree then
			table.insert(at.spots, { ix = ix, iz = iz, y = y, on = top[3] })
		end
	end
	return at.spots
end

local function canClimb(from, to): boolean
	if to.y - from.y > JUMP then
		return false
	elseif to.y - from.y <= 2 then -- the legs do that
		return true
	end
	local at = columns[from.ix][from.iz]
	for _, block in at.core do
		if block[1] > from.y + 1 and block[1] < to.y + TALL then
			return false -- under a ceiling
		end
	end
	for _, block in at.blocks do
		if block[2] > to.y + 0.1 and block[1] < to.y + TALL and block[2] > from.y + 1 then
			return false
		end
	end
	return true
end

-- Every spot that can be reached from one, or (`isBack`) from which it can be reached, among `only`.
local function reach(
	start: any,
	isBack: boolean,
	only: { [any]: boolean }?
): ({ any }, { [any]: boolean }, boolean)
	local queue, seen, isOut, i = { start }, { [start] = true }, false, 1
	while queue[i] do
		local spot = queue[i]
		i += 1
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ix, iz = spot.ix + way[1], spot.iz + way[2]
			isOut = isOut or math.abs(ix * GRID) > WIDE or math.abs(iz * GRID) > DEEP
			for _, other in standing(ix, iz) do
				local isPossible = not seen[other] and (not only or only[other])
				if isPossible and (if isBack then canClimb(other, spot) else canClimb(spot, other)) then
					seen[other] = true
					table.insert(queue, other)
				end
			end
		end
	end
	return queue, seen, isOut
end

case("nobody gets off the map, onto the roof or stuck, not even by jumping", function()
	fillColumns()
	for tag, most in { [MapTags.ShiftSpawn] = 9.5, [MapTags.LobbySpawn] = 8 } do
		local p = tagged[tag][1].CFrame.Position
		local start = nil
		for _, spot in standing(math.round(p.X / GRID), math.round(p.Z / GRID)) do
			start = if math.abs(spot.y - p.Y) < 2 then spot else start
		end
		assert(start, `{tag} has a floor`)
		local spots, isReached, isOut = reach(start, false)
		assert(#spots > 500, `only {#spots} spots reached from {tag}`)
		assert(not isOut, `{tag}: there is a way off the map`)
		local back = reach(start, true, isReached)
		equal(#back, #spots, `{tag}: spots without a way back`)
		local top, lobby = start, tag == MapTags.LobbySpawn
		for _, spot in spots do
			assert(spot.on ~= "Roof", `{tag}: the roof can be reached at {spot.ix * GRID}, {spot.iz * GRID}`)
			assert((spot.iz * GRID < -300) == lobby, `{tag}: the lobby and the station are apart`)
			top = if spot.y > top.y then spot else top
		end
		assert(top.y <= most, `{tag}: {top.on} can be climbed, {top.y} studs high`)
		print(
			`        ({tag}: {#spots} spots, the highest is {top.on} at {string.format("%.1f", top.y)} studs)`
		)
	end
end)

Check.finish()
