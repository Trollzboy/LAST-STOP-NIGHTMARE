--[[
	Boots the built place file and plays it with simulated players.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/game
	See engine.luau for what this can and cannot prove.
]]
local roblox = require("@lune/roblox")
local Check = require("./check")
local Engine = require("./engine")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local case, equal, near = Check.case, Check.equal, Check.near

local PLACE = "build/LastStop.rbxl"

local function boot(studio: boolean?)
	local engine = Engine.new(PLACE)
	engine.studio = studio == true
	engine:startServer()
	return engine
end

local function assertClean(engine)
	assert(#engine.errors == 0, "Script errors:\n" .. table.concat(engine.errors, "\n"))
	assert(#engine.warnings == 0, "Warnings:\n" .. table.concat(engine.warnings, "\n"))
end

local function shared(engine)
	return engine.game:GetService("ReplicatedStorage").GameState
end
local function state(engine)
	return shared(engine):GetAttribute("State")
end
local function gui(player, name)
	return player.PlayerGui:FindFirstChild(name)
end
local function pressReady(engine, player)
	engine.signal(gui(player, "Lobby").Panel.Ready, "Activated"):fire()
	engine:run(0.3)
end
local function root(player)
	return player.Character.HumanoidRootPart
end
local function atStation(player)
	return root(player).CFrame.Position.Z > -100
end
local function startShift(engine, players)
	for _, player in players do
		pressReady(engine, player)
	end
	engine:run(ShiftConfig.CountdownSeconds + 0.5)
	equal(state(engine), "Shift")
end
local function find(engine, predicate)
	for _, instance in engine.game:GetDescendants() do
		if predicate(instance) then
			return instance
		end
	end
	error("Not found")
end
local function door(engine, name)
	return find(engine, function(i)
		return i.Name == name and i:HasTag("Door")
	end)
end
local function trigger(engine, part, player)
	engine.signal(part.ProximityPrompt, "Triggered"):fire(nil, player)
	engine:run(0)
end
local function standBy(player, part)
	root(player).CFrame = part.CFrame + roblox.Vector3.new(0, 0, 3)
end

case("solo: full 18-minute shift, lobby to lobby", function()
	local engine = boot()
	local p = engine:join("Solo", 1)
	equal(state(engine), "Lobby")
	equal(atStation(p), false)
	equal(gui(p, "Lobby").Enabled, true)
	equal(gui(p, "HUD").Enabled, false)

	startShift(engine, { p })
	equal(atStation(p), true)
	equal(gui(p, "Lobby").Enabled, false)
	equal(gui(p, "HUD").Enabled, true)
	equal(shared(engine):GetAttribute("ShiftLength"), 1080)

	engine:run(540)
	assert(gui(p, "HUD").Clock.Time.Text:match("^3:0%d AM$"), gui(p, "HUD").Clock.Time.Text)
	near(engine.game:GetService("Lighting").ClockTime, 3, 0.05, "sky follows the clock")

	engine:run(541)
	equal(state(engine), "Results")
	equal(gui(p, "HUD").Enabled, false)
	equal(gui(p, "Results").Enabled, true)
	equal(gui(p, "Results").Panel.Title.Text, "Shift survived")
	equal(gui(p, "Results").Panel.Detail.Text, "Shift 1 ended at 6:00 AM")
	equal(gui(p, "Results").Panel.Worker.Text, "Solo  -  6.0 hours worked")

	engine:run(ShiftConfig.ResultsSeconds + 1)
	equal(state(engine), "Lobby")
	equal(atStation(p), false)
	equal(gui(p, "Results").Enabled, false)
	equal(p:GetAttribute("Ready"), false)
	assertClean(engine)
end)

case("five shifts in a row leave nothing behind", function()
	local engine = boot(true)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	local function measure()
		return #engine.game:GetDescendants(), engine._signals, engine:pendingThreads()
	end
	local instances, connections, threads
	for shift = 1, 5 do
		startShift(engine, { a, b })
		equal(shared(engine):GetAttribute("ShiftNumber"), shift)
		equal(shared(engine):GetAttribute("ShiftLength"), 120, "Studio test length")
		engine:run(140)
		equal(state(engine), "Lobby")
		equal(shared(engine):GetAttribute("ShiftStartedAt"), nil)
		local i, c, t = measure()
		if shift == 1 then
			instances, connections, threads = i, c, t
		else
			equal(i, instances, "instances")
			equal(c, connections, "connections")
			equal(t, threads, "threads")
		end
	end
	assertClean(engine)
end)

case("the Studio test length is ignored in the live game", function()
	local engine = boot(false)
	equal(engine.workspace:GetAttribute("TestShiftSeconds"), 120)
	startShift(engine, { engine:join("A", 1) })
	equal(shared(engine):GetAttribute("ShiftLength"), 1080)
	assertClean(engine)
end)

case("four players: everyone must ready up, and each gets their own spawn", function()
	local engine = boot()
	local players = {}
	for i = 1, 4 do
		players[i] = engine:join("P" .. i, i)
	end
	for i = 1, 3 do
		pressReady(engine, players[i])
	end
	engine:run(10)
	equal(state(engine), "Lobby", "three of four ready")
	local rows = 0
	for _, child in gui(players[1], "Lobby").Panel.Players:GetChildren() do
		if child:IsA("TextLabel") then
			rows += 1
		end
	end
	equal(rows, 4, "rows in the lobby list")
	startShift(engine, { players[4] })
	for i = 1, 4 do
		equal(atStation(players[i]), true)
		for j = i + 1, 4 do
			local gap = (root(players[i]).CFrame.Position - root(players[j]).CFrame.Position).Magnitude
			assert(gap > 3, `P{i} and P{j} overlap`)
		end
	end
	assertClean(engine)
end)

case("pressing the button again cancels the countdown", function()
	local engine = boot()
	local p = engine:join("A", 1)
	pressReady(engine, p)
	equal(state(engine), "Intermission")
	assert(gui(p, "Lobby").Panel.Title.Text:match("^Shift starts in %d$"), "countdown text")
	pressReady(engine, p)
	equal(state(engine), "Lobby")
	engine:run(10)
	equal(state(engine), "Lobby")
	assertClean(engine)
end)

case("the time clock in the lobby also toggles ready, only from close by", function()
	local engine = boot()
	local p = engine:join("A", 1)
	local clock = find(engine, function(i)
		return i:GetAttribute("Kind") == "TimeClock"
	end)
	trigger(engine, clock, p)
	equal(p:GetAttribute("Ready"), false, "too far away")
	standBy(p, clock)
	trigger(engine, clock, p)
	equal(p:GetAttribute("Ready"), true)
	equal(clock.ProximityPrompt.Enabled, true)
	engine:run(6)
	equal(state(engine), "Shift")
	equal(clock.ProximityPrompt.Enabled, false, "no dead prompt during a shift")
	assertClean(engine)
end)

case("late joiner goes straight to the station; leaver keeps partial hours", function()
	local engine = boot(true)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	startShift(engine, { a, b })
	engine:run(60)
	engine:leave(b)
	local c = engine:join("C", 3)
	equal(atStation(c), true)
	equal(gui(c, "HUD").Enabled, true)
	engine:run(60)
	equal(state(engine), "Results")
	local hours = {}
	for _, child in gui(a, "Results").Panel:GetChildren() do
		if child.Name == "Worker" then
			local name, value = child.Text:match("^(%a)  %-  ([%d%.]+)")
			hours[name] = tonumber(value)
		end
	end
	near(hours.A, 6, 0.01)
	near(hours.B, 3, 0.1)
	near(hours.C, 3, 0.1)
	assertClean(engine)
end)

case("everyone leaving mid-shift resets the server for the next group", function()
	local engine = boot()
	local a = engine:join("A", 1)
	startShift(engine, { a })
	engine:leave(a)
	engine:run(1)
	equal(state(engine), "Lobby")
	equal(shared(engine):GetAttribute("ShiftStartedAt"), nil)
	local b = engine:join("B", 2)
	equal(atStation(b), false)
	startShift(engine, { b })
	assertClean(engine)
end)

case("leaving while the character is still loading causes no errors", function()
	local engine = boot()
	local p = engine:join("A", 1)
	engine:kill(p)
	engine:run(ShiftConfig.RespawnSeconds + 0.1)
	engine:leave(p)
	engine:run(5)
	assertClean(engine)
end)

case("death: respawns in the current area, even if the shift changes meanwhile", function()
	local engine = boot(true)
	local p = engine:join("A", 1)
	startShift(engine, { p })
	engine:kill(p)
	engine:run(ShiftConfig.RespawnSeconds + 1)
	equal(p.Character.Humanoid.Health, 100)
	equal(atStation(p), true)

	-- Die so that the lobby transition lands before, during and after the respawn.
	for _, lead in { 1, 4.9, 5.05, 5.15, 5.4 } do
		while state(engine) ~= "Results" do
			engine:run(0.1)
		end
		local lobbyAt = shared(engine):GetAttribute("StateEndsAt") - engine.workspace:GetServerTimeNow()
		engine:run(lobbyAt - lead)
		engine:kill(p)
		engine:run(12)
		equal(state(engine), "Lobby")
		equal(p.Character.Humanoid.Health, 100)
		equal(atStation(p), false, `died {lead}s before the lobby`)
		startShift(engine, { p })
	end
	assertClean(engine)
end)

case("doors: open, close, stay locked in the lobby, and reset each shift", function()
	local engine = boot(true)
	local p = engine:join("A", 1)
	local storage = door(engine, "StorageDoor")
	local closed = storage.CFrame
	standBy(p, storage)
	trigger(engine, storage, p)
	engine:run(1)
	equal(storage.CFrame, closed, "refused in the lobby")

	startShift(engine, { p })
	standBy(p, storage)
	trigger(engine, storage, p)
	equal(storage.CanCollide, false, "passable while swinging")
	equal(storage.ProximityPrompt.ActionText, "Close")
	engine:run(1)
	assert((storage.CFrame.Position - closed.Position).Magnitude > 2, "door moved")
	equal(storage.CanCollide, true)
	trigger(engine, storage, p)
	engine:run(1)
	assert((storage.CFrame.Position - closed.Position).Magnitude < 0.01, "door closed again")

	trigger(engine, storage, p)
	engine:run(150)
	startShift(engine, { p })
	engine:run(1)
	assert((storage.CFrame.Position - closed.Position).Magnitude < 0.01, "closed for the next shift")
	assertClean(engine)
end)

case("doors: reversing mid-swing ends solid and in the right place", function()
	local engine = boot(true)
	local p = engine:join("A", 1)
	startShift(engine, { p })
	local storage = door(engine, "StorageDoor")
	local closed = storage.CFrame
	standBy(p, storage)
	trigger(engine, storage, p)
	engine:run(0.2)
	trigger(engine, storage, p)
	engine:run(1)
	equal(storage.CanCollide, true)
	assert((storage.CFrame.Position - closed.Position).Magnitude < 0.01)
	assertClean(engine)
end)

case("hostile client: bad data, spam, distance and dead players change nothing", function()
	local engine = boot(true)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	local remote = engine.game:GetService("ReplicatedStorage").Remotes.SetReady
	for _, args in
		{
			table.pack(),
			table.pack("true"),
			table.pack(1),
			table.pack({ true }),
			table.pack(true, true),
			table.pack(nil),
		}
	do
		engine:asClient(a, function()
			remote:FireServer(table.unpack(args, 1, args.n))
		end)
		engine:run(1)
	end
	equal(a:GetAttribute("Ready"), false)

	local changes = 0
	a:GetAttributeChangedSignal("Ready"):Connect(function()
		changes += 1
	end)
	engine:asClient(a, function()
		for i = 1, 500 do
			remote:FireServer(i % 2 == 1)
		end
	end)
	assert(changes <= 5, `spam changed ready {changes} times`)
	engine:run(5)
	engine:asClient(a, function()
		remote:FireServer(true)
	end)
	startShift(engine, { b })

	engine:asClient(a, function()
		remote:FireServer(true)
	end)
	equal(a:GetAttribute("Ready"), false, "no readying during a shift")

	local storage = door(engine, "StorageDoor")
	local closed = storage.CFrame
	trigger(engine, storage, a)
	engine:run(1)
	equal(storage.CFrame, closed, "too far away")
	standBy(a, storage)
	engine:kill(a)
	trigger(engine, storage, a)
	engine:run(1)
	equal(storage.CFrame, closed, "dead players cannot interact")
	assertClean(engine)
end)

case("UI fits a small phone in landscape", function()
	local engine = boot()
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(667, 375)
	local p = engine:join("A", 1)
	local lobby = gui(p, "Lobby")
	local scale = lobby.UIScale.Scale
	near(scale, 0.75, 0.001)
	local buttonHeight = lobby.Panel.Ready.Size.Y.Offset * scale
	assert(buttonHeight >= 44, `button is {buttonHeight} px tall`)
	-- Four rows of players, title, button, gaps and padding must fit above the thumb controls.
	local panelHeight = (24 + 26 + 4 * 22 + 60 + 2 * 6) * scale
	assert(panelHeight < 375 * 0.5, `panel is {panelHeight} px tall`)
	-- Rotating or resizing updates the scale.
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1920, 1080)
	engine:run(0.1)
	near(lobby.UIScale.Scale, 1.3, 0.001)
	assertClean(engine)
end)

Check.finish()
