-- Rules that do not need Roblox.   Run: lune run tests/logic
local shortName = require("../src/client/UI/shortName")
local Check = require("./check")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Clock = require("../src/shared/Logic/Clock")
local GameFlow = require("../src/shared/Logic/GameFlow")
local RequestGate = require("../src/shared/Logic/RequestGate")
local ShiftSession = require("../src/shared/Logic/ShiftSession")
local ArrivalSchedule = require("../src/shared/Logic/ArrivalSchedule")
local CastList = require("../src/shared/Logic/CastList")
local Checkout = require("../src/shared/Logic/Checkout")
local CrewStatus = require("../src/shared/Logic/CrewStatus")
local Goals = require("../src/shared/Logic/Goals")
local Presence = require("../src/shared/Logic/Presence")
local Profile = require("../src/shared/Logic/Profile")
local Progress = require("../src/shared/Logic/Progress")
local SaveRecord = require("../src/shared/Logic/SaveRecord")
local Upgrades = require("../src/shared/Logic/Upgrades")
local AchievementConfig = require("../src/shared/Config/AchievementConfig")
local ProgressConfig = require("../src/shared/Config/ProgressConfig")
local UpgradeConfig = require("../src/shared/Config/UpgradeConfig")
local WorkLog = require("../src/shared/Logic/WorkLog")
local GoalConfig = require("../src/shared/Config/GoalConfig")
local TeamConfig = require("../src/shared/Config/TeamConfig")
local Director = require("../src/shared/Logic/Director")
local Flicker = require("../src/shared/Logic/Flicker")
local FuelJob = require("../src/shared/Logic/FuelJob")
local HunterBrain = require("../src/shared/Logic/HunterBrain")
local Inventory = require("../src/shared/Logic/Inventory")
local Keyframes = require("../src/shared/Logic/Keyframes")
local LanePath = require("../src/shared/Logic/LanePath")
local Ledger = require("../src/shared/Logic/Ledger")
local Money = require("../src/shared/Logic/Money")
local Objectives = require("../src/shared/Logic/Objectives")
local PromptHints = require("../src/shared/Logic/PromptHints")
local QueueLine = require("../src/shared/Logic/QueueLine")
local Verdict = require("../src/shared/Logic/Verdict")
local WaypointGraph = require("../src/shared/Logic/WaypointGraph")
local AnomalyConfig = require("../src/shared/Config/AnomalyConfig")
local EntityConfig = require("../src/shared/Config/EntityConfig")
local EventConfig = require("../src/shared/Config/EventConfig")
local StationConfig = require("../src/shared/Config/StationConfig")
local load = require("./load")
local Products = load("src/shared/Config/Products")
local Customers = load("src/shared/Config/Customers")
local Mood = load("src/shared/Config/MoodConfig")
local Vector3 = require("@lune/roblox").Vector3
local case, equal, near = Check.case, Check.equal, Check.near

case("clock maps any shift length onto midnight to 6 AM", function()
	for _, length in { 60, 120, 1080, 1500 } do
		equal(Clock.hourAt(0, length, 0, 6), 0)
		equal(Clock.hourAt(length / 2, length, 0, 6), 3)
		equal(Clock.hourAt(length, length, 0, 6), 6)
		equal(Clock.hourAt(length * 9, length, 0, 6), 6, "never passes the end")
		equal(Clock.hourAt(-5, length, 0, 6), 0, "never before the start")
	end
	equal(Clock.hourAt(1, 0, 0, 6), 6, "zero length does not divide by zero")
end)

case("clock text", function()
	equal(Clock.format(0), "12:00 AM")
	equal(Clock.format(0.5), "12:30 AM")
	equal(Clock.format(2.9999999999), "3:00 AM")
	equal(Clock.format(6), "6:00 AM")
	equal(Clock.format(12), "12:00 PM")
	equal(Clock.format(23.99), "11:59 PM")
end)

local function newFlow()
	local log = {}
	local flow = GameFlow.new(ShiftConfig, function(state)
		table.insert(log, state)
	end)
	return flow, log
end

case("flow: full loop, and ready is cleared for the next shift", function()
	local flow, log = newFlow()
	flow:addPlayer("a")
	flow:addPlayer("b")
	flow:setReady("a", true)
	flow:update(0)
	equal(flow.state, "Lobby", "one of two ready")
	flow:setReady("b", true)
	flow:update(1)
	equal(flow.state, "Intermission")
	flow:update(5.9)
	equal(flow.state, "Intermission")
	flow:update(6)
	equal(flow.state, "Shift")
	equal(flow:isReady("a"), false)
	flow:update(9999)
	equal(flow.state, "Shift", "only finishShift ends a shift")
	flow:finishShift(10000)
	equal(flow.state, "Results")
	flow:finishShift(10001)
	flow:update(10015)
	equal(flow.state, "Lobby")
	flow:update(10016)
	equal(flow.state, "Lobby", "does not restart by itself")
	equal(table.concat(log, ","), "Intermission,Shift,Results,Lobby")
end)

case("flow: un-readying or an unready joiner cancels the countdown", function()
	local flow = newFlow()
	flow:addPlayer("a")
	flow:setReady("a", true)
	flow:update(0)
	flow:setReady("a", false)
	flow:update(1)
	equal(flow.state, "Lobby")
	flow:setReady("a", true)
	flow:update(2)
	flow:addPlayer("b")
	flow:update(3)
	equal(flow.state, "Lobby")
	equal(flow:isReady("a"), true, "a does not have to press ready again")
end)

case("flow: an unready player leaving lets the rest start", function()
	local flow = newFlow()
	flow:addPlayer("a")
	flow:addPlayer("b")
	flow:setReady("a", true)
	flow:update(0)
	flow:removePlayer("b")
	flow:update(1)
	equal(flow.state, "Intermission")
end)

case("flow: everyone leaving returns to the lobby from any state", function()
	for _, stopAt in { "Intermission", "Shift", "Results" } do
		local flow = newFlow()
		flow:addPlayer("a")
		flow:setReady("a", true)
		flow:update(0)
		if stopAt ~= "Intermission" then
			flow:update(5)
		end
		if stopAt == "Results" then
			flow:finishShift(6)
		end
		equal(flow.state, stopAt)
		flow:removePlayer("a")
		flow:update(7)
		equal(flow.state, "Lobby")
	end
end)

case("flow: ready is refused outside the lobby and for strangers", function()
	local flow = newFlow()
	equal(flow:setReady("ghost", true), false)
	flow:addPlayer("a")
	flow:setReady("a", true)
	flow:update(0)
	flow:update(5)
	equal(flow:setReady("a", true), false)
end)

local function newSession()
	return ShiftSession.new({ startedAt = 100, length = 60, startHour = 0, endHour = 6 })
end

case("session: finishes exactly once", function()
	local s = newSession()
	equal(s:isTimeUp(159.9), false)
	equal(s:isTimeUp(160), true)
	equal(s:finish("Failed", 130), true)
	equal(s:finish("Survived", 160), false)
	equal(s:summary().outcome, "Failed")
	equal(s:summary().endedHour, 3)
end)

case("session: hours for late joiners, leavers and rejoiners", function()
	local s = newSession()
	s:addWorker(1, "Full", 100)
	s:addWorker(2, "Late", 130)
	s:addWorker(3, "Left", 100)
	s:removeWorker(3, 110)
	s:addWorker(4, "Back", 100)
	s:removeWorker(4, 110)
	s:addWorker(4, "Back", 150)
	s:finish("Survived", 175) -- a very late tick must not add hours
	local crew = s:summary().crew
	equal(#crew, 4)
	near(crew[1].hours, 6, 1e-6)
	near(crew[2].hours, 3, 1e-6)
	near(crew[3].hours, 1, 1e-6)
	near(crew[4].hours, 2, 1e-6)
end)

local LOBBY = { state = "Lobby", alive = true, distance = 5 }
local function gateCheck(args, rule, facts)
	return RequestGate.new():check("p", "x", args, rule, facts or LOBBY, 0)
end

case("gate: arguments", function()
	local rule = { args = { "boolean" } }
	equal(gateCheck(table.pack(true), rule), true)
	for _, bad in
		{ table.pack(), table.pack(nil), table.pack("true"), table.pack(true, true), table.pack({}) }
	do
		local ok, reason = gateCheck(bad, rule)
		equal(ok, false)
		equal(reason, "args")
	end
	local number = { args = { "number" } }
	equal(gateCheck(table.pack(3), number), true)
	for _, bad in { 0 / 0, math.huge, -math.huge } do
		equal(gateCheck(table.pack(bad), number), false)
	end
end)

case("gate: state, alive and distance", function()
	local rule = { states = { Shift = true }, needsAlive = true, maxDistance = 10 }
	local function reason(facts)
		return select(2, gateCheck(table.pack(), rule, facts))
	end
	equal(reason({ state = "Shift", alive = true, distance = 10 }), nil)
	equal(reason({ state = "Lobby", alive = true, distance = 1 }), "state")
	equal(reason({ state = "Shift", alive = false, distance = 1 }), "alive")
	equal(reason({ state = "Shift", alive = true, distance = 10.1 }), "distance")
	equal(reason({ state = "Shift", alive = true }), "distance", "unknown distance is refused")
end)

case("gate: spam is limited per player and recovers", function()
	local gate = RequestGate.new()
	local rule = { burst = 3, perSecond = 1 }
	local function try(player, now)
		return (gate:check(player, "x", table.pack(), rule, LOBBY, now))
	end
	for _ = 1, 3 do
		equal(try("a", 0), true)
	end
	equal(try("a", 0), false)
	equal(try("b", 0), true, "others are unaffected")
	equal(try("a", 1), true, "recovers")
	equal(try("a", 1), false)
	local allowed = 0
	for i = 1, 1000 do
		if try("c", i / 100) then
			allowed += 1
		end
	end
	assert(allowed <= 13, `10 s of spam let {allowed} through`)
end)

---------------------------------------------------------------- Phase 2

local function randomSource(seed: number): () -> number
	return function()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
end

case("money", function()
	equal(Money.format(0), "$0.00")
	equal(Money.format(5), "$0.05")
	equal(Money.format(12345), "$123.45")
end)

case("config: products and customers are complete", function()
	equal(#Products.List, 10)
	for i, product in Products.List do
		assert(product.Price > 0 and product.Price % 25 == 0, `{product.Name} price`)
		equal(Products.ByDisplay[i].Id, product.Id, "display ids are 1 to 10")
	end
	local shoppers = 0
	for name, c in Customers do
		assert(c.Behaviour == "Shopper" or c.Behaviour == "Driver", name)
		local isGuest = c.Case ~= nil
		assert(c.Patience > 20 and (c.Weight == 0) == isGuest, name)
		for _, kind in { "Greeting", "Thanks", "WalkOut" } do
			if kind == "Greeting" and isGuest then
				-- What a regular says is checked in tests/cast.
				assert(c.IsRegular or #c.Story > 0, `{name} has nothing to say`)
			else
				assert(#c.Lines[kind] > 0, `{name} has no {kind} line`)
			end
		end
		if c.Behaviour == "Shopper" then
			shoppers += if isGuest then 0 else 1
			assert(c.WalkSpeed and c.CardChance and #c.Lines.SoldOut > 0, name)
			if not c.IsRegular then
				assert(next(c.People) and c.Items[1] >= 1 and c.Items[2] <= 4, `{name} items`)
			end
		end
	end
	equal(shoppers, 3)
end)

case("checkout: totals, change and single payment, over 5,000 random baskets", function()
	local random = randomSource(11)
	for _ = 1, 5000 do
		local items, total = {}, 0
		for _ = 1, 1 + math.floor(random() * 4) do
			local product = Products.List[1 + math.floor(random() * 10)]
			table.insert(items, { id = product.Id, name = product.Name, price = product.Price })
			total += product.Price
		end
		local c = Checkout.new(items, if random() < 0.5 then "Card" else "Cash", random)
		equal(c.total, total)
		equal(c:pay(1), nil, "cannot pay before scanning")
		for i = 1, #items do
			equal(c.phase, "Scanning")
			equal(c:scan(i), true)
			equal(c:scan(i), false, "cannot scan the same item twice")
		end
		equal(c.phase, "Payment")
		equal(c.scannedTotal, total)
		if c.method == "Cash" then
			equal(#c.options, 3)
			local right = 0
			for i, option in c.options do
				assert(option > 0, "change is positive")
				for j = i + 1, 3 do
					assert(c.options[j] ~= option, "options are different")
				end
				if option == c.tendered - total then
					right = i
				end
			end
			assert(right > 0, "the right change is offered")
			equal(c:pay(right % 3 + 1), "WrongChange")
			equal(c.phase, "Payment", "a mistake can be corrected")
			equal(c:pay(right), "Paid")
		else
			equal(c:pay(2), nil)
			equal(c:pay(1), "Paid")
		end
		equal(c.phase, "Done")
		equal(c:pay(1), nil, "cannot be paid twice")
	end
end)

case("checkout: nonsense input is ignored", function()
	local c = Checkout.new({ { id = "a", name = "A", price = 100 } }, "Cash", randomSource(3))
	for _, bad in { 0, -1, 2, 1.5, 1e9 } do
		equal(c:scan(bad), false)
	end
	c:scan(1)
	for _, bad in { 0, -1, 4, 1.5, 1e9 } do
		equal(c:pay(bad), nil)
	end
	equal(c.phase, "Payment")
end)

case("inventory: never negative, never over capacity", function()
	local stock = Inventory.new({ "a", "b" }, 6, 5)
	for _ = 1, 5 do
		equal(stock:take("a"), true)
	end
	equal(stock:take("a"), false)
	equal(stock:count("a"), 0)
	equal(stock:add("a", 4), 4)
	equal(stock:add("a", 12), 2, "only what fits")
	equal(stock:add("a", 12), 0)
	equal(stock:add("a", -5), 0)
	equal(stock:count("a"), 6)
	equal(stock:take("unknown"), false)
	equal(stock:add("unknown", 5), 0)
	equal(stock:count("b"), 5)
end)

case("queue: no double places, and gaps close", function()
	local q = QueueLine.new()
	equal(q:join("a"), 1)
	equal(q:join("b"), 2)
	equal(q:join("c"), 3)
	equal(q:join("b"), 2, "joining again keeps the place")
	q:leave("a")
	equal(q:first(), "b")
	equal(q:positionOf("c"), 2)
	q:leave("a")
	equal(q:length(), 2)
	q:leave("c")
	q:leave("b")
	equal(q:first(), nil)
end)

case("fuel: stops at the requested amount and pays once", function()
	local job = FuelJob.new(8, 2, 350)
	equal(job:collect(), nil)
	equal(job:update(50), false)
	equal(job:start(100), true)
	equal(job:start(101), false)
	near(job:pumped(102), 4, 1e-9)
	equal(job:update(103.9), false)
	equal(job:collect(), nil, "not before it is full")
	equal(job:update(104), true)
	equal(job:update(104.1), false)
	equal(job:pumped(999), 8)
	equal(job:collect(), 2800)
	equal(job:collect(), nil)
	equal(job.phase, "Done")
end)

case("ledger: each customer counts once; reputation stays in range", function()
	local books = Ledger.new(StationConfig)
	equal(books:close("a", "Served", 500), true)
	equal(books:close("a", "Served", 500), false)
	equal(books:close("a", "WalkedOut", 0), false)
	equal(books.earnings, 500)
	equal(books.served, 1)
	equal(books.reputation, 62)
	for i = 1, 100 do
		books:close(i, "Refueled", 100)
	end
	equal(books.reputation, 100)
	equal(books:grade(true), "S")
	equal(books:grade(false), "F")
	for i = 200, 230 do
		books:close(i, "WalkedOut", 999)
	end
	equal(books.reputation, 0)
	equal(books:isRuined(), true)
	equal(books.earnings, 10500, "walk-outs pay nothing")
	equal(Ledger.new(StationConfig):grade(true), "-", "no customers, no grade")
end)

case("arrivals: rate rises through the night and with players, and never overfills", function()
	local A = StationConfig.Arrivals
	assert(ArrivalSchedule.interval(A, 0, 1) > ArrivalSchedule.interval(A, 1, 1))
	assert(ArrivalSchedule.interval(A, 0.5, 4) < ArrivalSchedule.interval(A, 0.5, 1) / 2)
	equal(ArrivalSchedule.maxShoppers(A, 1), 4)
	equal(ArrivalSchedule.maxShoppers(A, 4), 7)

	local length = ShiftConfig.LengthSeconds
	for players = 1, 4 do
		local schedule = ArrivalSchedule.new(A, 0, randomSource(players))
		local count, last = 0, 0
		for t = 0, length, 0.5 do
			local kind = schedule:poll(t, t / length, { players = players, shoppers = 0, freePumps = 2 })
			if kind then
				count += 1
				last = t
			end
		end
		assert(last < A.LastCall * length, "nobody arrives after last call")
		print(`        ({players} players: {count} customers in a shift)`)
		assert(count > 35 * players ^ 0.5 and count < 60 * players, `{count} customers`)
	end

	local schedule = ArrivalSchedule.new(A, 0, randomSource(5))
	for t = 0, 300 do
		equal(schedule:poll(t, 0.2, { players = 1, shoppers = 4, freePumps = 0 }), nil, "full")
	end
	local first = schedule:poll(301, 0.3, { players = 1, shoppers = 3, freePumps = 0 })
	equal(first, "Shopper", "comes as soon as there is room, as a kind that fits")
	equal(schedule:poll(301.5, 0.3, { players = 1, shoppers = 3, freePumps = 2 }), nil, "no backlog")

	-- Three regulars in a night: as many customers as without them, give or take one.
	local plain, shared =
		ArrivalSchedule.new(A, 0, randomSource(3)), ArrivalSchedule.new(A, 0, randomSource(3))
	local without, with = 0, 3
	for t = 0, length, 0.5 do
		if t == 300 or t == 500 or t == 700 then
			shared:giveWay(t / length, 1)
		end
		local room = { players = 1, shoppers = 0, freePumps = 2 }
		without += if plain:poll(t, t / length, room) then 1 else 0
		with += if shared:poll(t, t / length, room) then 1 else 0
	end
	assert(math.abs(without - with) <= 1, `{without} without them, {with} with them`)
end)

case("routes: shortest path both ways, and unknown links are reported", function()
	local g = WaypointGraph.new({
		A = { position = Vector3.new(0, 0, 0), links = "B, C" },
		B = { position = Vector3.new(10, 0, 0), links = "D" },
		C = { position = Vector3.new(0, 0, 50), links = "D" },
		D = { position = Vector3.new(20, 0, 0), links = "" },
	})
	equal(table.concat(g:path("A", "D"), ">"), "A>B>D")
	equal(table.concat(g:path("D", "C"), ">"), "D>C")
	equal(table.concat(g:path("A", "A"), ">"), "A")
	equal(g:nearest(Vector3.new(12, 0, 3)), "B")
	equal(pcall(WaypointGraph.new, { A = { position = Vector3.zero, links = "Nope" } }), false)
end)

case("lanes: exact ends, smooth, no jumps", function()
	local path = LanePath.new({ Vector3.new(0, 0, 0), Vector3.new(50, 0, 0), Vector3.new(50, 0, 50) })
	equal(path.length, 100)
	near((path:at(0) - Vector3.new(0, 0, 0)).Magnitude, 0, 1e-4)
	near((path:at(100) - Vector3.new(50, 0, 50)).Magnitude, 0, 1e-4)
	local previous, previousForward = path:at(0)
	for d = 0.5, 100, 0.5 do
		local position, forward = path:at(d)
		assert((position - previous).Magnitude < 1.2, `jump at {d}`)
		assert(forward:Dot(previousForward) > 0.95, `sharp turn at {d}`)
		previous, previousForward = position, forward
	end
	for _, leg in { "Arriving", "Leaving" } do
		equal(LanePath.ease(leg, -1), 0)
		equal(LanePath.ease(leg, 0), 0)
		equal(LanePath.ease(leg, 2), 1)
	end
end)

case("flicker: safe to look at, one light at a time, and every light gets a turn", function()
	local start, seconds, step = 1790000000, 1800, 1 / 60 -- a real server time
	local flashes, turns, dimTime, wasDim = {}, {}, 0, false
	for i = 0, seconds / step do
		local now = start + i * step
		local dim = nil
		for id = 1, Flicker.MaxId do
			local level = Flicker.level(id, now)
			assert(level > 0 and level <= 1)
			if level < 1 then
				assert(not dim, "two lights flicker at once")
				dim = id
			end
		end
		if dim then
			dimTime += step
			if not wasDim then
				table.insert(flashes, now)
				turns[dim] = (turns[dim] or 0) + 1
			end
		end
		wasDim = dim ~= nil
	end
	-- The accessibility limit is three flashes in any second. This keeps to two.
	for i = 3, #flashes do
		assert(flashes[i] - flashes[i - 2] > 1, "three flashes within a second")
	end
	for id = 1, Flicker.MaxId do
		assert((turns[id] or 0) >= 20, `light {id} flickers {turns[id] or 0} times in half an hour`)
	end
	assert(dimTime / seconds < 0.2, "mostly steady")
	equal(Flicker.level(nil, start), 1, "a light without an id stays steady")
end)

case("keyframes: blend between hours, and hold at both ends", function()
	local keys = { { Hour = 0, v = "a" }, { Hour = 3, v = "b" }, { Hour = 6, v = "c" } }
	local function at(hour)
		local from, to, alpha = Keyframes.at(keys, hour)
		return `{from.v}{to.v}{alpha}`
	end
	equal(at(-1), "ab0")
	equal(at(0), "ab0")
	equal(at(1.5), "ab0.5")
	equal(at(3), "bc0")
	equal(at(6), "cc1")
	equal(at(9), "cc1")
end)

case("mood: hours are in order and every entry sets the same things", function()
	for i, key in Mood do
		assert(i == 1 or key.Hour > Mood[i - 1].Hour)
		for _, group in { "Lighting", "Atmosphere", "Grade" } do
			for property, value in Mood[1][group] do
				equal(typeof(key[group][property]), typeof(value), `{key.Hour}: {property}`)
			end
			for property in key[group] do
				assert(Mood[1][group][property] ~= nil, `{property} is missing at midnight`)
			end
		end
	end
	equal(Mood[1].Hour, ShiftConfig.StartHour)
	equal(Mood[#Mood].Hour, ShiftConfig.EndHour)
end)

---------------------------------------------------------------- Phase 3

case("verdicts: every kind of customer against every decision", function()
	local anomaly = { category = "Anomalous", tell = "NoSteps" }
	for _, category in { "Normal", "Suspicious" } do
		local person = { category = category }
		equal(Verdict.judge(person, "Serve"), "Served")
		equal(Verdict.judge(person, "Refuse"), "RefusedWrongly")
		for _, rule in AnomalyConfig.Rules do
			equal(Verdict.judge(person, "Report", rule.Id), "ReportedWrongly")
		end
	end
	for _, expected in
		{
			{ "Serve", nil, "ServedAnomaly", "ServedAnomaly" },
			{ "Refuse", nil, "Refused", nil },
			{ "Report", "NoSteps", "Reported", "Reported" },
			{ "Report", "FacesAway", "WrongRule", "WrongRule" },
		}
	do
		local outcome, threat = Verdict.judge(anomaly, expected[1], expected[2])
		equal(outcome, expected[3])
		equal(threat, expected[4])
		assert(StationConfig.Reputation[outcome], `{outcome} has no reputation value`)
		assert(threat == nil or AnomalyConfig.Threat[threat], `{threat} has no threat value`)
	end
	equal(pcall(Verdict.judge, anomaly, "Shout"), false)
end)

case("verdicts: guessing never pays, and being right does", function()
	local r = StationConfig.Reputation
	assert(r.Reported > r.Refused and r.Refused > r.WrongRule, "naming the rule is worth more than refusing")
	-- Reporting everyone, picking rules at random.
	local share = AnomalyConfig.Casting.AnomalousAtEnd
	local rules = #AnomalyConfig.Rules
	local perCustomer = share * (r.Reported / rules + r.WrongRule * (rules - 1) / rules)
		+ (1 - share) * r.ReportedWrongly
	assert(perCustomer < -2, `random reports are worth {perCustomer} each`)
	assert(share * r.Refused + (1 - share) * r.RefusedWrongly < -2, "refusing everyone")
end)

case("ledger: verdict outcomes count once, and good calls make the grade", function()
	local ledger = Ledger.new(StationConfig)
	for i = 1, 8 do
		equal(ledger:close(i, if i % 2 == 0 then "Served" else "Reported", 100), true)
		equal(ledger:close(i, "ReportedWrongly", 0), false, "already closed")
	end
	equal(ledger.served, 4, "anomalies are not customers served")
	equal(ledger.walkedOut, 0)
	equal(ledger:grade(true), "S")
	local careless = Ledger.new(StationConfig)
	for i = 1, 8 do
		careless:close(i, if i % 2 == 0 then "Served" else "ServedAnomaly", 100)
	end
	equal(careless.earnings, 800, "they still pay")
	assert(careless:grade(true) >= "C", `serving anomalies gets {careless:grade(true)}`)
	equal(pcall(careless.close, careless, "x", "Vanished", 0), false, "unknown outcomes are errors")
end)

case("ledger: letting in what is not a person holds the grade down, however good the rest was", function()
	-- A perfect night otherwise: how good can it still be?
	local function best(met: number, letIn: number): (string, boolean)
		local books = Ledger.new(StationConfig)
		for i = 1, 200 do
			books:close(i, "Served", 0)
		end
		for i = 1, met do
			books:close(`x{i}`, if i <= letIn then "ServedAnomaly" else "Reported", 0)
			books:meet(i <= letIn)
		end
		local failed, isHeld = books:grade(false)
		equal(failed, "F")
		equal(isHeld, false, "a night that failed is an F, whoever got in")
		return books:grade(true)
	end
	for _, try in
		{
			{ 0, 0, "S" },
			{ 5, 0, "S" },
			{ 5, 1, "S" }, -- what someone alone can hardly help
			{ 3, 1, "S" },
			{ 6, 2, "S" },
			{ 5, 2, "A" },
			{ 4, 2, "B" }, -- half: from here the town is lost too
			{ 6, 4, "B" },
			{ 4, 3, "C" },
			{ 5, 5, "C" },
			{ 2, 1, "A" }, -- one slip never costs more than the S
			{ 1, 1, "A" },
			{ 2, 2, "C" },
		}
	do
		local grade, isHeld = best(try[1], try[2])
		equal(grade, try[3], `{try[2]} of {try[1]} let in`)
		equal(isHeld, grade ~= "S", "says so")
	end
	-- More never helps, and a bad night is not blamed on them.
	for met = 1, 12 do
		local last = "S"
		for letIn = 0, met do
			local grade = best(met, letIn)
			local order = { S = 1, A = 2, B = 3, C = 4, D = 5 }
			assert(order[grade] >= order[last], `{letIn} of {met}: {last}, then {grade}`)
			last = grade
		end
	end
	local rude = Ledger.new(StationConfig)
	for i = 1, 10 do
		rude:close(i, if i < 5 then "Served" else "RefusedWrongly", 0)
	end
	rude:close("x", "ServedAnomaly", 0)
	rude:meet(true)
	local grade, isHeld = rude:grade(true)
	assert(grade == "D" and not isHeld, `{grade} {isHeld}`)
end)

case("casting: gentle start, every tell turns up, never too many or too few anomalies", function()
	local totals = { Normal = 0, Suspicious = 0, Anomalous = 0 }
	for seed = 1, 400 do
		local cast = CastList.new(AnomalyConfig, randomSource(seed))
		local seen, inARow, quiet, first = {}, 0, 0, nil
		for i = 1, 31 do -- about one solo shift
			local case = cast:deal(i / 31)
			totals[case.category] += 1
			equal(case.tell ~= nil, case.category == "Anomalous")
			equal(case.habit ~= nil, case.category == "Suspicious")
			if case.category == "Anomalous" then
				assert(i > AnomalyConfig.Casting.OpeningNormals, "too early")
				first = first or case.tell
				seen[case.tell] = (seen[case.tell] or 0) + 1
				inARow += 1
				quiet = 0
			else
				inARow = 0
				quiet += 1
			end
			assert(inARow <= AnomalyConfig.Casting.MostInARow)
			assert(quiet <= AnomalyConfig.Casting.LongestQuiet + AnomalyConfig.Casting.OpeningNormals)
		end
		assert(first ~= "WrongOnCamera", "the first anomaly can be spotted in person")
		local fewest, most, kinds = math.huge, 0, 0
		for _, count in seen do
			kinds += 1
			fewest, most = math.min(fewest, count), math.max(most, count)
		end
		assert(kinds < 4 or most - fewest <= 1, "tells are shared out evenly")
	end
	local share = totals.Anomalous / (400 * 31)
	assert(share > 0.18 and share < 0.32, `{share} of customers are anomalies`)
	assert(totals.Suspicious > 400, "suspicious people exist too")
	local cast = CastList.new(AnomalyConfig, randomSource(1))
	cast:force("WrongOnCamera")
	equal(cast:deal(0).tell, "WrongOnCamera", "forced for testing")
end)

case("events: each has a warning, a counterplay and real conflicts", function()
	for name, event in EventConfig.Events do
		assert(#event.Warning.Text > 0 and event.Warning.Seconds >= 3, `{name} needs a warning`)
		assert(#event.Counterplay > 0, `{name} needs a counterplay`)
		assert(event.Cost > 0 and event.Weight > 0 and event.FromHour > 0, name)
		for _, other in event.Conflicts do
			assert(EventConfig.Events[other], `{name} conflicts with unknown {other}`)
		end
		assert(not event.MustHappenBy or event.MustHappenBy > event.FromHour + 0.5, name)
	end
end)

case("director: 4000 simulated nights, no unfair overlaps, rising tension, quiet spells", function()
	local D = EventConfig.Director
	-- Tension is measured by what events cost, because later events are fewer but worse.
	local perPlayers, early, late, quietest = {}, 0, 0, math.huge
	for seed = 1, 4000 do
		local players = seed % 4 + 1
		local random = randomSource(seed)
		local director = Director.new(EventConfig, random)
		local length = if seed % 10 == 0 then 300 else 1080
		-- Threat by the end of the night: from careful teams, who keep it at zero, to careless ones.
		local threat = seed % 11
		local running, lastEnd, lastMajorEnd = {}, -math.huge, -math.huge
		local count, seen, longestQuiet, quietFrom = 0, {}, 0, 0
		for now = 0, length do
			local hour = now / length * 6
			for name, endsAt in table.clone(running) do
				if now >= endsAt then
					running[name] = nil
					director:finished(name, now)
					lastEnd = now
					quietFrom = now
					if EventConfig.Events[name].Major then
						lastMajorEnd = now
					end
				end
			end
			local name = director:update(now, {
				hour = hour,
				players = players,
				threat = threat * now / length,
				canRun = function(event)
					return event ~= "DarkCar" or random() < 0.5
				end,
			})
			if name then
				local event = EventConfig.Events[name]
				assert(hour >= event.FromHour, `{name} at {hour}`)
				assert(hour < D.LastHour, `{name} just before dawn`)
				assert(not running[name], `{name} twice at once`)
				assert(now - lastEnd >= D.GapSeconds, "no gap")
				assert(now - lastMajorEnd >= D.MajorGapSeconds, "no gap after a major event")
				assert(not (running.Blackout and name == "Attendant"), "hunted in a blackout")
				assert(not (running.Attendant and name == "Blackout"), "blackout while hunted")
				local together = 1
				for _ in running do
					together += 1
				end
				assert(together <= D.MostAtOnce)
				longestQuiet = math.max(longestQuiet, now - quietFrom)
				running[name] = now + 10 + random() * 90
				count += 1
				seen[name] = true
				if length == 1080 then
					early += if hour < 3 then event.Cost else 0
					late += if hour >= 3 then event.Cost else 0
				end
			end
		end
		if length == 1080 then
			assert(seen.Attendant, `seed {seed}, threat {threat}: the Attendant never came`)
			quietest = math.min(quietest, longestQuiet)
			perPlayers[players] = perPlayers[players] or { sum = 0, nights = 0, least = math.huge, most = 0 }
			local p = perPlayers[players]
			p.sum += count
			p.nights += 1
			p.least = math.min(p.least, count)
			p.most = math.max(p.most, count)
		end
	end
	for players, p in perPlayers do
		print(
			`        ({players} players: {string.format("%.1f", p.sum / p.nights)} events a night, {p.least} to {p.most})`
		)
		assert(p.least >= 4 and p.most <= 16, "events per night")
	end
	print(string.format("        (%.0f%% of the danger comes after 3 AM)", 100 * late / (early + late)))
	assert(late > early * 1.3, `{early} before 3 AM, {late} after`)
	assert(quietest >= 40, `a night whose longest quiet spell was {quietest}s`)
end)

case("the Attendant: always warns before a chase, and always leaves", function()
	local A = EntityConfig.Attendant
	for seed = 1, 1500 do
		local random = randomSource(seed)
		local catches = seed % 4 + 1
		local brain = HunterBrain.new(A, 0, catches)
		local noticedFor, caught, was, visible = 0, 0, "Watching", nil
		local left = nil
		for i = 1, 3000 do
			local now = i * 0.1
			-- Players dart in and out of sight at random.
			if random() < 0.06 then
				visible = if random() < 0.5 then nil else math.floor(random() * 3) + 1
			end
			local seen = if brain.target and random() < 0.7 then brain.target else visible
			local got = brain:update(now, seen, random() < 0.3)
			if brain.state == "Chasing" and was ~= "Chasing" then
				equal(was, "Noticing", "chases start with a stare")
				assert(noticedFor >= A.NoticeSeconds - 0.11, `only {noticedFor}s of warning`)
			end
			if got then
				equal(was, "Chasing", "only catches people it was chasing")
				caught += 1
			end
			noticedFor = if brain.state == "Noticing" then noticedFor + 0.1 else noticedFor
			noticedFor = if brain.state ~= "Noticing" and brain.state ~= "Chasing" then 0 else noticedFor
			if now < A.WatchSeconds then
				equal(brain.state, "Watching", "stands still first")
			end
			was = brain.state
			if was == "Leaving" then
				left = now
				break
			end
		end
		assert(left, "never left")
		assert(
			left <= A.WatchSeconds + A.HuntSeconds + A.LongestChase + A.NoticeSeconds + 1,
			`left after {left}s`
		)
		assert(caught <= catches)
	end
	-- Someone who keeps out of sight is never chased.
	local brain = HunterBrain.new(A, 0, 1)
	for i = 1, 2000 do
		equal(brain:update(i * 0.1, nil, true), nil)
		assert(brain.state ~= "Noticing" and brain.state ~= "Chasing")
	end
end)

case("crew: waking, reviving, second chance, and losing", function()
	local C = EntityConfig.Crew
	local function crew(...)
		local c = CrewStatus.new(C)
		for _, key in { ... } do
			c:add(key)
		end
		return c
	end
	-- Two players: one down recovers alone, or with help.
	local c = crew("a", "b")
	equal(c:down("a", 0), true)
	equal(c:down("a", 1), false, "already down")
	equal(#c:update(C.WakeSeconds - 0.1), 0)
	equal(c:update(C.WakeSeconds)[1], "a")
	equal(c:down("a", C.WakeSeconds + 1), false, "a moment of safety")
	local later = C.WakeSeconds + C.GraceSeconds + 1
	equal(c:down("a", later), true)
	equal(c:revive("a", later + 5), true)
	equal(c:revive("a", later + 5), false, "already up")
	-- Both down loses.
	equal(c:down("b", later + 6), true)
	c:update(later + 6)
	equal(c.isLost, false)
	equal(c:down("a", later + 20), true)
	equal(#c:update(later + 20), 0)
	equal(c.isLost, true)
	-- Alone: one second chance, sooner.
	c = crew("a")
	c:down("a", 0)
	c:update(0)
	equal(c.isLost, false)
	equal(c:update(C.SoloWakeSeconds - 0.1)[1], nil)
	equal(c:update(C.SoloWakeSeconds)[1], "a")
	c:down("a", 100)
	c:update(100)
	equal(c.isLost, true, "only one second chance")
	-- The last one up leaves while the other is down: they get the second chance.
	c = crew("a", "b")
	c:down("a", 0)
	c:update(0)
	c:remove("b")
	c:update(1)
	equal(c.isLost, false)
	equal(c:update(1 + C.SoloWakeSeconds)[1], "a")
	-- A friend joining while someone is on their second chance helps; it does not hurt.
	c = crew("a")
	c:down("a", 0)
	c:update(0)
	c:add("b")
	c:update(1)
	equal(c.isLost, false)
	-- Nobody at all is not a loss.
	c = crew()
	c:update(0)
	equal(c.isLost, false)
end)

case("crew: a creature never ends the shift of somebody alone, nor uses up their second chance", function()
	local C = EntityConfig.Crew
	local c = CrewStatus.new(C)
	c:add("a")
	for i = 0, 2 do
		local t = i * 100
		equal(c:down("a", t, true), true)
		equal(#c:update(t), 0)
		equal(#c:update(t + C.SoloWakeSeconds - 0.1), 0)
		equal(c:update(t + C.SoloWakeSeconds)[1], "a")
		equal(c.isLost, false)
	end
	-- The second chance is still there, and still the only one.
	c:down("a", 300)
	equal(c:update(300)[1], nil)
	equal(c.isLost, false)
	equal(c:update(300 + C.SoloWakeSeconds)[1], "a")
	c:down("a", 400)
	c:update(400)
	equal(c.isLost, true)
	-- For a crew nothing is different: everybody down is everybody down.
	c = CrewStatus.new(C)
	c:add("a")
	c:add("b")
	c:down("a", 0)
	c:update(0)
	c:down("b", 1, true)
	c:update(1)
	equal(c.isLost, true)
end)

case("crew: leaving the game is not a way to get up, and never loses a shift on its own", function()
	local C = EntityConfig.Crew
	local c = CrewStatus.new(C)
	c:add("a")
	c:add("b")
	c:add("c")
	c:down("a", 0)
	c:remove("a")
	equal(#c:update(1), 0)
	equal(c.isLost, false, "the others are up")
	c:add("a")
	equal(c:isDown("a"), true, "still down after coming back")
	equal(c:wakesAt("a"), C.WakeSeconds, "at the same time as before")
	c:remove("a")
	equal(#c:update(C.WakeSeconds + 5), 0, "nobody wakes while gone")
	c:add("a")
	equal(c:update(C.WakeSeconds + 6)[1], "a", "their time passed meanwhile")

	-- Two down, and the last one standing disconnects: both get the second chance.
	local t = 200
	c:down("a", t)
	c:down("b", t)
	c:remove("c")
	equal(#c:update(t + 1), 0)
	equal(c.isLost, false)
	equal(#c:update(t + 1 + C.SoloWakeSeconds), 2)
	-- Only once: the next time everyone is down, it is over.
	c:add("c")
	t += 100
	c:down("a", t)
	c:down("b", t)
	c:remove("c")
	c:update(t + 1)
	equal(c.isLost, true)

	-- Being caught is still being caught: the last one down does not count as leaving.
	c = CrewStatus.new(C)
	c:add("a")
	c:add("b")
	c:down("a", 0)
	c:down("b", 1)
	c:update(1)
	equal(c.isLost, true)
end)

case("presence: away after a while, back at once", function()
	local p = Presence.new(120)
	equal(p:isAway("a", 1000), false, "unknown")
	p:note("a", 0)
	equal(p:isAway("a", 119), false)
	equal(p:isAway("a", 120), true)
	p:note("a", 130)
	equal(p:isAway("a", 131), false)
	p:forget("a")
	equal(p:isAway("a", 9999), false)
end)

case("flow: players who are away are not waited for", function()
	local flow = GameFlow.new({ CountdownSeconds = 5, ResultsSeconds = 5 }, function() end)
	flow:addPlayer("a")
	flow:addPlayer("b")
	flow:setReady("a", true)
	flow:update(0)
	equal(flow.state, "Lobby")
	flow:setAway("b", true)
	flow:update(1)
	equal(flow.state, "Intermission")
	flow:setAway("b", false)
	flow:update(2)
	equal(flow.state, "Lobby", "they came back, so ask them")
	flow:setAway("a", true)
	flow:setAway("b", true)
	flow:setReady("a", false)
	flow:update(3)
	equal(flow.state, "Lobby", "nobody is ready")
	flow:setAway("b", true)
	flow:removePlayer("b")
	flow:addPlayer("b")
	flow:setReady("a", true)
	flow:update(4)
	equal(flow.state, "Lobby", "someone new is not away")
end)

local NIGHT = GoalConfig.FullNightSeconds
local function newGoals(options: { [string]: any }?)
	local all = { length = NIGHT, extraPerPlayer = 0.45, hasAnomalies = true, random = math.random }
	for key, value in options or {} do
		all[key] = value
	end
	return Goals.new(GoalConfig, all)
end

case("goals: one per group, different from last night, none impossible", function()
	local seen = {}
	local last = {}
	for _ = 1, 500 do
		local goals = newGoals({ avoid = last })
		local ids = goals:ids()
		equal(#ids, #GoalConfig.Groups)
		for i, id in ids do
			assert(id ~= last[i], `{id} two nights in a row`)
			seen[id] = true
		end
		last = ids
		for _, id in newGoals({ hasAnomalies = false }):ids() do
			assert(id ~= "Reported", "impossible without anomalies")
		end
	end
	for _, group in GoalConfig.Groups do
		for _, goal in group do
			assert(seen[goal.Id], `{goal.Id} never comes up`)
			assert(goal.Text:find("{n}", 1, true), goal.Id)
		end
	end
end)

-- Goals with exactly these ids, whatever the dice say.
local function exactly(ids: { string }, options: { [string]: any }?)
	while true do
		local goals = newGoals(options)
		if table.concat(goals:ids(), ",") == table.concat(ids, ",") then
			return goals
		end
	end
end

case("goals: sized to the crew over the whole night", function()
	local ids = { "Served", "Reported", "WalkedOut" }
	local function need(goals): number
		return goals:list()[1].need
	end
	local base = GoalConfig.Groups[1][1].Need
	equal(need(exactly(ids)), base)
	local goals = exactly(ids)
	goals:setPlayers(4, 0)
	equal(need(goals), math.round(base * 2.35), "four players")
	equal(goals:list()[1].text, `Serve {need(goals)} customers`)
	-- Half the night with four, then alone: halfway between.
	goals:setPlayers(1, NIGHT / 2)
	near(need(goals), base * (1 + 2.35) / 2, 0.51)
	-- Leaving and coming back at once changes nothing.
	goals = exactly(ids)
	goals:setPlayers(4, 0)
	local before = need(goals)
	goals:setPlayers(3, 500)
	assert(need(goals) < before)
	goals:setPlayers(4, 501)
	equal(need(goals), before)
	-- A short shift has small goals, and never none.
	equal(need(exactly(ids, { length = NIGHT / 2 })), math.round(base / 2))
	equal(need(exactly(ids, { length = 10 })), 1)
end)

case("goals: reached stays reached, limits fail at once, the rest is settled at sunrise", function()
	local goals = exactly({ "Refueled", "Reputation", "Downed" })
	local need = goals:list()[1].need
	goals:add("Refueled", need - 1)
	goals:add("Served", 50)
	equal(goals:list()[1].state, "Open")
	goals:add("Refueled", 1)
	equal(goals:list()[1].state, "Done")
	goals:setPlayers(4, 100)
	equal(goals:list()[1].state, "Done", "more players do not undo it")
	equal(goals:countDone(), 1)
	goals:set("Reputation", 85)
	equal(goals:list()[2].state, "Open", "it can still drop")
	goals:finish(true)
	equal(goals:countDone(), 3)

	goals = exactly({ "Refueled", "Reputation", "Downed" })
	goals:add("Downed", 1)
	equal(goals:list()[3].state, "Failed")
	goals:set("Reputation", 79)
	goals:finish(true)
	equal(goals:countDone(), 0)

	goals = exactly({ "Refueled", "Reputation", "WalkedOut" })
	goals:add("Refueled", 30)
	goals:set("Reputation", 100)
	goals:finish(false)
	equal(goals:countDone(), 1, "a lost shift keeps only what was already reached")
	-- When someone leaves, a smaller goal can already have been met.
	goals = exactly({ "Refueled", "Reputation", "Downed" })
	goals:setPlayers(4, 0)
	goals:add("Refueled", 8)
	equal(goals:list()[1].state, "Open")
	goals:setPlayers(1, 10)
	equal(goals:list()[1].state, "Done")
end)

case("goals: someone leaving never breaks a limit, but the next mistake does", function()
	local goals = exactly({ "Refueled", "Reputation", "WalkedOut" })
	goals:setPlayers(4, 0)
	local four = goals:list()[3].need
	goals:add("WalkedOut", four)
	equal(goals:list()[3].state, "Open")
	goals:setPlayers(1, 60)
	equal(goals:list()[3].state, "Open", "nobody lost another customer")
	equal(goals:list()[3].need, four)
	goals:add("WalkedOut", 1)
	equal(goals:list()[3].state, "Failed")
	goals:setPlayers(4, 61)
	equal(goals:list()[3].state, "Failed", "and stays missed")
end)

case("goals: being caught is allowed once for a crew, never alone", function()
	local goals = exactly({ "Refueled", "Reputation", "Downed" })
	equal(goals:list()[3].text, "Nobody gets caught")
	for size = 2, 4 do
		goals:setPlayers(size, 0)
		equal(goals:list()[3].text, "No more than 1 caught")
	end
	goals:add("Downed", 1)
	equal(goals:list()[3].state, "Open")
	goals:add("Downed", 1)
	equal(goals:list()[3].state, "Failed")
end)

case("names: long ones are shortened by letters, never cutting one in half", function()
	equal(shortName("Casey"), "Casey")
	equal(shortName("FourteenLetter"), "FourteenLetter")
	equal(shortName("ShadowHunterMaximus1"), "ShadowHunterM…")
	local korean = string.rep("가", 20)
	equal(utf8.len(shortName(korean)), 14)
	equal(shortName(string.rep("가", 14)), string.rep("가", 14))
end)

local function night(changes)
	local base = {
		share = 1,
		worth = 1,
		survived = true,
		grade = "B",
		coins = 60,
		goalsDone = 1,
		goalsTotal = 3,
		met = 6,
		stopped = 5,
		crew = 1,
		work = { Served = 10 },
	}
	for name, value in changes or {} do
		base[name] = value
	end
	return base
end

case("profile: anything unreadable is refused, and bad numbers never get through", function()
	local fresh = Profile.load(nil)
	equal(fresh.coins, 0)
	for _, damaged in { "text", 5, true, {}, { version = "1" }, { version = 0 } } do
		local profile, why = Profile.load(damaged)
		equal(profile, nil)
		equal(why, "Damaged")
	end
	local _, why = Profile.load({ version = fresh.version + 1, coins = 9 })
	equal(why, "Newer")
	local odd = Profile.load({
		version = 1,
		coins = -5,
		xp = 0 / 0,
		upgrades = { Storage = 1.7, [3] = 2, Retired = 1 },
		achievements = "none",
		stats = { Served = math.huge, Fixed = "7" },
	})
	equal(odd.coins, 0)
	equal(odd.xp, 0)
	equal(odd.upgrades.Storage, 1)
	equal(odd.upgrades[3], nil)
	equal(odd.upgrades.Retired, 1, "an id the game no longer knows is kept")
	equal(next(odd.achievements), nil)
	equal(odd.stats.Served, 1e9)
	equal(odd.stats.Fixed, 0)
end)

case("lock: only one visit owns the data, until it lets go or is silent for too long", function()
	local status, record, profile = SaveRecord.claim(nil, "a", 100, 60)
	equal(status, "Claimed")
	profile.coins = 7
	equal((SaveRecord.claim(record, "b", 159, 60)), "Locked")
	equal((SaveRecord.claim(record, "b", 95, 60)), "Locked", "clocks differ a little between servers")
	equal((SaveRecord.claim(record, "a", 101, 60)), "Claimed", "asking twice is fine")
	equal(SaveRecord.store(record, "b", 110, profile, false), nil, "only the owner writes")
	equal(SaveRecord.store(nil, "a", 110, profile, false), nil)

	local saved = SaveRecord.store(record, "a", 150, profile, false)
	equal((SaveRecord.claim(saved, "b", 200, 60)), "Locked", "each save renews the lock")
	local taken, theirs, read = SaveRecord.claim(saved, "b", 210, 60)
	equal(taken, "Claimed")
	equal(read.coins, 7)
	equal(SaveRecord.store(theirs, "a", 211, profile, false), nil, "the old owner is out")

	local released = SaveRecord.store(saved, "a", 151, profile, true)
	equal(released.lock, nil)
	equal((SaveRecord.claim(released, "b", 151, 60)), "Claimed")
	equal(SaveRecord.store(released, "a", 152, profile, true), nil, "nothing is written after letting go")
end)

case("lock: damaged or newer data is neither locked nor written", function()
	for _, record in { "text", { profile = "text" }, { profile = { version = 99 } } } do
		local status, new = SaveRecord.claim(record, "a", 1, 60)
		assert(status == "Damaged" or status == "Newer", status)
		equal(new, nil)
	end
end)

case("levels: each takes longer than the last, up to the highest", function()
	equal(Progress.level(0), 1)
	local before = 0
	for level = 2, ProgressConfig.MaxLevel do
		local need = Progress.xpFor(level)
		equal(Progress.level(need), level)
		equal(Progress.level(need - 1), level - 1)
		assert(level == 2 or need - Progress.xpFor(level - 1) > before)
		before = need - Progress.xpFor(level - 1)
	end
	equal(Progress.level(1e9), ProgressConfig.MaxLevel)
end)

case("a night: paid by the time you were there, and each achievement once", function()
	local profile = Profile.new()
	local first = Progress.addNight(profile, night())
	equal(first.xp, 100 + 50 + 20 + 25)
	equal(table.concat(first.achievements, ", "), "First night")
	equal(first.coins, 60 + 25)
	equal(first.bonus, 25)
	equal(profile.coins, first.coins)
	equal(profile.stats.Served, 10)
	assert(first.isNewLevel and first.level == Progress.level(first.xp))

	local second = Progress.addNight(profile, night())
	equal(#second.achievements, 0)
	equal(second.coins, 60)
	equal(profile.stats.Nights, 2)
	equal(
		table.concat(Progress.addNight(profile, night()).achievements, ", "),
		"Never seen",
		"the third night"
	)

	equal(Progress.addNight(Profile.new(), night({ share = 0.5 })).xp, 98)
	equal(Progress.addNight(Profile.new(), night({ share = 0 })).xp, 0)
	equal(Progress.addNight(Profile.new(), night({ worth = 10 / 18 })).xp, 108, "a short night is worth less")
end)

case("a night: what counts for the achievements about nights", function()
	local function stats(changes)
		local profile = Profile.new()
		Progress.addNight(profile, night(changes))
		return profile.stats
	end
	equal(stats({ survived = false }).Nights, nil)
	equal(stats({ survived = false }).Served, 10, "work counts even on a lost night")
	equal(stats({ share = 0.49 }).Nights, nil, "a short visit is not a night")
	equal(stats({ share = 0.5 }).Nights, 1)
	equal(stats().PerfectNights, nil)
	equal(stats({ goalsDone = 3 }).PerfectNights, 1)
	equal(stats().TopNights, nil)
	equal(stats({ grade = "S" }).TopNights, 1)
	equal(stats({ work = { Downed = 1 } }).UntouchedNights, nil)
	equal(stats({ crew = 3 }).FullCrewNights, nil)
	equal(stats({ crew = 4 }).FullCrewNights, 1)
	equal(stats({ stopped = 6, grade = "A" }).FlawlessNights, 1)
	equal(stats({ stopped = 6 }).FlawlessNights, nil, "turning everyone away is not the trick")
	equal(stats({ grade = "S" }).FlawlessNights, nil)
	equal(stats({ met = 4, stopped = 4, grade = "S" }).FlawlessNights, nil)
end)

case("achievements: every one can be reached, and none is left out by a typing mistake", function()
	local known = { Nights = true, PerfectNights = true, TopNights = true, UntouchedNights = true }
	known.FlawlessNights, known.FullCrewNights = true, true
	known.EndingTruth, known.EndingBad, known.EndingEscape, known.Pages = true, true, true, true
	for _, title in TeamConfig.Titles do
		known[title.Kind] = true
	end
	local ids, titles = {}, {}
	for _, achievement in AchievementConfig do
		assert(known[achievement.Stat], `{achievement.Id} counts "{achievement.Stat}", which nothing adds to`)
		assert(not ids[achievement.Id] and not titles[achievement.Title], achievement.Id)
		ids[achievement.Id], titles[achievement.Title] = true, true
		assert(achievement.Need >= 1 and achievement.Coins > 0)
	end
end)

case("upgrades: the price, the level and the order are all checked", function()
	local profile = Profile.new()
	local storage = UpgradeConfig[1]
	equal(storage.Id, "Storage")
	local first, second = storage.Levels[1], storage.Levels[2]
	profile.coins = first.Cost - 1
	equal(Upgrades.buy(profile, "Storage", 1), "You need 1 more coins")
	profile.coins = 10000
	for _, bad in
		{ { "Storage", 2 }, { "Storage", 0 }, { "Storage", -1 }, { "Storage", 1.5 }, { "Nothing", 1 } }
	do
		equal(Upgrades.buy(profile, bad[1], bad[2]), "That is not for sale")
	end
	equal(profile.coins, 10000, "nothing is taken for a refused purchase")
	equal(Upgrades.buy(profile, "Storage", 1), nil)
	equal(profile.coins, 10000 - first.Cost)
	equal(Upgrades.buy(profile, "Storage", 1), "That is not for sale", "a double press buys once")
	equal(Upgrades.buy(profile, "Storage", 2), `You need to be level {second.FromLevel}`)
	profile.xp = Progress.xpFor(second.FromLevel)
	equal(Upgrades.buy(profile, "Storage", 2), nil)
	equal(Upgrades.buy(profile, "Storage", 3), "That is not for sale", "there is no third")
	equal(profile.coins, 10000 - first.Cost - second.Cost)
end)

case("upgrades: the station has the best of what the crew owns", function()
	local best = Upgrades.best({ { Storage = 1 }, { Storage = 2, Doors = 1 }, { Doors = 99, Retired = 5 } })
	equal(best.Storage, 2)
	equal(best.Doors, 2, "never more than there is")
	equal(best.Generator, 0)
	equal(best.Retired, nil)
	equal(Upgrades.value(best, "Storage"), 24)
	equal(Upgrades.value({}, "Storage"), 12)
	for _, upgrade in UpgradeConfig do
		local direction = math.sign(upgrade.Levels[1].Value - upgrade.Base)
		local value, cost, level = upgrade.Base, 0, 0
		for _, offer in upgrade.Levels do
			equal(math.sign(offer.Value - value), direction, `{upgrade.Id} keeps getting better`)
			assert(offer.Cost > cost and offer.FromLevel > level, `{upgrade.Id}: a better one costs more`)
			value, cost, level = offer.Value, offer.Cost, offer.FromLevel
		end
	end
end)

case("titles: one each, for what they did most of", function()
	local log = WorkLog.new()
	equal(next(log:titles(TeamConfig.Titles)), nil, "nobody did anything")
	log:add("a", "Served", 20)
	log:add("a", "Refueled", 1)
	log:add("b", "Served", 3)
	log:add("b", "Refueled", 9)
	log:add("c", "Revived", 1)
	log:add("c", "Served", 2)
	local titles = log:titles(TeamConfig.Titles)
	equal(titles.a, "Face of the store: served 20")
	equal(titles.b, "Pump captain: refueled 9")
	equal(titles.c, "Lifesaver: helped 1 up")
	equal(titles.d, nil)
	-- Everyone doing the same work still gets different titles, or none.
	log = WorkLog.new()
	for _, key in { "a", "b", "c", "d" } do
		log:add(key, "Served", 5)
		log:add(key, "Restocked", 5)
	end
	local seen, count = {}, 0
	for _, title in log:titles(TeamConfig.Titles) do
		assert(not seen[title:match("^[^:]+")], title)
		seen[title:match("^[^:]+")] = true
		count += 1
	end
	equal(count, 2)
end)

case("pay: the same for everyone, by the hours they were there", function()
	local P = TeamConfig.Pay
	equal(WorkLog.pay(P, 6, 6, "S", 3), 135)
	equal(WorkLog.pay(P, 3, 6, "S", 3), 68)
	equal(WorkLog.pay(P, 0, 6, "S", 3), 0)
	equal(WorkLog.pay(P, 99, 6, "S", 3), 135, "never more than a whole night")
	assert(WorkLog.pay(P, 6, 6, "F", 0) < WorkLog.pay(P, 6, 6, "D", 0))
	for _, grade in { "S", "A", "B", "C", "D", "F", "-" } do
		assert(WorkLog.pay(P, 1, 6, grade, 0) >= 0)
	end
	-- Two half nights are never worth more than a whole one, apart from rounding.
	near(WorkLog.pay(P, 3, 6, "B", 2) * 2, WorkLog.pay(P, 6, 6, "B", 2), 1)
end)

case("team: messages and titles are complete", function()
	equal(#TeamConfig.CallOuts, 5, "one row of buttons, and a number key for each")
	local kinds = {}
	for _, title in TeamConfig.Titles do
		assert(title.Detail:find("{n}", 1, true) and title.Weight > 0)
		assert(not kinds[title.Kind])
		kinds[title.Kind] = true
	end
end)

---------------------------------------------------------------- what the player is told

case("prompt hints: what depends on the player, and never more than fits", function()
	local function facts(changes)
		local all = { box = nil, capacity = 12, stock = 2, shelfCapacity = 6, cashier = nil }
		for key, value in changes or {} do
			all[key] = value
		end
		return all
	end
	local function shelf(box: number?, stock: number): string
		return PromptHints.of("Shelf", facts({ box = box, stock = stock })).action
	end
	equal(shelf(nil, 0), "Bring a box first")
	equal(PromptHints.of("Shelf", facts()).isBlocked, true)
	equal(shelf(12, 0), "Add 6 items")
	equal(shelf(3, 0), "Add 3 items", "not more than there is")
	equal(shelf(12, 5), "Add 1 item")
	equal(shelf(12, 7), "Add 0 items", "never less than nothing")
	equal(PromptHints.of("Shelf", facts({ box = 1 })).isBlocked, nil)

	equal(PromptHints.of("SupplyCrate", facts()).object, "Supplies, 12 items")
	equal(PromptHints.of("SupplyCrate", facts()).action, nil, "the server's own words")
	equal(PromptHints.of("SupplyCrate", facts({ box = 3 })).object, "3 of 12 in it")
	for _, box in { 12, 18 } do -- 18 after someone with a bigger box left
		equal(PromptHints.of("SupplyCrate", facts({ box = box })).isBlocked, true)
	end
	equal(PromptHints.of("Register", facts()), nil)
	equal(PromptHints.of("Register", facts({ cashier = "Robin" })).object, "Used by Robin")
	equal(PromptHints.of("Customer", facts({ cashier = "Robin" })), nil, "nothing about customers")
	equal(PromptHints.of(nil, facts()), nil)
end)

case("objectives: the most urgent first, each with what it needs", function()
	local function facts(changes)
		local all = {
			hasPower = true,
			isRearDoorOpen = false,
			queue = 0,
			hasCashier = false,
			cars = 0,
			areCamerasDown = false,
			emptyShelves = 0,
			lowShelves = 0,
			pagesLeft = 0,
			pages = 3,
		}
		for key, value in changes or {} do
			all[key] = value
		end
		return all
	end
	local function ids(changes): string
		local names = {}
		for _, objective in Objectives.list(facts(changes)) do
			table.insert(names, objective.id)
		end
		return table.concat(names, " ")
	end
	equal(ids(), "")
	local everything = {
		hasPower = false,
		isRearDoorOpen = true,
		queue = 2,
		cars = 1,
		areCamerasDown = true,
		emptyShelves = 2,
		lowShelves = 3,
		pagesLeft = 2,
	}
	equal(ids(everything), "Power RearDoor Register Pumps Cameras Shelves Pages")
	equal(Objectives.countUrgent(Objectives.list(facts(everything))), 4)
	everything.hasCashier = true
	equal(Objectives.countUrgent(Objectives.list(facts(everything))), 3, "someone is at the register")
	local seen = {}
	for _, objective in Objectives.list(facts(everything)) do
		assert(not seen[objective.id])
		seen[objective.id] = true
		assert(objective.text ~= "" and objective.icon ~= "")
		assert(not objective.alert or objective.isUrgent, "an alert is always urgent")
	end
	local function text(changes): string
		local objective = Objectives.list(facts(changes))[1]
		return `{objective.text}/{objective.value or ""}`
	end
	equal(text({ emptyShelves = 1, lowShelves = 4 }), "1 empty shelf/")
	equal(text({ emptyShelves = 2 }), "2 empty shelves/")
	equal(text({ lowShelves = 1 }), "1 shelf is nearly empty/")
	equal(text({ lowShelves = 4 }), "4 shelves nearly empty/")
	equal(text({ pagesLeft = 1 }), "Find tonight's pages/2 of 3")
end)

case("progress: how far to the next level, up to the highest", function()
	local function standing(xp: number): string
		local level, share, left = Progress.standing(xp)
		return string.format("%d %.2f %s", level, share, tostring(left))
	end
	equal(standing(0), "1 0.00 100")
	equal(standing(25), "1 0.25 75")
	equal(standing(100), "2 0.00 150")
	equal(
		standing(Progress.xpFor(ProgressConfig.MaxLevel) - 1):match("^%d+"),
		tostring(ProgressConfig.MaxLevel - 1)
	)
	equal(standing(Progress.xpFor(ProgressConfig.MaxLevel)), `{ProgressConfig.MaxLevel} 1.00 nil`)
	equal(standing(1e9), `{ProgressConfig.MaxLevel} 1.00 nil`)
end)

case("upgrades: how many can be bought now", function()
	local function count(coins: number, xp: number, upgrades): number
		return Upgrades.countAffordable({ coins = coins, xp = xp, upgrades = upgrades or {} })
	end
	equal(count(0, 1e9), 0)
	equal(count(1e6, 1e9), #UpgradeConfig)
	assert(count(1e6, 0) < #UpgradeConfig, "some need a level")
	local all = {}
	for _, upgrade in UpgradeConfig do
		all[upgrade.Id] = #upgrade.Levels
	end
	equal(count(1e6, 1e9, all), 0, "nothing left to buy")
end)

Check.finish()
