--[[
	The coffee counter: guests who sit down there, and the player who brews, carries and serves.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/coffee
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Play = require("./play")
local load = require("./load")
local CoffeeConfig = load("src/shared/Config/CoffeeConfig")
local Customers = load("src/shared/Config/Customers")
local StationConfig = load("src/shared/Config/StationConfig")
local ArrivalSchedule = load("src/shared/Logic/ArrivalSchedule")
local CoffeeJob = load("src/shared/Logic/CoffeeJob")
local PromptHints = load("src/shared/Logic/PromptHints")
local case, equal, near = Check.case, Check.equal, Check.near
local tagged, trigger, place, state, waitUntil, assertClean =
	Play.tagged, Play.trigger, Play.place, Play.state, Play.waitUntil, Play.assertClean
local v = roblox.Vector3.new

local function random(seed: number): () -> number
	local n = seed * 7919 + 1
	return function()
		n = n * 16807 % 2147483647
		return n / 2147483647
	end
end

---------------------------------------------------------------- the rules

case("the pot: brews once, pours what it holds, and stands still without power", function()
	local pot = CoffeeJob.pot(CoffeeConfig)
	equal(pot:pour(), false, "from an empty pot")
	equal(pot:brew(100), true)
	equal(pot:brew(101), false, "twice at once")
	equal(pot:update(100 + CoffeeConfig.BrewSeconds - 0.1), false)
	pot:setPower(false, 104)
	equal(pot:isBrewing(), true)
	equal(pot:update(1000), false, "in the dark")
	pot:setPower(false, 1001)
	pot:setPower(true, 2000)
	equal(pot:update(2000 + CoffeeConfig.BrewSeconds - 4 - 0.1), false)
	equal(pot:update(2000 + CoffeeConfig.BrewSeconds - 4), true)
	equal(pot:update(3000), false, "ready only once")
	for _ = 1, CoffeeConfig.PotCups do
		equal(pot:brew(3000), false, "while there is coffee")
		equal(pot:pour(), true)
	end
	equal(pot:pour(), false)
	equal(pot:brew(3000), true)
end)

case("an order: takes only what is wanted, from one tray or two, and is paid once", function()
	local order = CoffeeJob.order(CoffeeConfig, { "Cup", "Pie" })
	equal(order.price, CoffeeConfig.Things.Cup.Price + CoffeeConfig.Things.Pie.Price)
	equal(#order:serve({}), 0)
	local tray = { Pie = true }
	equal(table.concat(order:serve(tray), ","), "Pie")
	equal(next(tray), nil, "it is gone from the tray")
	equal(#order:serve({ Pie = true }), 0, "a second slice")
	equal(order:settle(), nil, "not everything is there")
	local both = { Cup = true, Pie = true }
	equal(table.concat(order:serve(both), ","), "Cup")
	equal(both.Pie, true, "what nobody wants stays on the tray")
	equal(order:settle(), order.price)
	equal(order:settle(), nil, "paid twice")
end)

case("words: what is on a tray and what is wanted read the same everywhere", function()
	equal(CoffeeJob.words(CoffeeConfig, { Pie = true, Cup = true }), "coffee and pie")
	equal(CoffeeJob.words(CoffeeConfig, {}), nil)
	local text = CoffeeJob.encode(CoffeeConfig, { Pie = true, Cup = true })
	equal(text, "Cup,Pie")
	equal(CoffeeJob.encode(CoffeeConfig, CoffeeJob.decode(text)), text)
	equal(next(CoffeeJob.decode(nil)), nil)
	-- Everybody who can come here can say every order, in words that name the thing.
	for name, customer in Customers do
		if customer.Behaviour == "Shopper" and not customer.Case then
			for _, order in CoffeeConfig.Orders do
				local lines = customer.Lines[order.Line]
				assert(lines and #lines > 0, `{name} cannot say {order.Line}`)
				for _, line in lines do
					assert(#line <= 52, line)
				end
			end
		end
	end
end)

case("choosing: every order comes, as often as its weight says", function()
	local rolls, counts, total = random(4), {}, 0
	for _ = 1, 9000 do
		local order = CoffeeJob.choose(CoffeeConfig, rolls)
		counts[order] = (counts[order] or 0) + 1
	end
	for _, order in CoffeeConfig.Orders do
		total += order.Weight
	end
	for _, order in CoffeeConfig.Orders do
		near(counts[order] / 9000, order.Weight / total, 0.02, order.Line)
	end
	equal(CoffeeJob.crew(CoffeeConfig, 0), CoffeeConfig.Crew[1])
	equal(CoffeeJob.crew(CoffeeConfig, 9), CoffeeConfig.Crew[4])
end)

case("arrivals: rare alone, more with a crew, and never more customers than before", function()
	local shares = {}
	for players = 1, 4 do
		local crew = CoffeeJob.crew(CoffeeConfig, players)
		local function count(stools: number): (number, number)
			local all, diners = 0, 0
			for night = 1, 40 do
				local schedule = ArrivalSchedule.new(StationConfig.Arrivals, 0, random(night))
				for now = 0, 1080 do
					local kind = schedule:poll(now, now / 1080, {
						players = players,
						shoppers = 0,
						freePumps = 2,
						stools = stools,
						coffeeShare = crew.Share,
					})
					all += if kind then 1 else 0
					diners += if kind == "Diner" then 1 else 0
				end
			end
			return all / 40, diners / 40
		end
		local all, diners = count(1)
		local before, none = count(0)
		equal(none, 0, "without a free stool")
		near(all, before, 1, `customers a night for {players}`)
		shares[players] = diners
	end
	print(
		string.format(
			"        (guests a night, for 1 to 4 players: %.1f, %.1f, %.1f, %.1f)",
			table.unpack(shares)
		)
	)
	assert(shares[1] >= 2 and shares[1] <= 5, "alone it should be rare")
	assert(shares[2] > 2 * shares[1] and shares[4] > shares[2], "a crew has more")
end)

case("prompts: say what this player can do now", function()
	local function hint(kind: string, facts)
		return PromptHints.of(kind, facts)
	end
	equal(hint("CoffeeMachine", { cups = 0 }), nil, "the server's words")
	equal(hint("CoffeeMachine", { cups = 0, isBrewing = true }).isBlocked, true)
	equal(hint("CoffeeMachine", { cups = 3, tray = "Cup" }).isBlocked, true)
	equal(hint("CoffeeMachine", { cups = 0, tray = "Cup" }), nil, "the next pot can be brewed")
	equal(hint("CoffeeMachine", { cups = 3, box = 4 }).object, "Your box goes away")
	equal(hint("PieStand", { tray = "Pie" }).isBlocked, true)
	equal(hint("CoffeeSeat", { wants = "Cup,Pie", tray = "Cup,Pie" }).action, "Serve coffee and pie")
	equal(hint("CoffeeSeat", { wants = "Cup,Pie", tray = "Pie" }).action, "Serve pie")
	equal(hint("CoffeeSeat", { wants = "Cup" }).action, "Pour a cup first")
	equal(hint("CoffeeSeat", { wants = "Pie", tray = "Cup" }).action, "Take a slice first")
	equal(hint("CoffeeSeat", { wants = "Pie", tray = "Cup" }).isBlocked, true)
end)

case("the map: three stools, a machine and a pie, all in reach of somebody behind the counter", function()
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	local found = { CoffeeSeat = {}, CoffeeMachine = {}, PieStand = {} }
	local maren
	for _, part in map:GetDescendants() do
		for tag, list in found do
			if part:HasTag(tag) then
				table.insert(list, part)
			end
		end
		if part:HasTag("ResidentSpot") and part:GetAttribute("Who") == "Maren" then
			maren = part
		end
	end
	equal(#found.CoffeeSeat, 3)
	equal(#found.CoffeeMachine, 1)
	equal(#found.PieStand, 1)
	local ids = {}
	for _, seat in found.CoffeeSeat do
		assert(not ids[seat:GetAttribute("SeatId")], "two stools with one number")
		ids[seat:GetAttribute("SeatId")] = true
		local stool = map.Motel[`CoffeeStool{seat:GetAttribute("SeatId")}`]
		assert(
			(stool.CFrame.Position - seat:GetAttribute("Stool")).Magnitude < 0.05,
			"it is not at its stool"
		)
	end
	for _, list in found do
		for _, part in list do
			local behind = v(part.CFrame.Position.X, 3.5, -5.9)
			assert(
				(behind - part.CFrame.Position).Magnitude < CoffeeConfig.Range - 1,
				`{part.Name} is far away`
			)
		end
	end
	assert(maren.CFrame.Position.Z > 0, "Maren still stands where the crew works")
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
local function parts(engine)
	return tagged(engine, "CoffeeMachine")[1], tagged(engine, "PieStand")[1]
end
local function behind(player, part)
	place(player, part.Position.X, -6)
end
local function use(engine, player, part)
	behind(player, part)
	trigger(engine, part, player)
end
-- Brings somebody in, and waits until they have said what they want.
local function guest(engine, player, wants: string?): (any, any)
	for _ = 1, 40 do
		local known = {}
		for _, seat in tagged(engine, "CoffeeSeat") do
			known[seat] = seat:GetAttribute("Wants") ~= nil
		end
		Play.command(engine, player, "Coffee:Next")
		local seat = waitUntil(engine, 60, "somebody who wants something", function()
			for _, seat in tagged(engine, "CoffeeSeat") do
				if seat:GetAttribute("Wants") and not known[seat] then
					return seat
				end
			end
			return nil
		end)
		local model
		for _, other in Play.walkers(engine) do
			if
				other:GetAttribute("Seat")
				and math.abs(other.HumanoidRootPart.Position.X - seat.Position.X) < 0.5
			then
				model = other
			end
		end
		assert(model, "nobody sits where somebody ordered")
		if not wants or seat:GetAttribute("Wants") == wants then
			return seat, model
		end
		-- Not the one this test needs: they are served and go.
		for name in CoffeeJob.decode(seat:GetAttribute("Wants")) do
			local machine, pie = parts(engine)
			if name == "Pie" then
				use(engine, player, pie)
			else
				if machine:GetAttribute("Cups") == 0 then
					use(engine, player, machine)
					engine:run(CoffeeConfig.BrewSeconds + 0.5)
				end
				use(engine, player, machine)
			end
		end
		use(engine, player, seat)
		waitUntil(engine, 90, "them to leave", function()
			return not model.Parent
		end)
	end
	error(`nobody wanted {wants}`)
end
local function brewed(engine, player)
	local machine = parts(engine)
	if machine:GetAttribute("Cups") == 0 then
		use(engine, player, machine)
		engine:run(CoffeeConfig.BrewSeconds + 0.5)
	end
	equal(machine:GetAttribute("Cups"), CoffeeConfig.PotCups)
end

case("a guest: sits down, orders, is served coffee and pie, pays, eats, and leaves nothing behind", function()
	local engine, player = boot()
	local machine, pie = parts(engine)
	equal(machine.ProximityPrompt.ActionText, "Brew a pot")
	local seat, model = guest(engine, player, "Cup,Pie")
	local earned, reputation = state(engine, "Earnings"), state(engine, "Reputation")
	-- On the seat of the stool, looking at the counter.
	local stool = seat:GetAttribute("Stool")
	equal(model:GetAttribute("Seat"), seat:GetAttribute("Seat"))
	assert(((model.HumanoidRootPart.Position - stool) * v(1, 0, 1)).Magnitude < 0.05, "beside the stool")
	assert(model.HumanoidRootPart.CFrame.LookVector.Z < -0.99, "does not face the counter")
	equal(model.HumanoidRootPart.Anchored, true)
	assert(model:GetAttribute("Speech"):lower():find("coffee"), model:GetAttribute("Speech"))
	equal(seat.ProximityPrompt.Enabled, true)
	equal(seat.ProximityPrompt.ObjectText, "Wants coffee and pie")
	engine:run(1)
	equal(model:GetAttribute("Patience"), 1)
	-- The bar goes down from the beginning, although they wait longer than at the register.
	engine:run(12)
	assert(model:GetAttribute("Patience") < 1, "the bar stands still")

	use(engine, player, seat)
	assert(Play.notices(player):find("They want coffee and pie", 1, true), Play.notices(player))
	brewed(engine, player)
	equal(machine.ProximityPrompt.ActionText, "Pour a cup")
	use(engine, player, machine)
	equal(player:GetAttribute("Tray"), "Cup")
	equal(machine:GetAttribute("Cups"), CoffeeConfig.PotCups - 1)
	use(engine, player, machine)
	equal(machine:GetAttribute("Cups"), CoffeeConfig.PotCups - 1, "a second cup on the same tray")
	use(engine, player, pie)
	equal(player:GetAttribute("Tray"), "Cup,Pie")
	assert(player.Character:FindFirstChild("CoffeeTray"):FindFirstChild("Cup"), "no cup to be seen")
	use(engine, player, seat)
	equal(player:GetAttribute("Tray"), nil)
	equal(player.Character:FindFirstChild("CoffeeTray"), nil)
	equal(seat:GetAttribute("Wants"), nil)
	equal(state(engine, "Earnings") - earned, CoffeeConfig.Things.Cup.Price + CoffeeConfig.Things.Pie.Price)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Served)
	trigger(engine, seat, player)
	equal(
		state(engine, "Earnings") - earned,
		CoffeeConfig.Things.Cup.Price + CoffeeConfig.Things.Pie.Price,
		"paid twice"
	)

	engine:run(5)
	equal(model:GetAttribute("Doing"), "Sip")
	local cup = model.RightHand:FindFirstChild("Cup")
	assert(cup, "the cup is not in their hand")
	engine.draws = true
	engine:run(1.5) -- until it is up
	for _ = 1, 40 do
		engine:run(0.1)
		assert(cup.CFrame.YVector.Y > 0.9, "they spill it")
	end
	engine.draws = false
	waitUntil(engine, 90, "them to leave", function()
		return not model.Parent
	end)
	for _, item in engine.workspace:GetDescendants() do
		assert(item.Name ~= "Cup" and item.Name ~= "Pie", `{item:GetFullName()} stays behind`)
	end
	assertClean(engine)
end)

case("a crew: one brings the coffee and the other the pie, and both see what is missing", function()
	local engine, player, players = boot({ "Casey", "Robin" })
	local other = players[2]
	local machine, pie = parts(engine)
	local seat = guest(engine, player, "Cup,Pie")
	brewed(engine, player)
	use(engine, player, machine)
	use(engine, other, pie)
	use(engine, player, seat)
	equal(seat:GetAttribute("Wants"), "Pie")
	equal(seat.ProximityPrompt.ObjectText, "Wants pie")
	local earned = state(engine, "Earnings")
	use(engine, player, seat)
	equal(state(engine, "Earnings"), earned, "not everything is there yet")
	use(engine, other, seat)
	equal(state(engine, "Earnings") - earned, CoffeeConfig.Things.Cup.Price + CoffeeConfig.Things.Pie.Price)
	-- Two want the last cup at the same time.
	while machine:GetAttribute("Cups") > 1 do
		use(engine, player, machine)
		Play.root(player).Parent:FindFirstChild("CoffeeTray"):Destroy()
		engine:run(0.1)
	end
	behind(player, machine)
	behind(other, machine)
	for _, who in { player, other } do
		engine.signal(machine.ProximityPrompt, "Triggered"):fire(nil, who)
	end
	engine:run(0.2)
	local count = (if player:GetAttribute("Tray") then 1 else 0)
		+ (if other:GetAttribute("Tray") then 1 else 0)
	equal(count, 1, "cups from one cup")
	assertClean(engine)
end)

case("hands: a box or a tray, never both, and nobody runs with either", function()
	local engine, player = boot()
	local _, pie = parts(engine)
	local crate = tagged(engine, "SupplyCrate")[1]
	local function take(part)
		local at = part.Position
		place(player, at.X + 2, at.Z + 3)
		trigger(engine, part, player)
	end
	take(crate)
	assert(player:GetAttribute("BoxCount"), "no box")
	use(engine, player, pie)
	equal(player:GetAttribute("BoxCount"), nil, "still a box")
	equal(player.Character:FindFirstChild("StockBox"), nil)
	equal(player:GetAttribute("Tray"), "Pie")
	Play.send(engine, player, "Move", 2)
	engine:run(0.3)
	assert(player:GetAttribute("Pace") ~= "Sprint", "runs with a tray")
	take(crate)
	equal(player:GetAttribute("Tray"), nil, "still a tray")
	equal(player.Character:FindFirstChild("CoffeeTray"), nil)
	assert(player:GetAttribute("BoxCount"), "the box went away as well")
	assertClean(engine)
end)

case("nobody comes: they walk out once, and it costs the same as at the register", function()
	local engine, player = boot()
	local seat, model = guest(engine, player)
	local earned = state(engine, "Earnings")
	local crew = CoffeeConfig.Crew[1]
	local waited = engine.time
	-- Nobody works at the register either: only the moment itself counts.
	local reputation, now = nil, state(engine, "Reputation")
	waitUntil(engine, 200 * crew.Patience, "them to give up", function()
		reputation, now = now, state(engine, "Reputation")
		return seat:GetAttribute("Wants") == nil
	end)
	local patience = Customers[model:GetAttribute("Style")].Patience * crew.Patience
	near(engine.time - waited, patience, 4, "seconds of patience")
	equal(now - reputation, StationConfig.Reputation.WalkedOut)
	equal(state(engine, "Earnings"), earned)
	waitUntil(engine, 60, "them to leave", function()
		return not model.Parent
	end)
	assertClean(engine)
end)

case("no power: nothing brews, and a pot that was on goes on afterwards", function()
	local engine, player = boot()
	local machine = parts(engine)
	use(engine, player, machine)
	engine:run(3)
	Play.command(engine, player, "Event:Blackout")
	waitUntil(engine, 40, "the dark", function()
		return state(engine, "Power") == false
	end)
	if machine:GetAttribute("Cups") == 0 then
		-- It went dark first: the pot waits for the power.
		engine:run(CoffeeConfig.BrewSeconds + 2)
		equal(machine:GetAttribute("Cups"), 0, "it brews in the dark")
		equal(machine:GetAttribute("Brewing"), true)
		equal(machine:GetAttribute("ReadyAt"), nil, "it steams in the dark")
		local generator = tagged(engine, "Generator")[1]
		place(player, generator.Position.X, generator.Position.Z + 5)
		trigger(engine, generator, player)
		equal(state(engine, "Power"), true)
		engine:run(CoffeeConfig.BrewSeconds + 0.5)
		equal(machine:GetAttribute("Cups"), CoffeeConfig.PotCups)
		Play.command(engine, player, "Event:Blackout")
		waitUntil(engine, 40, "the dark again", function()
			return state(engine, "Power") == false
		end)
	end
	while machine:GetAttribute("Cups") > 0 do
		use(engine, player, machine)
		if player.Character:FindFirstChild("CoffeeTray") then
			player.Character.CoffeeTray:Destroy()
		end
		engine:run(0.1)
	end
	use(engine, player, machine)
	equal(machine:GetAttribute("Brewing"), nil)
	assert(Play.notices(player):find("No power", 1, true), Play.notices(player))
	assertClean(engine)
end)

local function anomaly(engine, player, tell: string)
	Play.command(engine, player, `Tell:{tell}`)
	return guest(engine, player)
end
local function report(engine, player, model, rule: number)
	place(player, model.HumanoidRootPart.Position.X, -6)
	trigger(engine, model.HumanoidRootPart, player)
	Play.press(engine, Play.item(player, "Report", `Rule{rule}`))
end

case("one that is not a person: sits with its back to the counter, and can be reported from there", function()
	local engine, player = boot()
	local seat, model = anomaly(engine, player, "FacesAway")
	assert(model.HumanoidRootPart.CFrame.LookVector.Z > 0.99, "it faces the counter")
	local reputation = state(engine, "Reputation")
	report(engine, player, model, 2)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Reported)
	equal(seat:GetAttribute("Wants"), nil, "it can still be served")
	equal(seat.ProximityPrompt.Enabled, false)
	waitUntil(engine, 60, "it to leave", function()
		return not model.Parent
	end)
	equal(model:GetAttribute("Seat"), nil)
	assertClean(engine)
end)

case("one that slides, one that knows a name, and a person who is reported by mistake", function()
	local engine, player = boot()
	Play.command(engine, player, "Tell:NoSteps")
	local before = engine.evidence
	local _, slider = guest(engine, player)
	assert(before ~= engine.evidence or engine.evidence[slider] == "NoSteps", "nobody would notice")
	equal(engine.evidence[slider], "NoSteps")
	local reputation = state(engine, "Reputation")
	report(engine, player, slider, 1)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Reported)

	local _, knows = anomaly(engine, player, "KnowsName")
	local order = knows:GetAttribute("Speech")
	assert(not order:find("Casey"), "first it says what it wants")
	place(player, 14, -6)
	waitUntil(engine, 20, "the name", function()
		return knows:GetAttribute("Speech"):find("Casey", 1, true)
	end)
	report(engine, player, knows, 3)

	local _, person = guest(engine, player)
	reputation = state(engine, "Reputation")
	report(engine, player, person, 1)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.ReportedWrongly)
	waitUntil(engine, 90, "all of them to leave", function()
		return not slider.Parent and not knows.Parent and not person.Parent
	end)
	assertClean(engine)
end)

case("served by mistake: it pays and thanks like anybody, and nothing says what it was", function()
	local engine, player = boot()
	local machine, pie = parts(engine)
	local seat, model = anomaly(engine, player, "FacesAway")
	local earned = state(engine, "Earnings")
	brewed(engine, player)
	use(engine, player, machine)
	use(engine, player, pie)
	use(engine, player, seat)
	equal(seat:GetAttribute("Wants"), nil)
	assert(state(engine, "Earnings") > earned, "it did not pay")
	local notices = Play.notices(player):lower()
	for _, word in { "not a person", "anomaly", "mistake" } do
		assert(not notices:find(word, 1, true), notices)
	end
	assert(model:GetAttribute("Speech") ~= "...", "it gives itself away")
	assertClean(engine)
end)

case("cheating: from far away, while nobody asked, or on somebody's behalf, nothing happens", function()
	local engine, player = boot()
	local machine, pie = parts(engine)
	place(player, -20, 14)
	trigger(engine, machine, player)
	equal(machine:GetAttribute("Brewing"), nil, "from the other side of the store")
	trigger(engine, pie, player)
	equal(player:GetAttribute("Tray"), nil)
	-- A stool where nobody sits, and a tray that only this device believes in.
	local earned = state(engine, "Earnings")
	for _, seat in tagged(engine, "CoffeeSeat") do
		use(engine, player, seat)
	end
	local seat = guest(engine, player)
	engine:asClient(player, function()
		player:SetAttribute("Tray", "Cup,Pie")
	end)
	use(engine, player, seat)
	equal(state(engine, "Earnings"), earned)
	assert(seat:GetAttribute("Wants"), "an imaginary cup was served")
	player:SetAttribute("Tray", nil)
	-- Nobody who is down can pour.
	use(engine, player, machine)
	engine:run(CoffeeConfig.BrewSeconds + 1)
	Play.command(engine, player, "Down")
	local cups = machine:GetAttribute("Cups")
	use(engine, player, machine)
	equal(machine:GetAttribute("Cups"), cups)
	assertClean(engine)
end)

case("leaving: the tray goes with the player, and the guest is served by the next one", function()
	local engine, player, players = boot({ "Casey", "Robin" })
	local machine, pie = parts(engine)
	local seat = guest(engine, player)
	brewed(engine, player)
	use(engine, players[2], machine)
	use(engine, players[2], pie)
	engine:leave(players[2])
	engine:run(1)
	local earned = state(engine, "Earnings")
	use(engine, player, machine)
	use(engine, player, pie)
	use(engine, player, seat)
	assert(state(engine, "Earnings") > earned)
	-- And somebody who falls and gets a new body has an empty hand.
	use(engine, player, pie)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	engine:run(8)
	equal(player:GetAttribute("Tray"), nil)
	assertClean(engine)
end)

case("the night ends in the middle of everything, and the next one starts clean", function()
	local engine, player = boot()
	local machine, pie = parts(engine)
	guest(engine, player)
	Play.command(engine, player, "Coffee:Next") -- on the way
	engine:run(8)
	use(engine, player, machine)
	use(engine, player, pie)
	Play.command(engine, player, "Dawn")
	waitUntil(engine, 60, "the end", function()
		return state(engine, "State") ~= "Shift"
	end)
	engine:run(1)
	equal(#Play.walkers(engine), 0)
	equal(player:GetAttribute("Tray"), nil)
	equal(machine:GetAttribute("Cups"), nil)
	equal(machine:GetAttribute("Brewing"), nil)
	for _, seat in tagged(engine, "CoffeeSeat") do
		equal(seat:GetAttribute("Wants"), nil)
		equal(seat.ProximityPrompt.Enabled, false)
	end
	for _, name in { "Cup", "Pie", "CoffeeTray" } do
		equal(engine.workspace:FindFirstChild(name), nil, name)
	end
	assertClean(engine)
end)

case("the stools of Tomasz and Mr. Briggs stay theirs, also while they are away", function()
	local engine, player = boot()
	Play.command(engine, player, "Resident:Everyone")
	engine:run(1)
	for _ = 1, 3 do
		Play.command(engine, player, "Coffee:Next")
	end
	assert(Play.notices(player):find("No stool", 1, true), Play.notices(player))
	engine:run(30)
	local sitting = {}
	for _, model in Play.walkers(engine) do
		if model:GetAttribute("Seat") then
			table.insert(sitting, model.HumanoidRootPart.Position.X)
		end
	end
	equal(#sitting, 1, "guests on one free stool")
	near(sitting[1], 13.9, 0.1, "the one in the middle")
	assertClean(engine)
end)

---------------------------------------------------------------- what players see and hear

case("the screen: the crew list names the job, prompts say what is missing, and it fits a phone", function()
	local engine, player = boot()
	local machine, pie = parts(engine)
	local keyboard = roblox.Enum.ProximityPromptInputType.Keyboard
	local function look(part, input: any?): string
		behind(player, part)
		engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(function(owner)
			return owner == player
		end, part.ProximityPrompt, input or keyboard)
		engine:run(0.1)
		local object, action =
			Play.item(player, "Prompts", "Object").Text, Play.item(player, "Prompts", "Action").Text
		return `{object} / {action}`
	end
	local function away(part)
		engine.signal(part.ProximityPrompt, "PromptHidden"):fire()
		engine:run(0.1)
	end
	local seat = guest(engine, player, "Cup,Pie")
	local found = false
	for _, label in Play.gui(player, "Crew"):GetDescendants() do
		found = found or (label:IsA("TextLabel") and label.Text == "Coffee counter")
	end
	assert(found, "the crew list does not mention it")
	equal(look(seat), "Wants coffee and pie / Pour a cup first")
	away(seat)
	equal(look(machine), "Coffee machine / Brew a pot")
	local from = engine.time
	trigger(engine, machine, player)
	equal(Play.item(player, "Prompts", "Action").Text, "Brewing...")
	engine:run(1)
	equal(machine:FindFirstChild("Steam").Enabled, true)
	engine:run(CoffeeConfig.BrewSeconds)
	equal(machine:FindFirstChild("Steam").Enabled, false)
	equal(Play.item(player, "Prompts", "Object").Text, `Coffee, {CoffeeConfig.PotCups} cups left`)
	trigger(engine, machine, player)
	equal(Play.item(player, "Prompts", "Action").Text, "You have a coffee")
	away(machine)
	look(machine, roblox.Enum.ProximityPromptInputType.Touch)
	Play.assertFitsPhone(engine, player, "Prompts")
	away(machine)
	equal(look(pie), "Pie / Take a slice")
	away(pie)
	equal(look(seat), "Wants coffee and pie / Serve coffee")
	away(seat)
	local heard = Hear.since(engine, from, player)
	assert(heard.PumpFlow, "the machine is silent")
	assert(heard.Nozzle, "nobody hears the cup")
	assertClean(engine)
end)

case("the walk: nobody goes through a wall or the counter, and sitting down is smooth", function()
	local engine, player = boot()
	local walls = {}
	for _, part in engine.workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Size.Y > 1.5 and not part:HasTag("Boundary") then
			if
				not part:HasTag("Door")
				and not part:HasTag("AutoDoor")
				and not part.Name:find("CoffeeStoolBlock")
			then
				table.insert(walls, part)
			end
		end
	end
	engine.walls = walls
	table.clear(engine.collisions)
	place(player, 14, -6)
	for _ = 1, 3 do
		Play.command(engine, player, "Coffee:Next")
	end
	local hasSat = false
	waitUntil(engine, 300, "all three to sit and give up", function()
		local sits = false
		for _, model in Play.walkers(engine) do
			sits = sits or model:GetAttribute("Seat") ~= nil
		end
		hasSat = hasSat or sits
		return hasSat and not sits
	end)
	engine:run(15) -- they leave
	engine.walls = nil
	local met = {}
	for wall, where in engine.collisions do
		-- Whoever takes something from a shelf stands right in front of it.
		if not wall:find("ShelfSpine") and not wall:find("Refrigerator") then
			table.insert(met, `{wall} at {where}`)
		end
	end
	equal(table.concat(met, ", "), "")
	assertClean(engine)
end)

case("sitting down and getting up: smooth on the screen, also from far away", function()
	for _, z in { -6, -30 } do
		local engine, player = boot()
		place(player, 14, z)
		local known = {}
		for _, other in Play.walkers(engine) do
			known[other] = true
		end
		Play.command(engine, player, "Coffee:Next")
		local model = waitUntil(engine, 10, "somebody", function()
			for _, other in Play.walkers(engine) do
				if not known[other] then
					return other
				end
			end
			return nil
		end)
		-- Until they are near the stools, then frame by frame until they are gone from them.
		waitUntil(engine, 60, "them to come near", function()
			return (model.HumanoidRootPart.Position - v(14, 3, 0)).Magnitude < 7
		end)
		engine.draws, engine.frame = true, 1 / 60
		engine:run(0.5)
		local last, most, hasSat, isUp = model.Head.CFrame.Position, 0, false, 0
		for i = 1, 60 * 200 do
			local isWaiting = hasSat and i > 300 and (model:GetAttribute("Patience") or 0) > 0.1
			engine.draws = not isWaiting -- the long wait on the stool is not what this is about
			engine:run(if isWaiting then 1 else 1 / 60)
			local at = model.Head.CFrame.Position
			most = math.max(most, if isWaiting then 0 else (at - last).Magnitude)
			last = at
			if model:GetAttribute("Seat") then
				hasSat = true
			elseif hasSat then
				isUp += 1
				if isUp > 90 then
					break
				end
			end
		end
		print(
			string.format("        (seen from z %d, the head moves %.2f studs in one frame at most)", z, most)
		)
		assert(isUp > 90, "never got up")
		assert(most < 0.4, `{most} studs in one frame`)
		assertClean(engine)
	end
end)

case("the next guest on the same stool keeps their order while the one before is still leaving", function()
	local engine, player = boot()
	Play.command(engine, player, "Resident:Everyone") -- one free stool
	engine:run(1)
	local machine, pie = parts(engine)
	local seat, first = guest(engine, player)
	brewed(engine, player)
	use(engine, player, machine)
	use(engine, player, pie)
	use(engine, player, seat)
	waitUntil(engine, 60, "them to get up", function()
		return first:GetAttribute("Seat") == nil
	end)
	engine:run(1)
	local again = guest(engine, player)
	equal(again, seat)
	waitUntil(engine, 60, "the first one to be gone", function()
		return not first.Parent
	end)
	assert(seat:GetAttribute("Wants"), "the order is gone")
	local earned = state(engine, "Earnings")
	use(engine, player, machine)
	use(engine, player, pie)
	use(engine, player, seat)
	assert(state(engine, "Earnings") > earned)
	assertClean(engine)
end)

---------------------------------------------------------------- whole nights

case("night 1: nobody comes to the coffee counter, and on night 2 somebody does", function()
	for night = 1, 2 do
		local engine, players = Play.boot({ "Casey", "Robin", "Sam", "Alex" }, 600, 3, function(engine)
			engine.workspace:SetAttribute("TestNight", night)
		end)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came = {}, {}
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		Bot.run(engine, bots, 620, function()
			for _, seat in tagged(engine, "CoffeeSeat") do
				came[night] = came[night] or seat:GetAttribute("Wants") ~= nil
			end
			return state(engine, "State") ~= "Shift" or (night == 2 and came[2])
		end)
		equal(came[night], night == 2, `night {night}`)
		assertClean(engine)
	end
end)

for _, crew in { { "Casey" }, { "Casey", "Robin", "Sam", "Alex" } } do
	case(`a whole night with {#crew}: guests come, are served, and the night goes well`, function()
		local engine, players = Play.boot(crew, 700, 11)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came, poured = {}, 0, 0
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		local seen = {}
		Bot.run(engine, bots, 760, function()
			for _, model in tagged(engine, "Customer") do
				if model:GetAttribute("Seat") and not seen[model] then
					seen[model] = "came"
					came += 1
				end
				if seen[model] == "came" and model:GetAttribute("Doing") then
					seen[model] = "served"
					poured += 1
				end
			end
			return state(engine, "State") ~= "Shift"
		end)
		print(
			`        ({came} came to the coffee counter, {poured} were served; {Bot.results(players[1])[1]})`
		)
		equal(state(engine, "State"), "Results")
		if #crew > 1 then
			assert(came >= 4, `only {came} came`)
			assert(poured >= 0.6 * came, `{poured} of {came} were served`)
		end
		assertClean(engine)
	end)
end

Check.finish()
