--[[
	The detailed props: finding an import however it was turned or scaled, drawing it exactly over the blocks,
	and the blocks staying in charge of everything else.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/props
	The meshes here are stand-ins of the right size. How they look can only be judged in Studio.
]]
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Engine = require("./engine")
local Play = require("./play")
local PropFit = require("./load")("src/shared/Logic/PropFit")
local Manifest = require("./load")("src/shared/Config/PropManifest")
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

-- What Studio's Importer leaves in Workspace: every mesh with its own axes, maybe turned and scaled.
local function import(engine, options: { [string]: any }?)
	local o = options or {}
	local scale = o.scale or 1
	local place = o.place or CFrame.new(30, 0, 40)
	local own = CFrame.Angles(math.rad(o.lying or 0), 0, 0)
	local model = engine.create("Model")
	model.Name = "LastStopProps"
	for name, prop in Manifest do
		if o.only and not table.find(o.only, name) then
			continue
		end
		local mesh = engine.create("MeshPart")
		mesh.Name = `LSN_{name}{o.ending or ""}`
		mesh.Size = PropFit.bounds(prop.Size, own:Inverse()) * scale * (if o.wrong == name then 2 else 1)
		mesh.CFrame = place * CFrame.new(prop.At * scale) * own
		mesh.Anchored = false
		mesh.CanCollide = true
		engine.create("SurfaceAppearance").Parent = mesh
		mesh.Parent = model
	end
	model.Parent = engine.workspace
	return model
end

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

case("import: every prop covers its own block, neither short nor sticking out", function()
	local engine = boot({ lying = -90 })
	local covers, checked, wrong = tagged(engine, "PropCover"), 0, {}
	for _, part in tagged(engine, "Prop") do
		local name = part:GetAttribute("Prop")
		if FREE[name] then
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
		if not FREE[name] then
			continue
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
		else
			equal(part.LocalTransparencyModifier, 1, part.Name)
			equal(part.CastShadow, false, part.Name)
		end
		for _, mesh in meshesIn(part) do
			assert(mesh.Anchored and not (mesh.CanCollide or mesh.CanQuery or mesh.CanTouch), part.Name)
		end
	end
	assert(kept > 25, kept)
	equal(engine.workspace:FindFirstChild("LastStopProps"), nil, "the import itself is gone")
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), total)
end)

case("import: also found when Rojo brings it in from assets/Props.rbxm", function()
	local engine = Play.boot({ "Ann" }, nil, nil, function(engine)
		local model = import(engine, { lying = -90 })
		model.Name = "ImportedProps" -- as in default.project.json
		model.Parent = engine.game:GetService("ReplicatedStorage")
	end)
	local storage = engine.game:GetService("ReplicatedStorage")
	equal(storage.Props:GetAttribute("Count"), total)
	equal(storage:FindFirstChild("ImportedProps"), nil)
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
		local model = import(engine, { scale = 3 })
		for i, mesh in model:GetChildren() do
			mesh.CFrame += v(i % 5 * 9, 0, i % 3 * 14)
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
		import(engine, { only = { "Crate" } }).Name = "MyDecoration"
	end)
	equal(engine.workspace:FindFirstChild("LastStopProps"), nil)
	assert(engine.workspace:FindFirstChild("MyDecoration"), "one mesh on its own is not an import")
	equal(engine.game:GetService("ReplicatedStorage").Props:GetAttribute("Count"), total)
end)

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
	box.CFrame *= CFrame.new(10, 0, 4) * CFrame.Angles(0, 2, 0) -- as its weld to a walking player would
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
			engine:run(0.05)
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
			assert(at.X > low.X and at.X < high.X and at.Y > low.Y and at.Y < high.Y, light.Parent.Name)
			assert(at.Z > low.Z and at.Z < high.Z, light.Parent.Name)
			assert(not (light.CanCollide or light.CanQuery or light.CanTouch))
		end
	end
	equal(#glows, 13, "four on each stack of monitors, and the register")
	equal(lamps, 3)
	local bright = glows[1].Color
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Power", false)
	engine:run(0.2)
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
				Play.press(engine, player.PlayerGui.Lobby.Panel.Ready)
			end
		end
		Bot.run(engine, { Bot.new(engine, players[1]), Bot.new(engine, players[2]) }, 140)
		equal(Play.state(engine, "State"), "Lobby")
		equal(#tagged(engine, "Customer"), 0)
		engine:run(5)
		local now = #engine.game:GetDescendants()
		equal(now, before or now, "instances")
		before = now
	end
	Play.assertClean(engine)
end)

Check.finish()
