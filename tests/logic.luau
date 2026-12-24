-- Rules that do not need Roblox.   Run: lune run tests/logic
local Check = require("./check")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Clock = require("../src/shared/Logic/Clock")
local GameFlow = require("../src/shared/Logic/GameFlow")
local RequestGate = require("../src/shared/Logic/RequestGate")
local ShiftSession = require("../src/shared/Logic/ShiftSession")
local ArrivalSchedule = require("../src/shared/Logic/ArrivalSchedule")
local Checkout = require("../src/shared/Logic/Checkout")
local Flicker = require("../src/shared/Logic/Flicker")
local FuelJob = require("../src/shared/Logic/FuelJob")
local Inventory = require("../src/shared/Logic/Inventory")
local Keyframes = require("../src/shared/Logic/Keyframes")
local LanePath = require("../src/shared/Logic/LanePath")
local Ledger = require("../src/shared/Logic/Ledger")
local Money = require("../src/shared/Logic/Money")
local QueueLine = require("../src/shared/Logic/QueueLine")
local WaypointGraph = require("../src/shared/Logic/WaypointGraph")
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
		assert(c.Patience > 20 and c.Weight > 0, name)
		for _, kind in { "Greeting", "Thanks", "WalkOut" } do
			assert(#c.Lines[kind] > 0, `{name} has no {kind} line`)
		end
		if c.Behaviour == "Shopper" then
			shoppers += 1
			assert(c.Look and c.WalkSpeed and c.CardChance and #c.Lines.SoldOut > 0, name)
			assert(c.Items[1] >= 1 and c.Items[2] <= 4, `{name} items`)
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

Check.finish()
