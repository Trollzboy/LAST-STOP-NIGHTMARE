--[[
	Tests the bodies of ordinary customers: that every one of them is a whole person, nobody meets their own twin,
	they stand on the floor, and that the game still works when LastStopCustomers.fbx has not been imported.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/customers

	How they look can be seen in assets/props/LastStopCustomers.fbx, and in Studio.
]]
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local CastManifest = load("src/shared/Config/CastManifest")
local Customers = load("src/shared/Config/Customers")
local PropManifest = load("src/shared/Config/PropManifest")
local ResidentConfig = load("src/shared/Config/ResidentConfig")
local VoiceConfig = load("src/shared/Config/VoiceConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local tagged, command, place, waitUntil, assertClean =
	Play.tagged, Play.command, Play.place, Play.waitUntil, Play.assertClean

local FILE = "LastStopCustomers"
local WOMEN = { ["2"] = true, ["4"] = true, ["6"] = true, ["8"] = true } -- in Roblox's list

local function visit(night: number?, options: any?)
	local o = options or {}
	local engine, players = Play.boot({ "Ana" }, 1080, night or Play.ENDLESS, function(engine)
		if night then
			engine.workspace:SetAttribute("TestNight", night)
		end
		if not o.isPlain then
			Importer.import(engine, { files = { FILE }, only = o.only })
		end
		Hear.import(engine)
	end)
	engine.draws = true
	return engine, players[1]
end

local function headsOf(model): (any, any, any)
	local found = {}
	for _, mesh in model.Outfit:GetChildren() do
		if mesh.Weld.Part0 == model.Head then
			table.insert(found, mesh)
		end
	end
	return table.unpack(found)
end

case("everybody who can come is modelled whole, and is nobody else", function()
	local owner, count = {}, 0
	for style, customer in Customers do
		if customer.Behaviour == "Shopper" and not customer.IsRegular then
			assert(customer.People and next(customer.People), `{style} is nobody`)
		end
		for who, paint in customer.People or {} do
			count += 1
			assert(not owner[who], `{who} is a {style} and a {owner[who]}`)
			assert(not ResidentConfig.People[who], `{who} is one of the regulars`)
			owner[who] = style
			assert(paint.Skin and paint.Shirt and paint.Pants, `{who} has no colours`)
			local limbs = 0
			for limb in CastManifest[who].Limbs do
				limbs += 1
				equal(PropManifest[who .. limb].File, FILE)
			end
			equal(limbs, 15, who)
			assert(PropManifest[`{who}HeadBlink`] and PropManifest[`{who}HeadTalk`], `{who} misses a head`)
			-- As tall as a person: they fit through doors and are not giants next to the players.
			local head = CastManifest[who].Limbs.Head
			local top = head.Middle.Y + head.Size.Y / 2
			assert(top > 4.7 and top < 6.3, `{who} is {top} studs tall`)
		end
	end
	equal(count, 12)
	for _, style in { "Trucker", "Local", "Traveler" } do
		local each = 0
		for _ in Customers[style].People do
			each += 1
		end
		assert(each >= 3, `{style}: {each}`)
	end
end)

case("detailed: a whole body for everybody, on the floor, no twins, and a voice that fits", function()
	local engine, player = visit()
	local bot = Bot.new(engine, player, { jobs = { register = true } })
	local met, seen, visits = {}, 0, {}
	local last = nil
	Bot.run(engine, { bot }, 420, function()
		local here = {}
		for _, model in tagged(engine, "Customer") do
			local who = model:GetAttribute("Person")
			if not who then
				continue -- a car, or a regular
			end
			assert(
				Customers[model:GetAttribute("Style")].People[who],
				`a {model:GetAttribute("Style")} is {who}`
			)
			table.insert(here, who)
			if not model:GetAttribute("Seat") then
				-- From the very first moment: legs are not equally long, and nobody rises out of the ground.
				-- The store's floor is half a stud high, the lot lies lower, and between them is a step.
				local root = model.HumanoidRootPart
				local feet = root.Position.Y - root.Size.Y / 2 - model.Humanoid.HipHeight
				assert(feet > -0.02 and feet < 0.52, `{who}'s feet are at {feet}`)
				if root.Position.Z < 18 then -- the step in the doorway takes them a moment
					near(feet, 0.5, 0.02, `{who}'s feet are not on the floor`)
				end
			end
			local id = model:GetAttribute("VisitId")
			local outfit = model:FindFirstChild("Outfit")
			if not visits[id] then
				visits[id] = who
				assert(who ~= last, `{who} came twice in a row`)
				last = who
			end
			if outfit and not met[id] then
				met[id] = true
				seen += 1
				equal(#outfit:GetChildren(), 17, who)
				for _, mesh in outfit:GetChildren() do
					equal(mesh.ClassName, "MeshPart", who)
					assert(mesh.Massless and not mesh.Anchored and not mesh.CanCollide and not mesh.CanQuery)
				end
				for limb in CastManifest[who].Limbs do
					equal(model[limb].LocalTransparencyModifier, 1, `{who}'s plain {limb} shows`)
				end
				local plain, blink, talk = headsOf(model)
				local shown = 0
				for _, head in { plain, blink, talk } do
					shown += if head.Transparency == 0 then 1 else 0
				end
				equal(shown, 1, "heads")
				near(model.Humanoid.HipHeight, CastManifest[who].Joints.Root.Y, 1e-3, "would float, or sink")
			end
		end
		-- Two of the same person can only be there if everybody of their kind is.
		for i, who in here do
			local again = table.find(here, who, i + 1)
			if again then
				local style = nil
				for name, customer in Customers do
					style = if customer.People and customer.People[who] then name else style
				end
				for other in Customers[style].People do
					assert(table.find(here, other), `{who} is here twice, and {other} is not`)
				end
			end
		end
		return seen >= 7
	end)
	assert(seen >= 6, `only {seen} customers were seen`)
	local heard = 0
	for _, line in engine.spoken do
		local who = line.model and line.model:GetAttribute("Person")
		if who and VoiceConfig.Kinds[line.model:GetAttribute("Style")] then
			heard += 1
			equal(WOMEN[line.id] == true, VoiceConfig.Women[who] == true, `{who} speaks with voice {line.id}`)
		end
	end
	assert(heard > 0, "nobody spoke")
	assertClean(engine)
end)

case("detailed: the guests of the story are themselves, and the Stranger never blinks", function()
	for night, name in { [4] = "Earl", [6] = "Stranger" } do
		local engine, player = visit(night)
		engine:run(2)
		command(engine, player, `Guest:{name}`)
		local model = waitUntil(engine, 30, name, function()
			for _, each in Play.walkers(engine) do
				if each:GetAttribute("Style") == name then
					return each
				end
			end
			return nil
		end)
		equal(model:GetAttribute("Person"), name)
		place(player, table.unpack(Play.REGISTER_SPOT))
		waitUntil(engine, 240, "them to stand at the counter", function() -- others may be in line before them
			return model:FindFirstChild("Outfit") and model:GetAttribute("Speech")
		end)
		engine.frame = 1 / 20
		local shut = 0
		local _, blink = headsOf(model)
		for _ = 1, 20 * 20 do
			engine:run(engine.frame)
			if model.Parent and blink.Transparency == 0 then
				shut += 1
			end
		end
		if name == "Stranger" then
			equal(shut, 0, "blinked")
		else
			assert(shut >= 1 and shut < 60, `{name}'s eyes were shut in {shut} of 400 pictures`)
		end
		assertClean(engine)
	end
end)

case("not imported, or only in part: everybody is dressed as before", function()
	for _, options in
		{ { isPlain = true }, { only = { "TruckerAHead", "LocalAHead", "TravelerAUpperTorso" } } }
	do
		local engine, player = visit(nil, options)
		local model = Play.customerAtCounter(engine, player)
		waitUntil(engine, 10, "clothes", function()
			return model:FindFirstChild("Outfit")
		end)
		assert(#model.Outfit:GetChildren() >= 10, "hardly dressed")
		for _, part in model.Outfit:GetChildren() do
			equal(part.Name, "Clothing")
		end
		equal(model.UpperTorso.LocalTransparencyModifier, 0, "invisible")
		assertClean(engine)
	end
end)

Check.finish()
