-- Rules that do not need Roblox.   Run: lune run tests/logic
local Check = require("./check")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Clock = require("../src/shared/Logic/Clock")
local GameFlow = require("../src/shared/Logic/GameFlow")
local RequestGate = require("../src/shared/Logic/RequestGate")
local ShiftSession = require("../src/shared/Logic/ShiftSession")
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

Check.finish()
