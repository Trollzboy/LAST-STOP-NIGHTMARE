--[[
	Plays together: the crew list, call-outs and marks, goals, pay, idle players, leaving and coming back.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/team
]]
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local EntityConfig = require("../src/shared/Config/EntityConfig")
local JobConfig = require("../src/shared/Config/JobConfig")
local GoalConfig = require("../src/shared/Config/GoalConfig")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local TeamConfig = require("../src/shared/Config/TeamConfig")
local Bot = require("./bot")
local Check = require("./check")
local Engine = require("./engine")
local Play = require("./play")
local case, equal, near = Check.case, Check.equal, Check.near
local assertClean, boot, command, customerAtCounter =
	Play.assertClean, Play.boot, Play.command, Play.customerAtCounter
local gui, notices, place, press, root = Play.gui, Play.notices, Play.place, Play.press, Play.root
local item = Play.item
local send, state, tagged, trigger, waitUntil =
	Play.send, Play.state, Play.tagged, Play.trigger, Play.waitUntil

local CREW, AWAY = EntityConfig.Crew, TeamConfig.Away.AfterSeconds
local PHONE = roblox.Vector2.new(667, 375)

-- Every visible line of the crew list.
local function board(player): string
	local texts = {}
	for _, row in gui(player, "Crew").Panel:GetChildren() do
		if not row:IsA("GuiObject") or not row.Visible then
			continue
		end
		local text = if row:IsA("TextLabel") then row.Text else `{row.Text.Text}  {row.Value.Text}`
		table.insert(texts, { order = row.LayoutOrder, text = text })
	end
	table.sort(texts, function(a, b)
		return a.order < b.order
	end)
	for i, line in texts do
		texts[i] = line.text
	end
	return table.concat(texts, "; ")
end
local function shows(player, text: string)
	assert(board(player):find(text, 1, true), `"{text}" is not in: {board(player)}`)
end
local function goalsOf(engine)
	return serde.decode("json", state(engine, "Goals"))
end
-- Steps far enough to count as moving.
local function fidget(player)
	local cframe = root(player).CFrame
	root(player).CFrame = cframe + roblox.Vector3.new(if cframe.X > 0 then -4 else 4, 0, 0)
end
local function runWith(engine, seconds: number, awake: { any })
	local finish = engine.time + seconds
	while engine.time < finish do
		engine:run(math.min(20, finish - engine.time))
		for _, player in awake do
			fidget(player)
		end
	end
end

---------------------------------------------------------------- the crew list

case("crew list: says who is where and what needs doing, the same for a late joiner", function()
	local engine, players = boot({ "Casey", "Robin", "Sam" })
	local p, q, s = players[1], players[2], players[3]
	engine:run(1)
	shows(p, "Robin  mechanic")
	assert(not board(p):find("Casey", 1, true), "not yourself")
	place(q, 26, 8)
	trigger(engine, tagged(engine, "Register")[1], q)
	place(s, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], s)
	engine:run(1)
	shows(p, "Robin  at the register")
	shows(p, "Sam  on the cameras")
	press(engine, item(s, "Cameras", "Close"))
	local crate = tagged(engine, "SupplyCrate")[1]
	place(s, crate.Position.X, crate.Position.Z + 3)
	trigger(engine, crate, s)
	place(q, 0, 0)
	engine:run(1)
	shows(p, "Robin  mechanic")
	shows(p, "Sam  carrying stock")

	command(engine, p, "Event:Blackout")
	engine:run(7)
	shows(p, "Reset the generator")
	waitUntil(engine, 90, "a queue", function()
		return (state(engine, "Queue") or 0) > 0
	end)
	engine:run(0.6)
	shows(p, `Register  {state(engine, "Queue")} waiting`)
	command(engine, q, "Down")
	local spot = tagged(engine, "HidingSpot")[1]
	place(s, spot.Position.X + 2, spot.Position.Z + 2)
	trigger(engine, spot, s)
	engine:run(15) -- by now only what is urgent is left
	shows(p, "Robin  is down")
	assert(not board(p):find("Sam", 1, true), "Sam needs no help")
	press(engine, item(p, "Dock", "Crew"))
	shows(p, "Sam  hiding")

	-- Someone who joins now sees the same as everyone else.
	local late = engine:join("Alex", 9)
	engine:run(1)
	for _, line in { "Robin  is down", "Sam  hiding", "Casey  clerk", "Reset the generator" } do
		shows(late, line)
	end
	local function goalsPart(text: string): string
		return text:match("Goals tonight.*")
	end
	equal(goalsPart(board(late)), goalsPart(board(p)))
	equal(gui(late, "HUD").Alert.Text, gui(p, "HUD").Alert.Text)
	for _, name in { "Reputation", "Money" } do
		equal(gui(late, "HUD").Clock[name].Value.Text, gui(p, "HUD").Clock[name].Value.Text)
	end
	assert(root(q):FindFirstChild("DownMarker"))
	assertClean(engine)
end)

case("crew list: all of it at the start, then only what needs doing, and nothing on a phone", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local crew = gui(p, "Crew")
	engine:run(12)
	equal(crew.Panel.Visible, true, "wide")
	assert(board(p):find("Goals tonight", 1, true), board(p))
	engine:run(6)
	equal(crew.Panel.Visible, false, "nothing needs doing")
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("CamerasDown", true)
	engine:run(0.5)
	local brief = board(p)
	assert(crew.Panel.Visible and not brief:find("Goals tonight", 1, true), brief)
	assert(brief:find("camera", 1, true), brief)
	press(engine, item(p, "Dock", "Crew"))
	assert(board(p):find("Goals tonight", 1, true), "all of it by choice")
	engine:run(20)
	assert(board(p):find("Goals tonight", 1, true), "for as long as the player likes")
	press(engine, item(p, "Dock", "Crew"))
	assert(not board(p):find("Goals tonight", 1, true), "and back")
	assert(crew.Panel.Size.X.Offset < 290, "narrower")
	assertClean(engine)

	engine = Engine.new("build/LastStop.rbxl")
	engine.workspace.CurrentCamera.ViewportSize = PHONE
	engine:startServer()
	p = engine:join("Casey", 1)
	crew = gui(p, "Crew")
	equal(crew.Enabled, false, "not in the lobby")
	press(engine, item(p, "Lobby", "Ready"))
	engine:run(ShiftConfig.CountdownSeconds + 1)
	equal(crew.Panel.Visible, false, "the name of the night comes first")
	engine:run(8)
	equal(crew.Panel.Visible, true, "then it shows itself")
	engine:run(10)
	equal(crew.Panel.Visible, false)
	press(engine, item(p, "Dock", "Crew"))
	equal(crew.Panel.Visible, true)
	press(engine, item(p, "Dock", "Crew"))
	equal(crew.Panel.Visible, false)
	assertClean(engine)
end)

---------------------------------------------------------------- call-outs and marks

case("call-outs: everyone sees who said what, even from someone who is down or hiding", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	press(engine, item(p, "Dock", "CallOuts"))
	press(engine, item(p, "CallOuts", "Call3"))
	equal(gui(p, "CallOuts").Enabled, false, "closes by itself")
	for _, player in players do
		assert(notices(player):find("Casey: On my way", 1, true), notices(player))
	end
	equal(root(p).CallMarker.Text.Text, "On my way")
	engine:run(7)
	equal(root(p):FindFirstChild("CallMarker"), nil)
	command(engine, q, "Down")
	send(engine, q, "CallOut", 1)
	assert(notices(p):find("Robin: I need help", 1, true), notices(p))
	local spot = tagged(engine, "HidingSpot")[1]
	place(p, spot.Position.X + 2, spot.Position.Z + 2)
	trigger(engine, spot, p)
	send(engine, p, "CallOut", 4)
	assert(notices(q):find("Casey: It is close. Hide!", 1, true), notices(q))
	equal(root(p):FindFirstChild("CallMarker"), nil, "does not point under the floor")
	-- Nobody to call when alone.
	engine:leave(q)
	engine:run(0.2)
	equal(gui(p, "CallOuts").Enabled, false)
	equal(item(p, "Dock", "CallOuts").Visible, false)
	assertClean(engine)
end)

case("call-outs: nonsense and spam get nowhere, and cannot hide a warning", function()
	local engine, players = boot({ "Casey", "Robin", "Sam", "Alex" })
	local p, q = players[1], players[2]
	for _, bad in { 0, 6, -1, 1.5, 0 / 0, "1", true } do
		send(engine, p, "CallOut", bad)
	end
	assert(not notices(q):find("Casey:"), notices(q))
	engine:run(20)
	command(engine, q, "Event:UnlockedDoor")
	local count = 0
	for _ = 1, 40 do
		engine:asClient(p, function()
			engine.game:GetService("ReplicatedStorage").Remotes.CallOut:FireServer(1)
		end)
	end
	for _, label in gui(q, "Notices").List:GetChildren() do
		if label:IsA("TextLabel") and label.Text:find("Casey:") then
			count += 1
		end
	end
	assert(count <= 2, `{count} messages at once`)
	-- Three players calling out twice each, right after a warning.
	engine:run(10)
	command(engine, q, "Event:CameraInterference")
	local warning = "The cameras are losing signal"
	assert(notices(q):find(warning, 1, true), notices(q))
	for i = 1, 2 do
		for _, caller in { p, players[3], players[4] } do
			send(engine, caller, "CallOut", i)
		end
	end
	local all = notices(q)
	assert(all:find(warning, 1, true), `"{warning}" was pushed out by: {all}`)
	assert(all:find("Alex:", 1, true), all)
	assertClean(engine)
end)

-- Where a customer appears on this player's screen; without a player, on the first one's.
local function screenPosition(engine, model, player)
	return engine:as(player, function()
		return engine.workspace.CurrentCamera:WorldToScreenPoint(model.HumanoidRootPart.Position)
	end)
end
local function click(engine, x: number, y: number, isUsed: boolean?)
	local input = {
		UserInputType = roblox.Enum.UserInputType.MouseButton1,
		Position = roblox.Vector3.new(x, y, 0),
	}
	engine.signal(engine.game:GetService("UserInputService"), "InputBegan"):fire(nil, input, isUsed == true)
	engine:run(0.3)
end

case("marks: tap a customer on the cameras, and everyone sees who marked them", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	local console = tagged(engine, "SecurityConsole")[1]
	place(p, 26, -18)
	trigger(engine, console, p)
	local model = waitUntil(engine, 60, "a customer on camera 1", function()
		for _, other in Play.walkers(engine) do
			local _, isVisible = screenPosition(engine, other)
			if isVisible and other.HumanoidRootPart.Position.Z < 14 then
				return other
			end
		end
		return nil
	end)
	local at = screenPosition(engine, model)
	click(engine, at.X + 300, at.Y)
	equal(model:GetAttribute("MarkedBy"), nil, "missed")
	click(engine, at.X, at.Y, true)
	equal(model:GetAttribute("MarkedBy"), nil, "pressed a button, not the picture")
	at = screenPosition(engine, model)
	click(engine, at.X + 20, at.Y - 20)
	equal(model:GetAttribute("MarkedBy"), "Casey")
	equal(model.Head.MarkedBy.Text.Text, "Marked by Casey")
	-- A finger works too, and a second player adds their name.
	place(q, 26, -18)
	trigger(engine, console, q)
	at = screenPosition(engine, model, q)
	press(engine, item(p, "Cameras", "Close"))
	engine
		.signal(engine.game:GetService("UserInputService"), "TouchTap")
		:fire(nil, { roblox.Vector2.new(at.X, at.Y) }, false)
	engine:run(0.3)
	equal(model:GetAttribute("MarkedBy"), "Casey and Robin")
	-- Tapping again takes it back. Leaving the game does too.
	at = screenPosition(engine, model, q)
	click(engine, at.X, at.Y)
	equal(model:GetAttribute("MarkedBy"), "Casey")
	engine:leave(p)
	equal(model:GetAttribute("MarkedBy"), nil)
	engine:run(0.1)
	equal(model.Head:FindFirstChild("MarkedBy"), nil)
	assertClean(engine)
end)

case("marks: one per player, from close by too, gone once decided, and never a hint", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	local first = customerAtCounter(engine, p, "KnowsName")
	send(engine, q, "CameraMark", first:GetAttribute("VisitId"))
	equal(first:GetAttribute("MarkedBy"), nil, "not watching the cameras")
	place(q, first.HumanoidRootPart.Position.X + 5, first.HumanoidRootPart.Position.Z)
	send(engine, q, "CallOut", 2)
	equal(first:GetAttribute("MarkedBy"), "Robin")
	assert(notices(p):find("Robin: Watch this customer", 1, true), notices(p))
	press(engine, item(p, "Register", "Refuse"))
	equal(first:GetAttribute("MarkedBy"), nil, "decided")

	-- Someone lying on the floor can say it, but cannot point.
	local other = customerAtCounter(engine, p)
	place(q, other.HumanoidRootPart.Position.X + 5, other.HumanoidRootPart.Position.Z)
	command(engine, q, "Down")
	send(engine, q, "CallOut", 2)
	assert(notices(p):find("Robin: Watch this customer", 1, true), notices(p))
	equal(other:GetAttribute("MarkedBy"), nil)
	place(p, root(q).Position.X + 3, root(q).Position.Z)
	trigger(engine, root(q), p)
	place(p, 26, 8)
	trigger(engine, tagged(engine, "Register")[1], p)
	press(engine, item(p, "Register", "Refuse"))

	-- On the cameras, made-up numbers do nothing.
	place(q, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], q)
	for _, bad in { 0, -1, 1e9, 0.5, 0 / 0, "1" } do
		send(engine, q, "CameraMark", bad)
		engine:run(0.4)
	end
	send(engine, q, "CameraMark", first:GetAttribute("VisitId"))
	equal(first:GetAttribute("MarkedBy"), nil, "their visit is over")
	-- A new mark moves the old one.
	local second = customerAtCounter(engine, p)
	send(engine, q, "CameraMark", second:GetAttribute("VisitId"))
	equal(second:GetAttribute("MarkedBy"), "Robin")
	local third = waitUntil(engine, 90, "another customer", function()
		for _, other in Play.walkers(engine) do
			if other:GetAttribute("VisitId") > second:GetAttribute("VisitId") then -- not one who is leaving
				return other
			end
		end
		return nil
	end)
	send(engine, q, "CameraMark", third:GetAttribute("VisitId"))
	equal(second:GetAttribute("MarkedBy"), nil)
	equal(third:GetAttribute("MarkedBy"), "Robin")
	assertClean(engine)
end)

---------------------------------------------------------------- goals and pay

case("goals: counted by the server as the crew works, and settled in the results", function()
	local engine, players = boot({ "Casey", "Robin" }, 300, 5)
	local bots = {
		Bot.new(engine, players[1]),
		Bot.new(engine, players[2], { jobs = { fuel = true, stock = true } }),
	}
	equal(#goalsOf(engine), #GoalConfig.Groups)
	local reached, last = {}, nil
	Bot.run(engine, bots, 400, function()
		for text in notices(players[1]):gmatch("Goal reached: ([^|]+)") do
			reached[text:gsub("%s+$", "")] = true
		end
		last = if state(engine, "Goals") then goalsOf(engine) else last
		return state(engine, "State") == "Results"
	end)
	for _, goal in last do
		assert(goal.have >= 0 and goal.need >= 0)
		if goal.state == "Done" then
			assert(reached[goal.text], `nobody was told: {goal.text}`)
		end
	end
	engine:run(0.5)
	equal(state(engine, "Goals"), nil, "gone with the shift")
	local lines = Bot.results(players[1])
	local function shared(all: { string }): string
		-- What you earned comes first, and is yours alone.
		local crew = {}
		for _, line in all do
			if not line:find("your own job", 1, true) and not line:find("^You earned") then -- the bonus is in it
				table.insert(crew, line)
			end
		end
		return table.concat(crew, "|"):gsub("^.-|Grade", "Grade")
	end
	equal(shared(lines), shared(Bot.results(players[2])), "everyone sees the same")
	local pays = {}
	for _, line in lines do
		local pay = line:match("hours  (%d+) coins")
		if pay then
			table.insert(pays, pay)
		end
	end
	equal(#pays, 2)
	-- The same hours are worth the same. Only the bonus for the own job can differ, and it is small.
	assert(
		math.abs(tonumber(pays[1]) - tonumber(pays[2])) <= JobConfig.MostBonus,
		table.concat(pays, " and ")
	)
	assert(tonumber(pays[1]) > 0)
	assertClean(engine)
end)

case("goals: smaller when someone leaves, back when they return, larger for a newcomer", function()
	local engine, players = boot({ "Casey", "Robin", "Sam", "Alex" })
	local function need(): number
		return goalsOf(engine)[1].need
	end
	local four = need()
	runWith(engine, 60, players)
	engine:leave(players[4])
	local three = need()
	assert(three < four, `{four} then {three}`)
	players[4] = engine:join("Alex", 4)
	near(need(), four, 1)
	engine:leave(players[4])
	engine:leave(players[3])
	engine:leave(players[2])
	assert(need() < three)
	assert(need() >= GoalConfig.Groups[1][2].Need, "still a real goal")
	assertClean(engine)
end)

case("goals: serving an anomaly counts like any customer, so the goal gives nothing away", function()
	-- Try nights until the goal is to serve customers.
	for night = 1, 60 do
		math.randomseed(night)
		local engine = Engine.new("build/LastStop.rbxl")
		engine.studio = true
		engine.workspace:SetAttribute("TestCalm", true)
		engine:startServer()
		local p = engine:join("Casey", 1)
		press(engine, item(p, "Lobby", "Ready"))
		engine:run(ShiftConfig.CountdownSeconds + 1)
		if not goalsOf(engine)[1].text:find("^Serve") then
			continue
		end
		customerAtCounter(engine, p, "FacesAway")
		local bot = Bot.new(engine, p, { judges = false, jobs = { register = true } })
		Bot.run(engine, { bot }, 60, function()
			return state(engine, "Earnings") > 0
		end)
		equal(goalsOf(engine)[1].have, 1)
		assertClean(engine)
		return
	end
	error("The goal to serve customers never came up")
end)

---------------------------------------------------------------- idle players

case("away: an idle player holds up neither the start, the difficulty nor the pay", function()
	local engine = Engine.new("build/LastStop.rbxl")
	engine:startServer()
	local p, idle = engine:join("Casey", 1), engine:join("Robin", 2)
	press(engine, item(p, "Lobby", "Ready"))
	engine:run(10)
	equal(state(engine, "State"), "Lobby", "waits for them at first")
	engine:run(AWAY)
	equal(idle:GetAttribute("Away"), true)
	assert(state(engine, "State") ~= "Lobby", "then starts without them")
	engine:run(ShiftConfig.CountdownSeconds + 1)
	equal(state(engine, "State"), "Shift")
	equal(root(idle).Position.Z < 60, true, "they come along")
	engine:run(2)
	equal(idle:GetAttribute("Away"), true, "being moved by the game is not moving")
	fidget(p)
	engine:run(2)
	press(engine, item(p, "Dock", "Crew"))
	shows(p, "Robin  away")
	-- Early in the shift: near its end one more player hardly changes the smallest goal, "Refuel 5 cars".
	local alone = goalsOf(engine)[1].need
	Bot.run(engine, { Bot.new(engine, p) }, 100)
	equal(idle:GetAttribute("Away"), true)
	equal(p:GetAttribute("Away"), nil)
	-- They are back as soon as they move.
	fidget(idle)
	engine:run(1.5)
	equal(idle:GetAttribute("Away"), nil)
	assert(goalsOf(engine)[1].need > alone, "now there are two")
	assertClean(engine)
end)

case("away: hours stop, so standing still earns nothing", function()
	local engine, players = boot({ "Casey", "Robin" }, 600)
	Bot.run(engine, { Bot.new(engine, players[1]) }, 620, function()
		return state(engine, "State") == "Results"
	end)
	engine:run(0.5)
	local text = table.concat(Bot.results(players[1]), "; ")
	local casey, robin = text:match("Casey  ([%d%.]+) hours"), text:match("Robin  ([%d%.]+) hours")
	near(tonumber(casey), 6, 0.05, text)
	near(tonumber(robin), 6 * AWAY / 600, 0.15, text)
	assertClean(engine)
end)

case("register: a quiet cashier keeps it, but anyone can take over from an idle one", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	local register = tagged(engine, "Register")[1]
	for _, player in players do
		place(player, 26, 8)
	end
	trigger(engine, register, p)
	trigger(engine, register, q)
	equal(gui(q, "Register").Enabled, false, "in use")
	assert(notices(q):find("Casey is using the register", 1, true))
	engine:run(AWAY + 5)
	equal(gui(p, "Register").Enabled, true, "still theirs while nobody else wants it")
	trigger(engine, register, q)
	equal(gui(q, "Register").Enabled, true)
	equal(gui(p, "Register").Enabled, false)
	assert(notices(p):find("Robin took over the register", 1, true))
	equal(p:GetAttribute("Job"), nil)
	equal(q:GetAttribute("Job"), "Register")
	assertClean(engine)
end)

---------------------------------------------------------------- leaving, returning, and acting at the same time

case("leaving and coming back: still down, hours and work kept, and everyone is told", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	local crate, shelf = tagged(engine, "SupplyCrate")[1], tagged(engine, "Shelf")[1]
	place(q, crate.Position.X, crate.Position.Z + 3)
	trigger(engine, crate, q)
	place(q, shelf.Position.X + 3, shelf.Position.Z)
	trigger(engine, shelf, q)
	command(engine, q, "Down")
	engine:leave(q)
	engine:run(1)
	assert(notices(p):find("Robin left the shift", 1, true), notices(p))
	assert(not board(p):find("Robin", 1, true), board(p))
	engine:run(4)
	q = engine:join("Robin", 2)
	engine:run(0.5)
	assert(notices(p):find("Robin joined the shift", 1, true), notices(p))
	assert(q:GetAttribute("Downed"), "still down")
	equal(root(q).Anchored, true)
	place(p, root(q).Position.X + 3, root(q).Position.Z)
	trigger(engine, root(q), p)
	equal(q:GetAttribute("Downed"), nil)
	equal(root(q).Anchored, false)
	-- Down again, gone for longer than it lasts: up when they return.
	engine:run(CREW.GraceSeconds)
	command(engine, q, "Down")
	engine:leave(q)
	engine:run(CREW.WakeSeconds + 5)
	q = engine:join("Robin", 2)
	engine:run(1)
	equal(q:GetAttribute("Downed"), nil)
	equal(root(q).Anchored, false)
	assertClean(engine)
end)

case("the cashier disconnecting with a queue frees the register at once", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	customerAtCounter(engine, p)
	command(engine, q, "Event:Blackout")
	engine:run(6)
	equal(state(engine, "Power"), false)
	local generator = tagged(engine, "Generator")[1]
	place(q, generator.Position.X + 2, generator.Position.Z)
	engine:run(0.1)
	-- The register screen updates when the power returns, right after its cashier has gone.
	engine:leave(p)
	trigger(engine, generator, q)
	equal(state(engine, "Power"), true)
	place(q, 26, 8)
	trigger(engine, tagged(engine, "Register")[1], q)
	equal(gui(q, "Register").Enabled, true)
	assertClean(engine)
end)

case("a shift that ends in a blackout leaves nothing on the crew list", function()
	local engine, players = boot({ "Casey" }, 100)
	engine:run(85)
	command(engine, players[1], "Event:Blackout")
	engine:run(10)
	equal(state(engine, "Power"), false)
	waitUntil(engine, 20, "the results", function()
		return state(engine, "State") == "Results"
	end)
	equal(state(engine, "Queue"), nil)
	equal(state(engine, "Goals"), nil)
	equal(gui(players[1], "Crew").Enabled, false)
	assertClean(engine)
end)

case("two players doing the same thing at once: it happens once", function()
	local engine, players = boot({ "Casey", "Robin", "Sam" })
	local function together(part, ...)
		for _, player in { ... } do
			place(player, part.Position.X + 2, part.Position.Z)
		end
		engine:run(0.1)
		for _, player in { ... } do
			engine.signal(part.ProximityPrompt, "Triggered"):fire(nil, player)
		end
		engine:run(0.3)
	end
	local p, q, s = players[1], players[2], players[3]
	for _, door in tagged(engine, "Door") do
		together(door, p, q)
		equal(door:GetAttribute("IsOpen"), true, `{door.Name} opened`)
		engine:run(1)
		together(door, p, q, s)
		equal(door:GetAttribute("IsOpen"), false, `{door.Name} closed`)
		engine:run(1)
	end
	command(engine, s, "Down")
	together(root(s), p, q)
	equal(s:GetAttribute("Downed"), nil)
	command(engine, p, "Event:Blackout")
	engine:run(6)
	together(tagged(engine, "Generator")[1], p, q)
	equal(state(engine, "Power"), true)
	assertClean(engine)
end)

for round = 1, 3 do
	case(`players coming, going, dying and idling at random for a whole evening ({round})`, function()
		math.randomseed(round * 31)
		local engine = Engine.new("build/LastStop.rbxl")
		engine.studio = true
		engine.workspace:SetAttribute("TestShiftSeconds", 200)
		engine:startServer()
		engine:run(1)
		local connections = engine._signals
		local here, bots, nextId = {}, {}, 0
		local states, joins, leaves = {}, 0, 0
		local gone: { number } = {}
		local function join()
			local id
			if #gone > 0 and math.random() < 0.5 then
				id = table.remove(gone, math.random(#gone))
			else
				nextId += 1
				id = nextId
			end
			local player = engine:join("P" .. id, id)
			joins += 1
			table.insert(here, player)
			table.insert(bots, Bot.new(engine, player, { careful = math.random() < 0.7 }))
		end
		local function leave(i: number)
			local player = table.remove(here, i)
			table.remove(bots, i)
			table.insert(gone, player.UserId)
			engine:leave(player)
			leaves += 1
		end
		join()
		local finish = engine.time + 1100
		while engine.time < finish do
			Bot.run(engine, bots, math.random(2, 14))
			local now = state(engine, "State")
			states[now] = (states[now] or 0) + 1
			local roll = math.random()
			if roll < 0.2 and #here < 4 then
				join()
			elseif roll < 0.32 and #here > 0 then
				leave(math.random(#here))
			elseif roll < 0.38 and #here > 0 then
				local player = here[math.random(#here)]
				if player.Character and player.Character:FindFirstChild("Humanoid") then
					engine:kill(player)
				end
			elseif roll < 0.44 and #here > 0 and now == "Shift" then
				command(engine, here[1], "Down")
			end
			if #here == 0 then
				join()
			end
			for _, player in here do
				if now == "Lobby" and not player:GetAttribute("Ready") then
					press(engine, item(player, "Lobby", "Ready"))
				end
			end
			-- What must always be true.
			equal(#engine.players:GetPlayers(), #here)
			for _, player in here do
				local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if body and state(engine, "State") == "Lobby" then
					equal(body.Anchored, false, "free to move in the lobby")
				end
			end
			assert(#Play.walkers(engine) <= 8, "too many customers")
		end
		assert((states.Shift or 0) > 20 and (states.Results or 0) + (states.Lobby or 0) > 0)
		-- Everyone goes home: nothing may stay behind.
		while #here > 0 do
			leave(1)
		end
		engine:run(2)
		equal(state(engine, "State"), "Lobby")
		for _, tag in { "Customer", "Vehicle", "Attendant" } do
			equal(#tagged(engine, tag), 0, tag)
		end
		for _, name in { "Goals", "Queue", "Danger", "Reputation" } do
			equal(state(engine, name), nil, name)
		end
		equal(engine._signals, connections, "connections left behind")
		print(`        ({joins} joined, {leaves} left, {state(engine, "ShiftNumber")} shifts)`)
		assertClean(engine)
	end)
end

case("network: a full night with four players stays light", function()
	local engine, players = boot({ "Casey", "Robin", "Sam", "Alex" }, 1080, 7)
	local bots = {}
	local roles = {
		{ register = true, fuel = true, stock = true },
		{ fuel = true, stock = true },
		{ cameras = true },
		{ fuel = true, stock = true },
	}
	for i, player in players do
		bots[i] = Bot.new(engine, player, { jobs = roles[i] })
	end
	engine.traffic = { attributes = {}, remotes = {} }
	local began = engine.time
	Bot.run(engine, bots, 1100, function()
		return state(engine, "State") == "Results"
	end)
	local seconds, list, total = engine.time - began, {}, 0
	for _, names in engine.traffic do
		for name, count in names do
			total += count
			table.insert(list, { name = name, count = count })
		end
	end
	table.sort(list, function(a, b)
		return a.count > b.count
	end)
	local top = {}
	for i = 1, 5 do
		top[i] = string.format("%s %.2f", list[i].name, list[i].count / seconds / 4)
	end
	local rate = total / seconds / 4
	print(
		string.format(
			"        (%.1f updates a second for each player; most: %s)",
			rate,
			table.concat(top, ", ")
		)
	)
	assert(rate < 12, `{rate} updates a second`)
	assertClean(engine)
end)

Check.finish()
