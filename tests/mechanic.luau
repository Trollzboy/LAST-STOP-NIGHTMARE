--[[
	The mechanic's work: cars that break down, the parts on the bench, and what players carry.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/mechanic
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Play = require("./play")
local load = require("./load")
local ArrivalSchedule = load("src/shared/Logic/ArrivalSchedule")
local Customers = load("src/shared/Config/Customers")
local MoveConfig = load("src/shared/Config/MoveConfig")
local Objectives = load("src/shared/Logic/Objectives")
local PromptHints = load("src/shared/Logic/PromptHints")
local RepairConfig = load("src/shared/Config/RepairConfig")
local RepairJob = load("src/shared/Logic/RepairJob")
local StationConfig = load("src/shared/Config/StationConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local tagged, trigger, place, state, waitUntil, assertClean =
	Play.tagged, Play.trigger, Play.place, Play.state, Play.waitUntil, Play.assertClean

local function random(seed: number): () -> number
	local n = seed * 7919 + 1
	return function()
		n = n * 16807 % 2147483647
		return n / 2147483647
	end
end

---------------------------------------------------------------- the rules

case("a repair: look first, then the right part, and it is paid once", function()
	for name, fault in RepairConfig.Faults do
		local job = RepairJob.new(RepairConfig, name)
		equal(job:fit(fault.Needs), false, "before anybody looked")
		equal(job:look(), true)
		equal(job:look(), false, "twice")
		equal(job:fit(nil), false, "with nothing")
		for _, part in RepairConfig.Order do
			if part ~= fault.Needs then
				equal(job:fit(part), false, part)
			end
		end
		equal(job:settle(), nil, "before it is repaired")
		equal(job:fit(fault.Needs), true)
		equal(job:fit(fault.Needs), false)
		equal(job:look(), false)
		equal(job:settle(), fault.Price)
		equal(job:settle(), nil, "paid twice")
	end
end)

case("faults: every one comes, as often as its weight says, and has all it needs", function()
	local counts, rolls, total = {}, random(4), 0
	for _ = 1, 4000 do
		local name = RepairJob.pick(RepairConfig, rolls)
		counts[name] = (counts[name] or 0) + 1
	end
	for name, fault in RepairConfig.Faults do
		total += fault.Weight
		assert(table.find(RepairConfig.Order, fault.Needs) and RepairConfig.Parts[fault.Needs], name)
		assert(#Customers.Motorist.Lines[fault.Line] > 0, `{name}: no line`)
	end
	for name, fault in RepairConfig.Faults do
		near(counts[name] / 4000, fault.Weight / total, 0.03, name)
	end
	equal(RepairConfig.Faults[RepairJob.pick(RepairConfig, function()
		return 1
	end)] ~= nil, true, "the end of the list")
end)

case("arrivals: broken cars come in place of others, never on top, and more with a larger crew", function()
	local config = StationConfig.Arrivals
	local function count(share: number?, seed: number)
		local schedule = ArrivalSchedule.new(config, 0, random(seed))
		local cars, broken = 0, 0
		for second = 0, 400000 do
			local kind =
				schedule:poll(second, 0.5, { players = 4, shoppers = 0, freePumps = 2, repairShare = share })
			cars += if kind == "Driver" or kind == "Breakdown" then 1 else 0
			broken += if kind == "Breakdown" then 1 else 0
		end
		return cars, broken
	end
	local _, none = count(nil, 1)
	equal(none, 0)
	equal(select(2, count(0, 1)), 0)
	for players = 1, 4 do
		local crew = RepairJob.crew(RepairConfig, players)
		local cars, broken = count(crew.Share, players)
		near(broken / cars, crew.Share, 0.015, `{players} players`)
		local before = RepairJob.crew(RepairConfig, players - 1)
		assert(crew.Share >= before.Share and crew.Patience <= before.Patience, "not harder")
	end
	-- Without a free pump, nobody breaks down.
	local schedule = ArrivalSchedule.new(config, 0, random(1))
	for second = 0, 3000 do
		local kind = schedule:poll(second, 0.5, { players = 4, shoppers = 0, freePumps = 0, repairShare = 1 })
		assert(kind ~= "Breakdown")
	end
end)

case("the to-do list: a broken car, what it needs, and your own job before the others", function()
	local facts = {
		hasPower = true,
		isRearDoorOpen = false,
		queue = 1,
		hasCashier = false,
		guests = 1,
		lodgers = 1,
		calls = { 11 },
		used = { 12 },
		cars = 1,
		repair = Objectives.UNKNOWN,
		areCamerasDown = false,
		emptyShelves = 1,
		lowShelves = 1,
		pagesLeft = 0,
		pages = 0,
	}
	local function find(list: any, id: string): (any, number)
		for i, objective in list do
			if objective.id == id then
				return objective, i
			end
		end
		return nil, 0
	end
	local entry = find(Objectives.list(facts), "Repair")
	equal(entry.value, "look at it")
	facts.repair = "Battery"
	local all = Objectives.list(facts)
	equal(find(all, "Repair").value, "needs a battery")
	local _, repairAt = find(all, "Repair")
	local _, registerAt = find(all, "Register")
	assert(registerAt > 0 and registerAt < repairAt, "the queue comes first for everybody else");
	(facts :: any).trade = "Mechanic"
	_, repairAt = find(Objectives.list(facts), "Repair")
	_, registerAt = find(Objectives.list(facts), "Register")
	assert(repairAt < registerAt, "not first for the mechanic")
	facts.hasPower = false
	equal(Objectives.list(facts)[1].id, "Power", "the lights come first for everybody")
end)

case("prompts: they say which part, and refuse a wrong one before it is tried", function()
	local function say(facts): any
		return PromptHints.of("Repair", facts)
	end
	equal(say({}), nil, "before anybody looked")
	equal(say({ wants = "Oil", part = "Oil" }), nil)
	equal(say({ wants = "Oil" }).action, "Get oil from the bench")
	equal(say({ wants = "Oil" }).needs, "Bench")
	equal(say({ wants = "Tyre", part = "Battery" }).action, "You have a battery")
	equal(say({ wants = "Tyre", part = "Battery" }).isBlocked, true)
	equal(PromptHints.of("PartsBench", { part = "Tyre", lies = "Tyre" }).action, "Put it back")
	equal(PromptHints.of("PartsBench", { part = "Tyre", lies = "Oil" }), nil)
end)

---------------------------------------------------------------- the map

case("the map: a bench with every part once, in reach, and out of everybody's way", function()
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	local found, solid = {}, nil
	for _, part in map:GetDescendants() do
		if part:HasTag("PartsBench") then
			local name = part:GetAttribute("Part")
			equal(found[name], nil, `{name} twice`)
			found[name] = part
		elseif part.Name == "PartsBenchBlock" then
			solid = part
		end
	end
	assert(solid and solid.CanCollide, "no bench to bump into")
	local last = -math.huge
	for _, name in RepairConfig.Order do
		local at = found[name].CFrame.Position
		assert(at.X > last, "not in the order of the shelf")
		last = at.X
		local stand = roblox.Vector3.new(at.X, 3.5, solid.CFrame.Position.Z + solid.Size.Z / 2 + 1.5)
		assert((stand - at).Magnitude < RepairConfig.BenchRange, `{name} is out of reach`)
	end
	for _, part in map:GetDescendants() do
		if part:HasTag("Door") or part:HasTag("AutoDoor") or part:HasTag("HidingSpot") then
			local gap = part.CFrame.Position - solid.CFrame.Position
			assert(
				math.max(math.abs(gap.X) - solid.Size.X / 2, math.abs(gap.Z)) > 3,
				`in front of {part.Name}`
			)
		end
	end
end)

---------------------------------------------------------------- a shift

local function boot(names: { string }?, prepare: ((any) -> ())?)
	local engine, players = Play.boot(names or { "Casey" }, nil, nil, function(engine)
		Hear.import(engine)
		if prepare then
			prepare(engine)
		end
	end)
	return engine, players[1], players
end
-- For boot(): every car has this wrong with it, and its driver waits this long.
local function always(fault: string, patience: number?)
	return function(engine)
		local job = engine:require(engine.game:GetService("ReplicatedStorage").Shared.Logic.RepairJob)
		job.pick = function()
			return fault
		end
		if patience then
			job.crew = function()
				return { Share = 0, Patience = patience }
			end
		end
	end
end
local function bench(engine, name: string)
	for _, part in tagged(engine, "PartsBench") do
		if part:GetAttribute("Part") == name then
			return part
		end
	end
	return error(`no {name} on the bench`)
end
local function take(engine, player, name: string)
	local part = bench(engine, name)
	place(player, part.Position.X, part.Position.Z + 3)
	trigger(engine, part, player)
end
local function atCar(engine, player, part)
	place(player, part.Position.X, part.Position.Z - 4)
	trigger(engine, part, player)
end
-- Brings a car, and waits until it stands at the pump with something to repair.
local function broken(engine, player): (any, any)
	Play.command(engine, player, "Mechanic:Next")
	local part = waitUntil(engine, 60, "a broken car", function()
		return tagged(engine, "Repair")[1]
	end)
	return part, part.Parent
end
local function beam(car): any
	for _, item in car:GetDescendants() do
		if item:IsA("SpotLight") then
			return item
		end
	end
	return nil
end
local function gone(engine, car)
	waitUntil(engine, 60, "the car to leave", function()
		return not car.Parent
	end)
end

for name, fault in RepairConfig.Faults do
	case(`{name}: looked at, the part fetched and fitted, paid once, and it drives off`, function()
		local engine, player = boot({ "Casey" }, always(name))
		local part, car = broken(engine, player)
		equal(car:GetAttribute("Fault"), name)
		equal(part:GetAttribute("Wants"), nil, "nobody has looked yet")
		equal(part.ProximityPrompt.ActionText, "Look at it")
		assert(
			table.find(Customers.Motorist.Lines[fault.Line], car:GetAttribute("Speech")),
			`{car:GetAttribute("Speech")}`
		)
		assert(beam(car) and beam(car).Enabled and beam(car).Brightness > 0.5, "it drives in the dark")
		local earned, reputation = state(engine, "Earnings"), state(engine, "Reputation")

		atCar(engine, player, part)
		equal(part:GetAttribute("Wants"), fault.Needs)
		equal(part.ProximityPrompt.ObjectText, fault.Found)
		near(part.ProximityPrompt:GetAttribute("HoldSeconds"), RepairConfig.FitSeconds, 0.001)
		assert(Play.notices(player):find(fault.Found, 1, true), Play.notices(player))

		-- With empty hands, and with a wrong part.
		atCar(engine, player, part)
		local wrong = if fault.Needs == "Tyre" then "Oil" else "Tyre"
		take(engine, player, wrong)
		equal(player:GetAttribute("Part"), wrong)
		assert(player.Character:FindFirstChild("CarPart"), "nothing in the hands")
		atCar(engine, player, part)
		equal(player:GetAttribute("Part"), wrong, "a wrong part was used up")
		equal(state(engine, "Earnings"), earned)

		take(engine, player, fault.Needs)
		equal(player:GetAttribute("Part"), fault.Needs, "not swapped")
		atCar(engine, player, part)
		equal(player:GetAttribute("Part"), nil)
		equal(player.Character:FindFirstChild("CarPart"), nil)
		equal(state(engine, "Earnings") - earned, fault.Price)
		equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Repaired)
		waitUntil(engine, 3, "the car to be whole", function()
			return car:GetAttribute("Fault") == nil
		end)
		near(beam(car).Brightness, 4, 0.01)
		equal(#tagged(engine, "Repair"), 0)
		gone(engine, car)
		equal(state(engine, "Earnings") - earned, fault.Price, "paid twice")

		-- The pump is free again.
		broken(engine, player)
		assertClean(engine)
	end)
end

case("nobody comes: the driver gives up once, and drives off as it came, with its lights on", function()
	local engine, player = boot({ "Casey" }, always("Battery", 0.3))
	local part, car = broken(engine, player)
	atCar(engine, player, part)
	take(engine, player, "Battery")
	local reputation = state(engine, "Reputation")
	waitUntil(engine, 200, "them to give up", function()
		return #tagged(engine, "Repair") == 0
	end)
	engine:run(0.3)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.WalkedOut)
	assert(beam(car).Enabled and beam(car).Brightness > 0.5)
	assert(
		table.find(Customers.Motorist.Lines.StillBroken, car:GetAttribute("Speech")),
		`{car:GetAttribute("Speech")}`
	)
	gone(engine, car)
	equal(player:GetAttribute("Part"), "Battery", "it vanished from the hands")
	take(engine, player, "Battery")
	equal(player:GetAttribute("Part"), nil, "it cannot be put back")
	assertClean(engine)
end)

case("two at one car: whoever is first fits it, and the other keeps their part", function()
	local engine, player, players = boot({ "Casey", "Robin" }, always("Oil"))
	local part = broken(engine, player)
	atCar(engine, player, part)
	for _, each in players do
		take(engine, each, "Oil")
		place(each, part.Position.X, part.Position.Z - 4)
	end
	local earned = state(engine, "Earnings")
	engine.signal(part.ProximityPrompt, "Triggered"):fire(nil, players[1])
	engine.signal(part.ProximityPrompt, "Triggered"):fire(nil, players[2])
	engine:run(0.3)
	equal(state(engine, "Earnings") - earned, RepairConfig.Faults.Oil.Price)
	equal(players[1]:GetAttribute("Part"), nil)
	equal(players[2]:GetAttribute("Part"), "Oil")
	assertClean(engine)
end)

case("hands: a part and a box never together, nobody runs with a part, and a fall empties them", function()
	local engine, player = boot()
	take(engine, player, "Tyre")
	Play.send(engine, player, "Move", table.find(MoveConfig.Paces, "Sprint"))
	engine:run(0.5)
	assert(player:GetAttribute("Pace") ~= "Sprint", "runs with a wheel")
	local crate = tagged(engine, "SupplyCrate")[1]
	place(player, crate.Position.X + 3, crate.Position.Z)
	trigger(engine, crate, player)
	equal(player:GetAttribute("Part"), nil)
	equal(player.Character:FindFirstChild("CarPart"), nil)
	assert(player:GetAttribute("BoxCount"), "no box")
	take(engine, player, "Oil")
	equal(player:GetAttribute("BoxCount"), nil)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	engine:run(8)
	equal(player:GetAttribute("Part"), nil)
	assertClean(engine)
end)

case("cheating and leaving: nothing from far away, no imaginary part, and nothing stays behind", function()
	local engine, player, players = boot({ "Casey", "Robin" }, always("Battery"))
	place(player, 0, 0)
	trigger(engine, bench(engine, "Battery"), player)
	equal(player:GetAttribute("Part"), nil)
	local part = broken(engine, player)
	place(player, 0, 0)
	trigger(engine, part, player)
	equal(part:GetAttribute("Wants"), nil, "looked at from inside the store")
	atCar(engine, player, part)
	local earned = state(engine, "Earnings")
	engine:asClient(player, function()
		player:SetAttribute("Part", "Battery")
	end)
	atCar(engine, player, part)
	equal(state(engine, "Earnings"), earned, "an imaginary battery")
	player:SetAttribute("Part", nil)
	take(engine, players[2], "Battery")
	engine:leave(players[2])
	engine:run(1)
	for _, thing in engine.workspace:GetDescendants() do
		assert(thing.Name ~= "CarPart", "a part is left in the air")
	end
	take(engine, player, "Battery")
	atCar(engine, player, part)
	equal(state(engine, "Earnings") - earned, RepairConfig.Faults.Battery.Price)
	assertClean(engine)
end)

case("the night ends with a car on the pump and a part in a hand: the next one starts clean", function()
	local engine, player = boot({ "Casey" }, always("Tyre"))
	local part = broken(engine, player)
	atCar(engine, player, part)
	take(engine, player, "Tyre")
	Play.command(engine, player, "Dawn")
	waitUntil(engine, 60, "the end", function()
		return state(engine, "State") ~= "Shift"
	end)
	engine:run(2)
	equal(player:GetAttribute("Part"), nil)
	equal(#tagged(engine, "Repair"), 0)
	equal(#tagged(engine, "Vehicle"), 0)
	take(engine, player, "Tyre")
	equal(player:GetAttribute("Part"), nil, "a part taken without a shift")
	assertClean(engine)
end)

case("both pumps taken: the test menu says so, and nothing is stuck", function()
	local engine, player = boot({ "Casey" }, always("Oil"))
	broken(engine, player)
	Play.command(engine, player, "Mechanic:Next")
	waitUntil(engine, 60, "the second car", function()
		return #tagged(engine, "Repair") == 2
	end)
	Play.command(engine, player, "Mechanic:Next")
	assert(Play.notices(player):find("No pump is free", 1, true), Play.notices(player))
	assertClean(engine)
end)

---------------------------------------------------------------- what players see and hear

case("the screen: the list, the prompts and the marks say what is wanted, and it fits a phone", function()
	local engine, player = boot({ "Casey" }, always("Oil"))
	local Input = roblox.Enum.ProximityPromptInputType
	local function look(thing, away: number, input: any?): string
		place(player, thing.Position.X, thing.Position.Z + away)
		engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(function(owner)
			return owner == player
		end, thing.ProximityPrompt, input or Input.Keyboard)
		engine:run(0.1)
		local text =
			`{Play.item(player, "Prompts", "Object").Text} / {Play.item(player, "Prompts", "Action").Text}`
		if input == Input.Touch then
			Play.assertFitsPhone(engine, player, "Prompts")
		end
		engine.signal(thing.ProximityPrompt, "PromptHidden"):fire()
		engine:run(0.1)
		return text
	end
	local function lists(text: string): boolean
		for _, label in Play.gui(player, "Crew"):GetDescendants() do
			if label:IsA("TextLabel") and label.Text == text then
				return true
			end
		end
		return false
	end
	local part, car = broken(engine, player)
	engine:run(0.6)
	assert(lists("Broken car") and lists("look at it"), "not on the list")
	engine:run(15) -- until the crew list has shown itself, as it does when a shift starts
	local smoke = car.PrimaryPart:FindFirstChild("Hood")
	assert(smoke and smoke:FindFirstChildOfClass("ParticleEmitter").Enabled, "no smoke")
	equal(look(part, -4), "Broken car / Look at it")
	atCar(engine, player, part)
	engine:run(0.6)
	assert(lists("needs oil"), "the list does not say what it needs")
	equal(look(part, -4), "It has no oil left / Get oil from the bench")
	look(part, -4, Input.Touch)
	take(engine, player, "Battery")
	equal(look(part, -4), "It has no oil left / You have a battery")
	equal(look(bench(engine, "Battery"), 3), "Car parts: battery / Put it back")
	equal(look(bench(engine, "Oil"), 3), "Car parts: oil / Take it")
	take(engine, player, "Oil")
	equal(look(part, -4), "It has no oil left / Fill in the oil")
	local from = engine.time
	atCar(engine, player, part)
	engine:run(1)
	assert(next(Hear.since(engine, from, player)), "it is silent")
	equal(smoke:FindFirstChildOfClass("ParticleEmitter").Enabled, false, "it still smokes")
	assertClean(engine)
end)

---------------------------------------------------------------- whole nights

case("night 1: every car runs, and on night 2 one breaks down", function()
	for night = 1, 2 do
		local engine, players = Play.boot({ "Casey", "Robin", "Sam", "Alex" }, 600, 5, function(engine)
			engine.workspace:SetAttribute("TestNight", night)
			local job = engine:require(engine.game:GetService("ReplicatedStorage").Shared.Logic.RepairJob)
			job.crew = function()
				return { Share = 0.5, Patience = 1.4 }
			end
		end)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came = {}, false
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		Bot.run(engine, bots, 620, function()
			came = came or #tagged(engine, "Repair") > 0
			return state(engine, "State") ~= "Shift" or (night == 2 and came)
		end)
		equal(came, night == 2, `night {night}`)
		assertClean(engine)
	end
end)

for _, crew in
	{ { "Casey" }, { "Casey", "Robin" }, { "Casey", "Robin", "Sam" }, { "Casey", "Robin", "Sam", "Alex" } }
do
	case(`a whole night with {#crew}: cars break down, are repaired, and the night goes well`, function()
		local engine, players = Play.boot(crew, 900, 20 + #crew)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came, fixed, most, seen = {}, 0, 0, 0, {}
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		Bot.run(engine, bots, 960, function()
			local cars = tagged(engine, "Repair")
			most = math.max(most, #cars)
			for _, part in cars do
				if not seen[part] then
					seen[part] = "Broken"
					came += 1
				end
			end
			for _, car in tagged(engine, "Vehicle") do
				for part, how in seen do
					if how == "Broken" and part.Parent == nil and car:GetAttribute("Speech") then
						local lines = Customers.Motorist.Lines
						if table.find(lines.Repaired, car:GetAttribute("Speech")) then
							seen[part] = "Repaired"
							fixed += 1
						elseif table.find(lines.StillBroken, car:GetAttribute("Speech")) then
							seen[part] = "Left"
						end
					end
				end
			end
			return state(engine, "State") ~= "Shift"
		end)
		print(`        ({came} broke down, {fixed} repaired; {Bot.results(players[1])[1]})`)
		equal(state(engine, "State"), "Results")
		assert(most <= 1, "two at once: no pump left")
		if #crew > 1 and came > 1 then
			assert(fixed >= 0.5 * came, `{fixed} of {came} were repaired`)
		end
		assertClean(engine)
	end)
end

Check.finish()
