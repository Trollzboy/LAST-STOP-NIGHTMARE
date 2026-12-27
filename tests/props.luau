--[[
	The detailed props: finding an import however it was turned or scaled, drawing it exactly over the blocks,
	and the blocks staying in charge of everything else.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/props
	The meshes here are stand-ins of the right size. How they look can only be judged in Studio.
]]
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local PowerSweep = require("../src/shared/Logic/PowerSweep")
local Check = require("./check")
local Engine = require("./engine")
local Importer = require("./importer")
local Play = require("./play")
local PropFit = require("./load")("src/shared/Logic/PropFit")
local Manifest = require("./load")("src/shared/Config/PropManifest")
local PageConfig = require("./load")("src/shared/Config/PageConfig")
local Products = require("./load")("src/shared/Config/Products")
local case, equal, near = Check.case, Check.equal, Check.near

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local v = Vector3.new
local tagged = Play.tagged

local total = 0
for _ in Manifest do
	total += 1
end

---------------------------------------------------------------- working out the import

local LAID = { v(0, 1, 0), v(10, 2, 0), v(20, 1, -5), v(4, 3, -12), v(15, 1, -20) }
local function pairsFor(place, scale: number)
	local pairs = {}
	for _, at in LAID do
		table.insert(pairs, { at = at, seen = place * (at * scale) })
	end
	return pairs
end

case("fit: finds any turn and any scale", function()
	for _, angles in { v(0, 0, 0), v(-90, 0, 0), v(0, 180, 0), v(90, 90, 0), v(12, 200, -33) } do
		for _, scale in { 1, 0.28, 100 } do
			local turn = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
			local fit = PropFit.fit(pairsFor(CFrame.new(40, -7, 300) * turn, scale))
			near(fit.scale / scale, 1, 0.001, "scale")
			assert(fit.miss < 0.001, `misses by {fit.miss}`)
			for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
				local off = fit.turn:VectorToWorldSpace(axis) - turn:VectorToWorldSpace(axis)
				assert(off.Magnitude < 0.001, `turned wrongly at {angles}`)
			end
		end
	end
end)

case("fit: notices moved pieces, and says when there are too few", function()
	local pairs = pairsFor(CFrame.new(), 1)
	pairs[4].seen += v(0, 0, 6)
	assert(PropFit.fit(pairs).miss > 0.1)
	equal(PropFit.fit({}), nil)
	equal(PropFit.fit({ pairs[1] }), nil)
	equal(PropFit.fit({ pairs[1], pairs[2] }), nil, "two pieces could be turned any way")
	local same = { at = v(0, 0, 0), seen = v(1, 1, 1) }
	equal(PropFit.fit({ same, { at = v(1, 0, 0), seen = v(1, 1, 1) }, same }), nil, "all in one spot")
end)

case("fit: sizes follow the turn", function()
	local onItsBack = CFrame.Angles(-math.pi / 2, 0, 0)
	local size = PropFit.bounds(v(1, 2, 3), onItsBack)
	assert((size - v(1, 3, 2)).Magnitude < 0.001, tostring(size))
	-- Twice as tall in the room means twice as deep for a mesh lying on its back.
	local tall = PropFit.stretch(v(1, 2, 3), onItsBack, v(1, 2, 1))
	assert((tall - v(1, 2, 6)).Magnitude < 0.001, tostring(tall))
end)

---------------------------------------------------------------- a stand-in for the import

-- What Studio's Importer leaves in Workspace for each file: every mesh with its own axes, maybe turned and scaled.
local FILES, import = Importer.files, Importer.import

-- The props drawn over a block, not counting what stands on a shelf.
local function meshesIn(part): { any }
	local found = {}
	for _, child in part:GetChildren() do
		if child.ClassName == "MeshPart" and child.Name ~= "StockItem" then
			table.insert(found, child)
		end
	end
	return found
end

local function boot(options: { [string]: any }?)
	return Play.boot({ "Ann" }, nil, nil, function(engine)
		import(engine, options)
	end)
end

local function edges(parts): (any, any)
	local low, high = v(1e9, 1e9, 1e9), v(-1e9, -1e9, -1e9)
	for _, part in parts do
		local half = PropFit.bounds(part.Size, part.CFrame.Rotation) / 2
		low, high = low:Min(part.CFrame.Position - half), high:Max(part.CFrame.Position + half)
	end
	return low, high
end

-- How far each prop may stick out of its block, or stop short of it: { X, Y, Z } in studs.
local ROOM = {
	Default = v(0.35, 0.35, 0.35),
	CanopyPillar = v(1.2, 0.2, 0.2), -- the bucket beside it
	Cooler = v(0.55, 0.1, 0.1), -- the door frame
	Dumpster = v(0.1, 0.4, 0.1),
	Fence = v(0.8, 0.8, 0.8), -- barbed wire
	Gate = v(0.1, 0.15, 0.2),
	LampPost = v(2, 0.2, 0.5), -- the bracket under its light
	Monitors = v(0.1, 0.4, 0.6), -- old televisions are deep
	Rack = v(0.1, 0.6, 0.1), -- boxes on top
	Register = v(0.1, 0.1, 0.1),
	Shelf = v(0.05, 0.6, 0.1),
	SecurityDesk = v(0.1, 0.7, 0.1), -- things on top
	Door = v(0.1, 0.1, 0.3), -- handles
	RearDoor = v(0.1, 0.1, 0.35),
	EntranceFrame = v(0.1, 0.1, 0.3),
	FuelPump = v(0.2, 0.05, 0.4), -- hoses
	WindowFrame = v(0.1, 0.1, 0.4), -- sills
	LightHousing = v(0.2, 0.1, 0.3),
}
-- These are not the size of their block on purpose, and have a case of their own.
local FREE = { DoorCasing = true, CounterClutter = true, PineA = true, PineB = true }
for name, prop in Manifest do -- so have the other files: further down, and in tests/scenes
	FREE[name] = FREE[name] or prop.File ~= "LastStopProps"
end

case("import: every prop covers its own block, neither short nor sticking out", function()
	local engine = boot({ lying = -90 })
	local covers, checked, wrong = tagged(engine, "PropCover"), 0, {}
	for _, part in tagged(engine, "Prop") do
		local name = part:GetAttribute("Prop")
		if FREE[name] or part.Parent.Name == "Motel" then -- its fence hangs on a point beside its own block
			continue
		end
		local blocks = { part }
		for _, other in covers do
			local gap = (other.Position - part.Position) * v(1, 0, 1)
			if other:GetAttribute("CoveredBy") == name and gap.Magnitude < 2 then
				table.insert(blocks, other)
			end
		end
		local meshes = meshesIn(part)
		equal(#meshes, part:GetAttribute("PropCount") or 1, `{name}: how many`)
		assert(part.Transparency < 1, `{part.Name} is an invisible marker, not something to draw`)
		local low, high = edges(blocks)
		local meshLow, meshHigh = edges(meshes)
		local room = ROOM[name] or ROOM.Default
		for _, axis in { "X", "Y", "Z" } do
			local allowed = room[axis]
			if name == "Locker" and axis ~= "Y" then
				allowed = 0.2
			elseif name == "Fence" and axis ~= "Y" and high[axis] - low[axis] > 1 then
				allowed = 0.2 -- along the fence
			end
			local a, b = meshLow[axis] - low[axis], meshHigh[axis] - high[axis]
			if math.abs(a) > allowed or math.abs(b) > allowed then
				table.insert(wrong, `{part.Name} ({name}) {axis}: {string.format("%.2f %.2f", a, b)}`)
			end
		end
		checked += 1
	end
	equal(table.concat(wrong, "\n"), "")
	assert(checked > 70, checked)
end)

case("import: doorways, trees and the counter's small things", function()
	local engine = boot({ scale = 0.28, place = CFrame.new(5, 9, 5) * CFrame.Angles(0, 1, 0) })
	local seen, cased = {}, 0
	for _, part in tagged(engine, "Prop") do
		local name = part:GetAttribute("Prop")
		if not FREE[name] or Manifest[name].File ~= "LastStopProps" or part.Parent.Name == "Forest" then
			continue -- the trees of the forest have no trunk to stand on: tests/map
		end
		seen[name] = (seen[name] or 0) + 1
		local low, high = edges(meshesIn(part))
		if name == "DoorCasing" then
			for _, door in tagged(engine, "Door") do
				if (door.Position - part.Position).Magnitude < 7 then
					cased += 1
					near(low.X, door.Position.X - 2.86, 0.1, "around the door")
					near(high.X, door.Position.X + 2.86, 0.1)
					near(low.Y, 0.5, 0.1, "down to the floor")
				end
			end
		elseif name == "CounterClutter" then
			near(low.Y, 3.9, 0.05, "on the counter top")
			assert(low.X > 20.5 and high.X < 23.5 and high.Z < 13.5, "not over the edge")
			for _, other in tagged(engine, "Prop") do
				if table.find({ "Register", "Handbook" }, other:GetAttribute("Prop")) then
					local otherLow, otherHigh = edges({ other })
					local isApart = low.X > otherHigh.X
						or high.X < otherLow.X
						or low.Z > otherHigh.Z
						or high.Z < otherLow.Z
					assert(isApart, `in the way of the {other.Name}`)
				end
			end
		else
			near(low.Y, part.Position.Y - part.Size.Y / 2, 0.6, "a tree stands on the ground")
			local height = high.Y - low.Y
			assert(height > part.Size.Y * 1.9 and height < part.Size.Y * 2.4, `{name} is {height} high`)
			assert(part.LocalTransparencyModifier == 1)
		end
	end
	equal(cased, 4, "every door has a casing")
	equal(seen.DoorCasing, 4)
	assert(seen.PineA > 15 and seen.PineB > 15)
	for _, part in tagged(engine, "PropCover") do
		equal(part.LocalTransparencyModifier, 1, part.Name)
	end
end)

case("import: blocks are hidden from players only, and stay solid", function()
	local engine = boot()
	local plain = Engine.new("build/LastStop.rbxl")
	local before = {}
	for _, part in plain.game:GetService("CollectionService"):GetTagged("Prop") do
		before[`{part.Name}{part.Position}`] =
			{ part.CanCollide, part.CanQuery, part.Transparency, part.Size }
	end
	local kept = 0
	for _, part in tagged(engine, "Prop") do
		local was = before[`{part.Name}{part.Position}`]
		if was then
			equal(part.CanCollide, was[1], part.Name)
			equal(part.CanQuery, was[2], part.Name)
			equal(part.Transparency, was[3], `{part.Name}: the Attendant still cannot see through it`)
			equal(part.Size, was[4], part.Name)
		end
		if part:GetAttribute("PropKeep") then
			equal(part.LocalTransparencyModifier, 0, `{part.Name} stays visible`)
			kept += 1
		elseif not part:GetAttribute("Away") then
			equal(part.LocalTransparencyModifier, 1, part.Name)
			equal(part.CastShadow, false, part.Name)
		end
		for _, mesh in meshesIn(part) do
			assert(mesh.Anchored and not (mesh.CanCollide or mesh.CanQuery or mesh.CanTouch), part.Name)
		end
	end
	assert(kept > 25, kept)
	for _, file in FILES do
		equal(engine.workspace:FindFirstChild(file), nil, "the import itself is gone")
	end
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), total)
end)

case("import: also found when Rojo brings them in from assets", function()
	local ROJO = {
		"ImportedProps",
		"ImportedDetails",
		"ImportedStory",
		"ImportedNeglect",
		"ImportedMotel",
		"ImportedPeople",
		"ImportedCustomers",
		"ImportedGhosts",
		"ImportedCreatures",
		"ImportedWork",
		"ImportedAttendant",
		"ImportedForest",
	}
	local project = require("@lune/fs").readFile("default.project.json")
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		for i, model in import(engine, { lying = -90 }) do
			model.Name = assert(ROJO[i], "a file more than this list")
			model.Parent = engine.game:GetService("ReplicatedStorage")
		end
	end)
	local storage = engine.game:GetService("ReplicatedStorage")
	equal(storage.Props:GetAttribute("Count"), total)
	for _, name in ROJO do
		assert(project:find(`"{name}"`, 1, true), `default.project.json has no {name}`)
		equal(storage:FindFirstChild(name), nil)
	end
	equal(tagged(engine, "Generator")[1].LocalTransparencyModifier, 1)
end)

case("import: see-through props get holes, the others do not", function()
	local engine = boot()
	for _, mesh in engine.game:GetService("ReplicatedStorage").Props:GetChildren() do
		local hasHoles = mesh.SurfaceAppearance.AlphaMode == roblox.Enum.AlphaMode.Transparency
		equal(hasHoles, Manifest[mesh.Name].Cutout == true, mesh.Name)
	end
end)

---------------------------------------------------------------- imports that went wrong

case("import: every file holds all of its models, and no others", function()
	local fs, serde = require("@lune/fs"), require("@lune/serde")
	for _, file in FILES do
		local data = fs.readFile(`assets/props/{file}.fbx`)
		local names, count = serde.decode("json", fs.readFile(`assets/props/{file}.json`)), 0
		-- In an FBX file, the name of a thing is followed by two marks and the word Model.
		for name in data:gmatch("LSN_(%w+)%z\1Model") do
			assert(names[name], `{file}.fbx has {name}, which the game does not expect`)
			count += 1
		end
		local total = 0
		for name in names do
			total += 1
			assert(
				data:find(`LSN_{name}\0\1Model`, 1, true),
				`{file}.fbx is older than the game: it has no {name}`
			)
		end
		equal(count, total, file)
	end
end)

case("import: phones leave out what is there in numbers, everybody else gets all of it", function()
	for _, isPhone in { false, true } do
		local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
			import(engine, { files = { "LastStopForest" } })
			local input = engine.game:GetService("UserInputService")
			input.TouchEnabled, input.KeyboardEnabled = isPhone, not isPhone
		end)
		local extra, rest = 0, 0
		for _, part in tagged(engine, "Prop") do
			if Manifest[part:GetAttribute("Prop")].File == "LastStopForest" then
				local isExtra = part:GetAttribute("PropExtra") == true
				equal(#meshesIn(part), if isExtra and isPhone then 0 else 1, part.Name)
				extra += if isExtra then 1 else 0
				rest += if isExtra then 0 else 1
			end
		end
		assert(extra > 60 and rest > 250, `{extra} {rest}`)
	end
end)

case("import: none at all shows the blocks, as before", function()
	local engine = Play.boot({ "Ann" })
	for _, tag in { "Prop", "PropCover" } do
		for _, part in tagged(engine, tag) do
			equal(part.LocalTransparencyModifier, 0, part.Name)
			equal(#meshesIn(part), 0, part.Name)
		end
	end
end)

case("import: a part of it, one outdated mesh, or odd names", function()
	local engine =
		boot({ ending = "_Node", only = { "FuelPump", "Counter", "Shelf", "Crate" }, wrong = "Crate" })
	for _, part in tagged(engine, "Prop") do
		local name = part:GetAttribute("Prop")
		local isThere = table.find({ "FuelPump", "Counter", "Shelf" }, name) ~= nil
		equal(part.LocalTransparencyModifier, if isThere then 1 else 0, name)
	end
	for _, part in tagged(engine, "PropCover") do
		local isThere = table.find({ "FuelPump", "Shelf" }, part:GetAttribute("CoveredBy")) ~= nil
		equal(part.LocalTransparencyModifier, if isThere then 1 else 0, part.Name)
	end
end)

case("import: pieces dragged apart still come out upright and the right size", function()
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		for _, model in import(engine, { scale = 3 }) do
			for i, mesh in model:GetChildren() do
				mesh.CFrame += v(i % 5 * 9, 0, i % 3 * 14)
			end
		end
	end)
	for _, part in tagged(engine, "Generator") do
		local low, high = edges(meshesIn(part))
		assert(((high - low) - Manifest.Generator.Size).Magnitude < 0.1, "size")
	end
end)

case("import: twice uses one, and leaves someone's own crate alone", function()
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		import(engine)
		import(engine, { place = CFrame.new(0, 0, 200) })
		import(engine, { files = { "LastStopProps" }, only = { "Crate" } })[1].Name = "MyDecoration"
	end)
	for _, file in FILES do
		equal(engine.workspace:FindFirstChild(file), nil)
	end
	assert(engine.workspace:FindFirstChild("MyDecoration"), "one mesh on its own is not an import")
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), total)
end)

case("import: each file works without the others", function()
	for i, file in FILES do
		local engine = boot({ files = { file }, scale = 1 / i })
		local shown = 0
		for _, part in tagged(engine, "Prop") do
			local isThere = Manifest[part:GetAttribute("Prop")].File == file and not part:GetAttribute("Away")
			equal(#meshesIn(part) > 0, isThere, part.Name)
			if part.Transparency < 1 and not part:GetAttribute("PropKeep") then
				equal(part.LocalTransparencyModifier, if isThere then 1 else 0, part.Name)
			end
			shown += if isThere then 1 else 0
		end
		-- People, ghosts and creatures are not part of the map: tests/cast, tests/ghosts and tests/creatures
		local least = ({
			LastStopStory = 13,
			LastStopMotel = 30,
			LastStopPeople = 0,
			LastStopCustomers = 0,
			LastStopGhosts = 0,
			LastStopCreatures = 3,
			LastStopWork = 1,
			LastStopAttendant = 0,
		})[file] or 51
		assert(shown >= least, `{file}: {shown}`)
	end
end)

case("import: all files in one model, and one of them a second time in another", function()
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		local group = engine.create("Model")
		group.Name = "Props"
		group.Parent = engine.workspace
		import(engine, { into = group, scale = 2 })
		import(engine, { files = { "LastStopDetails" }, place = CFrame.new(0, 50, 0) })
	end)
	equal(engine.workspace:FindFirstChild("Props"), nil)
	equal(engine.workspace:FindFirstChild("LastStopDetails"), nil)
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), total)
end)

case("import: put into the map or into somebody's own model, it takes only itself out again", function()
	for _, isTwice in { false, true } do
		local before, hat
		local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
			before = #engine.workspace.Map:GetDescendants()
			import(engine, { files = { "LastStopCreatures", "LastStopProps" }, into = engine.workspace.Map })
			local own = engine.create("Model")
			own.Name = "Mine"
			hat = engine.create("Part")
			hat.Parent = own
			own.Parent = engine.workspace
			import(engine, { files = { if isTwice then "LastStopProps" else "LastStopGhosts" }, into = own })
		end)
		assert(hat.Parent and hat.Parent.Parent == engine.workspace, "somebody's own part is gone")
		equal(#hat.Parent:GetChildren(), 1)
		equal(engine.workspace.Map:FindFirstChild("LastStopProps"), nil)
		equal(engine.workspace.Map:FindFirstChild("LastStopCreatures"), nil)
		assert(#engine.workspace.Map:GetDescendants() >= before, "a piece of the map is gone")
		if not isTwice then -- it warns about the second one
			Play.assertClean(engine)
		end
	end
end)

case("import: a mistake in it never keeps the game from starting", function()
	local engine, players = Play.boot({ "Ann" }, nil, nil, function(engine)
		local script = engine.game:GetService("ServerScriptService").Server.PropImport
		script.Source = "return { start = function() error('broken') end }"
	end)
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), 0)
	equal(Play.state(engine, "State"), "Shift")
	assert(players[1].Character, "nobody is there")
end)

---------------------------------------------------------------- the second file

local function detailsOf(engine): any
	return engine.workspace.Map.Details
end

-- How far a mesh reaches along a part's own axes, measured from its middle.
local function reachIn(part, mesh): (any, any)
	local at = part.CFrame:ToObjectSpace(mesh.CFrame)
	local half = PropFit.bounds(mesh.Size, at.Rotation) / 2
	return at.Position - half, at.Position + half
end

-- How deep two boxes, each { low, high }, are inside each other. Below zero they are apart.
local function overlap(a, b): number
	local deep = a[2]:Min(b[2]) - a[1]:Max(b[1])
	return math.min(deep.X, deep.Y, deep.Z)
end

-- What may stick out of its solid block, in studs
local OUT = {
	Default = 0.2,
	MopBucket = 3.8, -- the handle
	OfficeChair = 0.25,
	PalletPile = 0.25,
	Tyres = 0.7, -- one leans against the others
	WaterCooler = 0.3, -- its cups and taps
	NewsBox = 0.25, -- where the coins go
}

case("details: you bump into what you see, and only that", function()
	local engine = boot({ lying = -90 })
	local solid, unseen = 0, 0
	for _, part in detailsOf(engine):GetChildren() do
		if not part.CanCollide then
			unseen += 1
			assert(part.Transparency == 1 and not part.CanQuery and not part.CanTouch, part.Name)
			equal(#meshesIn(part), part:GetAttribute("PropCount") or 1, part.Name)
			for _, mesh in meshesIn(part) do
				equal(mesh.CastShadow, part:GetAttribute("PropShadow") ~= false, `{part.Name}: shadow`)
			end
			continue
		end
		solid += 1
		local holder = if part:GetAttribute("Prop")
			then part
			else detailsOf(engine):FindFirstChild(part.Name .. "Prop")
		equal(part.LocalTransparencyModifier, 1, `{part.Name} is hidden behind its prop`)
		local name = holder:GetAttribute("Prop")
		local low, high = reachIn(part, meshesIn(holder)[1])
		local half, allowed = part.Size / 2, OUT[name] or OUT.Default
		for _, axis in { "X", "Y", "Z" } do
			local a, b = -half[axis] - low[axis], high[axis] - half[axis]
			assert(a < allowed and b < allowed, `{part.Name} sticks out: {axis} {a} {b}`)
			assert(a > -0.2 and b > -0.2, `{part.Name} is smaller than its block: {axis} {a} {b}`)
		end
	end
	assert(solid >= 19 and unseen > 80, `{solid} solid, {unseen} unseen`)
end)

-- These run along whole walls and ceilings, behind everything else.
local SURFACES = {}
for name in
	(
		"WallBase Skirting CeilingPanel CeilingWorn CanopyDeck CanopyEdge RoofEdge RoofEdgeLow Gutter FloorMat "
		.. "StoreSign CameraArm Shed RoadSign BayDoor"
	):gmatch("%w+")
do
	SURFACES[name] = true
end

case("details: nothing floats in the air", function()
	local engine = boot()
	local solids = {}
	for _, part in engine.workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.ClassName ~= "MeshPart" then
			table.insert(solids, { edges({ part }) })
		end
	end
	for _, part in detailsOf(engine):GetChildren() do
		local prop = part:GetAttribute("Prop")
		if not prop or prop == "SecurityCamera" or prop == "CanopyBadge" then -- on their arms, and on the edge
			continue
		end
		for i, mesh in meshesIn(part) do
			local low, high = edges({ mesh })
			local closest = -math.huge
			for _, box in solids do
				closest = math.max(closest, overlap({ low, high }, box))
			end
			assert(closest > -0.07, `{part.Name} {i} is {-closest} studs from anything`)
		end
	end
	for i = 1, 3 do
		local body, armPart = detailsOf(engine)[`Camera{i}Body`], detailsOf(engine)[`Camera{i}Arm`]
		local a, b = { edges(meshesIn(body)) }, { edges(meshesIn(armPart)) }
		assert(overlap(a, b) > 0, `camera {i} is loose`)
	end
end)

case("details: nothing hangs in front of a page, a door or something else", function()
	local engine = boot({ lying = -90 })
	local items, wrong = {}, {}
	for _, part in tagged(engine, "Prop") do
		local name = part:GetAttribute("Prop")
		if not SURFACES[name] then
			for _, mesh in meshesIn(part) do
				local isDetail = part.Parent == detailsOf(engine)
				table.insert(items, { name = part.Name, box = { edges({ mesh }) }, isDetail = isDetail })
			end
		end
	end
	for _, spot in tagged(engine, "PageSpot") do
		table.insert(items, { name = spot.Name, box = { edges({ spot }) } })
	end
	for _, door in tagged(engine, "AutoDoor") do -- open
		local moved = door.CFrame * CFrame.new(door:GetAttribute("SlideOffset"), 0, 0)
		local half = door.Size / 2
		table.insert(items, { name = "OpenDoor", box = { moved.Position - half, moved.Position + half } })
	end
	for i, a in items do
		for j, b in items do
			if a.isDetail and (j > i or not b.isDetail) and overlap(a.box, b.box) > 0.03 then
				table.insert(wrong, `{a.name} and {b.name}`)
			end
		end
	end
	equal(table.concat(wrong, "\n"), "")
	assert(#items > 150, #items)
end)

case("details: roof, canopy, ceilings and walls are covered from end to end", function()
	local engine = boot()
	local function span(prefix: string, axis: string): (number, number, number)
		local pieces = {}
		for _, part in detailsOf(engine):GetChildren() do
			if part.Name:find("^" .. prefix) then
				for _, mesh in meshesIn(part) do
					local low, high = edges({ mesh })
					table.insert(pieces, { low[axis], high[axis] })
				end
			end
		end
		table.sort(pieces, function(a, b)
			return a[1] < b[1]
		end)
		local widest, reach = 0, pieces[1][2]
		for _, piece in pieces do
			widest = math.max(widest, piece[1] - reach)
			reach = math.max(reach, piece[2])
		end
		return pieces[1][1], reach, widest
	end
	for _, row in
		{
			{ "RoofEdge", "X", -37, 37 },
			{ "CanopyEdgeRoad", "X", -10.32, 34.32 },
			{ "CanopyEdgeStore", "X", -10.32, 34.32 },
			{ "CanopyEdgeEast", "Z", 35, 61 },
			{ "CanopyDeck1", "X", -10, 34 },
			{ "CanopyDeck", "Z", 35, 61 },
			{ "GutterRear", "X", -37, 37 },
			{ "GutterEast", "Z", -27, 23 },
			{ "Ceiling%d", "Z", -25.5, 19.5 },
			{ "LobbyCeiling", "X", -17.5, 17.5 },
			{ "LobbyCeiling", "Z", -431.5, -408.5 },
			{ "LobbyWallNorth", "X", -17.5, 17.5 },
			{ "ShopWallSouth2", "X", 4, 35.5 },
			{ "SecurityWallWest", "Z", -25.5, -8.5 },
		}
	do
		local low, high, gap = span(row[1], row[2])
		near(low, row[3], 0.03, row[1])
		near(high, row[4], 0.03, row[1])
		assert(gap < 0.02, `{row[1]} has a gap of {gap}`)
	end
	for row = 1, 5 do
		local low, high, gap = span(`Ceiling{row}`, "X")
		near(low, -35.5, 0.03)
		near(high, 35.5, 0.03)
		assert(gap < 0.02, `ceiling row {row} has a gap of {gap}`)
	end
end)

case("details: signs keep their lit letters in front of the new boards", function()
	local engine = boot()
	local letters = 0
	for _, gui in engine.workspace.Map:GetDescendants() do
		if gui.ClassName ~= "SurfaceGui" then
			continue
		end
		local block = gui.Parent
		local normal = ({ Back = v(0, 0, 1), Left = v(-1, 0, 0), Right = v(1, 0, 0) })[gui.Face.Name]
		local face = block.Position + block.CFrame:VectorToWorldSpace(normal * block.Size / 2)
		for _, part in tagged(engine, "Prop") do
			if (part.Position - block.Position).Magnitude > 13 or part:GetAttribute("Prop") == "RoofEdge" then
				continue
			end
			if part ~= block and part.Name ~= "SignPost" then
				continue
			end
			letters += 1
			-- The board behind the letters, known from the model: its frame may stand out further.
			local board = ({ RoadSign = 0.54, StoreSign = 0.24, SignBoard = 0.08 })[part:GetAttribute("Prop")]
			local distance = (face - part.Position):Dot(block.CFrame:VectorToWorldSpace(normal))
			assert(distance > board + 0.01 and distance < board + 0.1, `{block.Name}: {distance - board}`)
			equal(block.LocalTransparencyModifier, 1)
		end
	end
	equal(letters, 6)
end)

case("pages: each kind has its own paper, flat on its spot", function()
	for _, page in PageConfig do
		assert(Manifest[`Page{page.Look}`], `{page.Id} looks like {page.Look}`)
	end
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		import(engine)
		engine.workspace:SetAttribute("TestNight", 1)
	end)
	local seen = {}
	for _, part in engine.workspace:GetChildren() do
		if part.Name == "Page" then
			table.insert(seen, part:GetAttribute("Prop"))
			local mesh = meshesIn(part)[1]
			assert(mesh and part.LocalTransparencyModifier == 1, "the plain sheet is still showing")
			local low, high = reachIn(part, mesh)
			assert(low.Y > -0.05 and high.Y < 0.15, "it sticks out")
			assert(high.X - low.X > 0.7 and high.Z - low.Z > 1.2)
		end
	end
	table.sort(seen)
	equal(table.concat(seen, " "), "PageNews PageNote", "the job advert and the page from the handbook")
end)

case(
	"the Attendant: a person like all others, with two lights for eyes, and a tired man when he may go",
	function()
		local engine, players = Play.boot({ "Ann" }, nil, 3, import)
		Play.place(players[1], -30, -18)
		Play.command(engine, players[1], "Event:Attendant")
		local body = Play.waitUntil(engine, 40, "the Attendant", function()
			return tagged(engine, "Attendant")[1]
		end)
		local at = body.HumanoidRootPart.Position
		Play.place(players[1], at.X, at.Z + 4) -- nobody is dressed before somebody can see them
		engine.draws = true
		engine:run(1)
		local function worn(name: string): { any }
			local list = {}
			for _, part in body.Outfit:GetChildren() do
				if part.Name == name then
					table.insert(list, part)
				end
			end
			return list
		end
		equal(#worn("Skin"), 15 + 2, "every limb, and three heads")
		equal(#worn("EyeLamp"), 2)
		for _, lamp in worn("EyeLamp") do
			equal(lamp.Weld.Part0, body.Head)
			local at = lamp.Weld.C0.Position
			assert(at.Z < -body.Head.Size.Z / 2, "inside his head")
			assert(math.abs(at.X) > 0.05 and at.Y > 0)
		end
		for _, limb in body:GetChildren() do
			assert(
				not limb:IsA("BasePart") or limb.Transparency == 1 or limb.LocalTransparencyModifier == 1,
				limb.Name
			)
		end
		local lit = worn("EyeLamp")[1]
		body:SetAttribute("Style", "Freed")
		engine:run(0.5)
		equal(lit.Parent, nil)
		equal(#worn("EyeLamp"), 0, "his eyes are only eyes")
		equal(#worn("Skin"), 15 + 2)
	end
)

---------------------------------------------------------------- things that move or change

case("doors: the mesh swings and slides with its block", function()
	local engine, players = boot()
	for _, tag in { "Door", "AutoDoor" } do
		for _, part in tagged(engine, tag) do
			local mesh = meshesIn(part)[1]
			local offset = part.CFrame:ToObjectSpace(mesh.CFrame)
			local from = mesh.Position
			part.CFrame *= CFrame.new(1, 0, 0) * CFrame.Angles(0, 1, 0)
			engine:run(0.1)
			assert((mesh.Position - from).Magnitude > 0.5, `{part.Name} left its mesh behind`)
			local gap = part.CFrame:ToObjectSpace(mesh.CFrame).Position - offset.Position
			assert(gap.Magnitude < 0.01, part.Name)
		end
	end
	assert(players[1])
end)

case("box: looks like a box in someone's hands", function()
	local engine, players = boot()
	local player = players[1]
	Play.place(player, -30, -18)
	engine:run(0.3)
	Play.trigger(engine, tagged(engine, "SupplyCrate")[1], player)
	engine:run(0.3)
	local box = player.Character:FindFirstChild("StockBox")
	assert(box, "no box")
	local mesh = meshesIn(box)[1]
	assert(mesh and box.LocalTransparencyModifier == 1)
	assert((mesh.Position - box.Position).Magnitude < 0.05)
	local before = box.CFrame.Position
	Play.root(player).CFrame *= CFrame.new(10, 0, 4) * CFrame.Angles(0, 2, 0)
	assert((box.CFrame.Position - before).Magnitude > 5, "it is not in their hands")
	engine:run(0.1)
	assert((mesh.Position - box.Position).Magnitude < 0.05, "stays in their hands")
end)

case("stock: each display shows its own product, as many as are left", function()
	local engine = boot()
	for _, display in tagged(engine, "Shelf") do
		local product = Products.ByDisplay[display:GetAttribute("DisplayId")]
		local function items(): { any }
			local found = {}
			for _, child in display:GetChildren() do
				if child.Name == "StockItem" then
					table.insert(found, child)
				end
			end
			return found
		end
		equal(#items(), 6, product.Id)
		for _, left in { 4, 0, 6 } do
			display:SetAttribute("Stock", left)
			engine:run(0.7) -- new ones slide in, one after the other
			local visible = 0
			for _, item in items() do
				equal(item.ClassName, "MeshPart")
				visible += if item.Transparency == 0 then 1 else 0
			end
			equal(visible, left, product.Id)
		end
		-- Inside the display, not overlapping each other.
		local isCooler = display.Size.Y > 4
		for i, item in items() do
			local low, high = edges({ item })
			if isCooler then
				assert(low.Z > display.Position.Z - 2.3 and high.Z < display.Position.Z + 2.3, product.Id)
				assert(high.X < -32.5, `{product.Id} pokes through the glass`)
			else
				assert(low.Y > 2.85, `{product.Id} sinks into the board`)
			end
			for j, other in items() do
				if j > i then
					local otherLow, otherHigh = edges({ other })
					local isApart = low.Y >= otherHigh.Y - 0.01
						or high.Y <= otherLow.Y + 0.01
						or low.Z >= otherHigh.Z - 0.01
						or high.Z <= otherLow.Z + 0.01
					assert(isApart, `{product.Id} {i} and {j} overlap`)
				end
			end
		end
	end
end)

case("cars: the right body in the right paint, wherever the car goes", function()
	local engine = boot()
	local kinds = {}
	local Vehicle = engine:require(engine.game:GetService("ServerScriptService").Server.Customers.Vehicle)
	for lane = 1, 2 do
		for _ = 1, 6 do
			local car = Vehicle.new(lane, false)
			engine:_resume(engine:_thread(function()
				car:drive("Arriving")
			end))
			for _, wait in { 0.3, 1, 12 } do
				engine:run(wait)
				local model = car.model
				local body = model:GetAttribute("Body")
				kinds[body] = true
				local meshes = meshesIn(model)
				equal(#meshes, 2)
				for _, mesh in meshes do
					local offset = model.PrimaryPart.CFrame:PointToObjectSpace(mesh.Position)
					assert((offset - Manifest[mesh.Name].Middle).Magnitude < 0.02, `{mesh.Name} fell behind`)
				end
				near(meshes[1].SurfaceAppearance.Color.R, math.min(model.Chassis.Color.R / 0.85, 1), 0.01)
				equal(model.Chassis.LocalTransparencyModifier, 1)
				equal(model.Headlight.LocalTransparencyModifier, 0, "its lights still shine")
			end
			car.model:Destroy()
			engine:run(0.1)
		end
	end
	assert(kinds.Saloon and kinds.Pickup)
end)

case("screens glow, just in front of the glass, until the power goes", function()
	local engine = boot({ lying = -90 })
	local glows, lamps = {}, 0
	for _, light in tagged(engine, "PowerLight") do
		if light.Name == "ScreenGlow" and light:FindFirstChildOfClass("PointLight") then
			equal(light.Transparency, 1)
			lamps += 1
		elseif light.Name == "ScreenGlow" then
			table.insert(glows, light)
			local mesh = meshesIn(light.Parent)[1]
			local low, high = edges({ mesh })
			local at = light.Position
			local near = 0.05 -- so far in front of something as thin as a curtain
			assert(at.X > low.X - near and at.X < high.X + near, light.Parent.Name)
			assert(at.Y > low.Y and at.Y < high.Y, light.Parent.Name)
			assert(at.Z > low.Z - near and at.Z < high.Z + near, light.Parent.Name)
			assert(not (light.CanCollide or light.CanQuery or light.CanTouch))
		end
	end
	equal(
		#glows,
		25,
		"four on each stack of monitors, the register, two soda machines, four sides of the canopy, "
			.. "four of the motel's sign, and the window of room 12"
	)
	equal(lamps, 9)
	local bright = glows[1].Color
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Power", false)
	engine:run(PowerSweep.Seconds + 0.2)
	for _, light in glows do
		assert(light.Color.G < bright.G * 0.5, "dark in a blackout")
	end
	for _, light in tagged(engine, "PowerLight") do
		local lamp = light.Name == "ScreenGlow" and light:FindFirstChildOfClass("PointLight")
		assert(not lamp or not lamp.Enabled)
	end
end)

case("two shifts of work with the props in leave nothing behind", function()
	local engine, players = Play.boot({ "Ann", "Bo" }, 120, nil, import)
	local before
	for shift = 1, 2 do
		if shift > 1 then
			for _, player in players do
				Play.press(engine, Play.item(player, "Lobby", "Ready"))
			end
		end
		Bot.run(engine, { Bot.new(engine, players[1]), Bot.new(engine, players[2]) }, 140)
		equal(Play.state(engine, "State"), "Lobby")
		equal(#tagged(engine, "Customer"), 0)
		engine:run(5)
		local now = Play.countObjects(engine)
		equal(now, before or now, "instances")
		before = now
	end
	Play.assertClean(engine)
end)

Check.finish()
