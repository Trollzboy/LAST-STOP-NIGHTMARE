--[[
	Boots the built place file and plays it with simulated players.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/game
	See engine.luau for what this can and cannot prove.
]]
local roblox = require("@lune/roblox")
local Check = require("./check")
local Bot = require("./bot")
local Engine = require("./engine")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local StationConfig = require("../src/shared/Config/StationConfig")
local Customers = require("./load")("src/shared/Config/Customers")
local Mood = require("./load")("src/shared/Config/MoodConfig")
local Money = require("../src/shared/Logic/Money")
local case, equal, near = Check.case, Check.equal, Check.near

local PLACE = "build/LastStop.rbxl"

-- `studioLength` runs a short Studio test shift; without it the shift is the real 18 minutes.
local function boot(studioLength: number?)
	math.randomseed(1234) -- the same customers every run
	local engine = Engine.new(PLACE)
	engine.studio = studioLength ~= nil
	if studioLength then
		engine.workspace:SetAttribute("TestShiftSeconds", studioLength)
	end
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
local function tagged(engine, tag)
	return engine.game:GetService("CollectionService"):GetTagged(tag)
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

	local bot = Bot.new(engine, p)
	Bot.run(engine, { bot }, 540)
	assert(gui(p, "HUD").Clock.Time.Text:match("^3:0%d AM$"), gui(p, "HUD").Clock.Time.Text)
	near(engine.game:GetService("Lighting").ClockTime, 3, 0.05, "sky follows the clock")

	local earnedBefore = 0
	Bot.run(engine, { bot }, 600, function()
		earnedBefore = shared(engine):GetAttribute("Earnings") or earnedBefore
		return state(engine) == "Results"
	end)
	equal(state(engine), "Results")
	engine:run(0.5)
	equal(gui(p, "HUD").Enabled, false)
	equal(gui(p, "Results").Enabled, true)
	equal(gui(p, "Results").Panel.Title.Text, "Shift survived")
	equal(gui(p, "Results").Panel.Detail.Text, "Shift 1 ended at 6:00 AM")
	equal(gui(p, "Results").Panel.Worker.Text, "Solo  -  6.0 hours worked")
	local lines = {}
	for _, child in gui(p, "Results").Panel:GetChildren() do
		if child.Name == "Line" then
			table.insert(lines, child.Text)
		end
	end
	print("        (" .. table.concat(lines, "; ") .. ")")
	assert(table.find(lines, `Station earned {Money.format(earnedBefore)}`), "results match the HUD")

	engine:run(ShiftConfig.ResultsSeconds + 1)
	equal(state(engine), "Lobby")
	equal(atStation(p), false)
	equal(gui(p, "Results").Enabled, false)
	equal(p:GetAttribute("Ready"), false)
	assertClean(engine)
end)

case("five shifts in a row leave nothing behind", function()
	local engine = boot(120)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	local function measure()
		return #engine.game:GetDescendants(), engine._signals, engine:pendingThreads()
	end
	local instances, connections, threads
	for shift = 1, 5 do
		startShift(engine, { a, b })
		equal(shared(engine):GetAttribute("ShiftNumber"), shift)
		equal(shared(engine):GetAttribute("ShiftLength"), 120, "Studio test length")
		-- Some shifts are worked, some are ignored.
		Bot.run(engine, if shift % 2 == 1 then { Bot.new(engine, a), Bot.new(engine, b) } else {}, 140)
		equal(state(engine), "Lobby")
		equal(shared(engine):GetAttribute("ShiftStartedAt"), nil)
		equal(shared(engine):GetAttribute("Earnings"), nil)
		equal(#tagged(engine, "Customer"), 0, "customers left over")
		engine:run(5) -- let notices fade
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
	local engine = boot()
	assert(engine.workspace:GetAttribute("TestShiftSeconds") > 0, "the place file sets a short test shift")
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
	local engine = boot(120)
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
	local engine = boot(120)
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
	local engine = boot(120)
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
	local engine = boot(120)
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
	local engine = boot(120)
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
	-- The register at its tallest (four items) and the HUD must not overlap.
	local hud = (24 + 34 + 18 + 20 + 18 + 3 * 6) * scale + 8 * scale
	local register = (24 + 26 + (2 * 60 + 8) + 28 + 60 + 3 * 6) * scale + 8 * scale
	assert(hud + register < 375, `{hud + register} px used`)
	-- Rotating or resizing updates the scale.
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1920, 1080)
	engine:run(0.1)
	near(lobby.UIScale.Scale, 1.3, 0.001)
	assertClean(engine)
end)

---------------------------------------------------------------- Phase 2

-- Waits for something, failing after `seconds`.
local function waitUntil(engine, seconds, label, predicate)
	local finish = engine.time + seconds
	while engine.time < finish do
		local result = predicate()
		if result then
			return result
		end
		engine:run(0.1)
	end
	error(`Timed out waiting for {label}`, 2)
end
local function walkers(engine)
	local found = {}
	for _, model in tagged(engine, "Customer") do
		if model:FindFirstChild("HumanoidRootPart") then
			table.insert(found, model)
		end
	end
	return found
end
local function inQueue(engine)
	for _, model in walkers(engine) do
		if model:GetAttribute("Patience") then
			return model
		end
	end
	return nil
end
local function button(p, index)
	return gui(p, "Register").Panel.Buttons:FindFirstChild(`Option{index}`)
end
local function press(engine, b)
	engine.signal(b, "Activated"):fire()
	engine:run(0.2)
end
local function reputation(engine)
	return shared(engine):GetAttribute("Reputation")
end

case("teams of 1, 2 and 4 can run a full shift, and nobody walks through walls", function()
	local results = {}
	for _, size in { 1, 2, 4 } do
		local engine = boot()
		engine.walls = {}
		for _, name in { "Counter", "ShelfBase", "Refrigerator", "FuelPump1", "FuelPump2", "CanopyPillar" } do
			for _, i in engine.workspace.Map:GetDescendants() do
				if i.Name == name then
					table.insert(engine.walls, i)
				end
			end
		end
		local players, bots = {}, {}
		local roles = {
			{ register = true, fuel = true, stock = true },
			{ fuel = true, stock = true },
			{ stock = true },
			{ fuel = true },
		}
		for i = 1, size do
			players[i] = engine:join("P" .. i, i)
			bots[i] = Bot.new(engine, players[i], { jobs = roles[i] })
		end
		startShift(engine, players)
		local most, stats = 0, nil
		Bot.run(engine, bots, 1100, function()
			most = math.max(most, #walkers(engine))
			stats = { reputation(engine) or stats[1], shared(engine):GetAttribute("Earnings") or stats[2] }
			return state(engine) ~= "Shift"
		end)
		engine:run(0.5)
		equal(gui(players[1], "Results").Panel.Title.Text, "Shift survived", `team of {size}`)
		local wall = next(engine.collisions)
		assert(not wall, `A customer walked through {wall}`)
		assert(most <= 7, `{most} shoppers at once`)
		local text = {}
		for _, child in gui(players[1], "Results").Panel:GetChildren() do
			if child.Name == "Line" then
				table.insert(text, child.Text)
			end
		end
		table.insert(results, `        ({size}: {table.concat(text, "; ", 1, 4)})`)
		assertClean(engine)
	end
	print(table.concat(results, "\n"))
end)

case("an ignored station fails, once, before morning", function()
	local engine = boot()
	local p = engine:join("Idle", 1)
	startShift(engine, { p })
	local began = engine.time
	waitUntil(engine, 1080, "failure", function()
		return state(engine) == "Results"
	end)
	engine:run(0.5)
	local minutes = (engine.time - began) / 60
	print(string.format("        (failed after %.1f minutes)", minutes))
	assert(minutes > 4, "there is time to learn")
	equal(gui(p, "Results").Panel.Title.Text, "Shift failed")
	equal(#tagged(engine, "Customer"), 0)
	engine:run(20)
	equal(state(engine), "Lobby")
	assertClean(engine)
end)

case("20 shoppers in a row, none stuck, all gone afterwards", function()
	local engine = boot()
	local p = engine:join("A", 1)
	startShift(engine, { p })
	local seen, count = {}, 0
	Bot.run(engine, { Bot.new(engine, p) }, 1070, function()
		for _, model in walkers(engine) do
			if not seen[model] then
				seen[model] = engine.time
				count += 1
			end
		end
		return count >= 20
	end)
	assert(count >= 20, `only {count} shoppers`)
	assertClean(engine) -- getting stuck prints a warning, which fails this
end)

case("a blocked customer is moved along instead of being stuck forever", function()
	local engine = boot(300)
	startShift(engine, { engine:join("A", 1) })
	local customer = waitUntil(engine, 60, "a shopper", function()
		return walkers(engine)[1]
	end)
	engine.frozen = true
	local before = customer.HumanoidRootPart.Position
	engine:run(4)
	assert((customer.HumanoidRootPart.Position - before).Magnitude > 5, "moved")
	assert(#engine.warnings > 0 and engine.warnings[1]:find("Stuck"), "reported")
end)

case("register: scan, charge, and the sale counts once", function()
	local engine = boot(300)
	local p = engine:join("A", 1)
	startShift(engine, { p })
	local register = tagged(engine, "Register")[1]
	standBy(p, register)
	trigger(engine, register, p)
	engine:run(0.2)
	equal(gui(p, "Register").Enabled, true)
	waitUntil(engine, 90, "a customer at the counter", function()
		return button(p, 1)
	end)
	local before = reputation(engine)
	local expected, items = 0, 0
	while button(p, items + 1) do
		items += 1
		local dollars, c = button(p, items).Text:match("%$(%d+)%.(%d%d)")
		expected += dollars * 100 + c
	end
	-- Scanning the same item many times counts once.
	for _ = 1, 3 do
		local remote = engine.game:GetService("ReplicatedStorage").Remotes.RegisterScan
		engine:asClient(p, function()
			remote:FireServer(1)
		end)
	end
	for i = 2, items do
		press(engine, button(p, i))
	end
	local title = gui(p, "Register").Panel.Title
	assert(title.Text:find("card") or title.Text:find("change"), title.Text)
	local pay = engine.game:GetService("ReplicatedStorage").Remotes.RegisterPay
	engine:asClient(p, function()
		for option = 1, 3 do
			pay:FireServer(option)
			pay:FireServer(option)
		end
	end)
	equal(shared(engine):GetAttribute("Earnings"), expected)
	assert(reputation(engine) <= before + StationConfig.Reputation.Served, "one reward")
	assertClean(engine)
end)

case("register: one operator at a time, closes when you walk off, die or leave", function()
	local engine = boot(300)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	startShift(engine, { a, b })
	local register = tagged(engine, "Register")[1]
	standBy(a, register)
	standBy(b, register)
	trigger(engine, register, a)
	trigger(engine, register, b)
	engine:run(0.2)
	equal(gui(a, "Register").Enabled, true)
	equal(gui(b, "Register").Enabled, false)
	assert(gui(b, "Notices").List.Notice.Text:find("A is using the register"), "B is told why")

	root(a).CFrame = root(a).CFrame + roblox.Vector3.new(0, 0, 40)
	engine:run(0.5)
	equal(gui(a, "Register").Enabled, false, "walked away")
	trigger(engine, register, b)
	engine:run(0.2)
	equal(gui(b, "Register").Enabled, true)
	engine:kill(b)
	engine:run(0.5)
	equal(gui(b, "Register").Enabled, false, "died")
	standBy(a, register)
	trigger(engine, register, a)
	engine:run(0.2)
	press(engine, gui(a, "Register").Panel.Leave)
	equal(gui(a, "Register").Enabled, false, "stepped away")
	trigger(engine, register, a)
	engine:leave(a)
	engine:run(6)
	standBy(b, register)
	trigger(engine, register, b)
	engine:run(0.2)
	equal(gui(b, "Register").Enabled, true, "free again after A left the game")
	assertClean(engine)
end)

case("register: the right change is worked out on the server; mistakes cost a little", function()
	local engine = boot()
	local p = engine:join("A", 1)
	startShift(engine, { p })
	local notices = {}
	Bot.run(engine, { Bot.new(engine, p, { mistakes = 1 }) }, 600, function()
		for _, child in gui(p, "Notices").List:GetChildren() do
			if child:IsA("TextLabel") then
				notices[child.Text] = true
			end
		end
		return notices["Wrong change  (-3 reputation)"]
	end)
	assert(notices["Wrong change  (-3 reputation)"], "no mistake was made")
	assertClean(engine)
end)

case("patience: an ignored customer walks out once, puts items back and goes home", function()
	local engine = boot()
	startShift(engine, { engine:join("A", 1) })
	local customer = waitUntil(engine, 100, "someone in the queue", function()
		return inQueue(engine)
	end)
	local walkOutLines = {}
	for _, archetype in Customers do
		for _, text in archetype.Lines.WalkOut do
			walkOutLines[text] = true
		end
	end
	local function totalStock()
		local total = 0
		for _, shelf in tagged(engine, "Shelf") do
			total += shelf:GetAttribute("Stock")
		end
		return total
	end
	local stockBefore, reputationBefore = totalStock(), reputation(engine)
	waitUntil(engine, 120, "the walk-out", function()
		if walkOutLines[customer:GetAttribute("Speech") or ""] then
			return true
		end
		stockBefore, reputationBefore = totalStock(), reputation(engine)
		return false
	end)
	assert(totalStock() > stockBefore, "items are back on the shelves")
	equal(reputation(engine), reputationBefore + StationConfig.Reputation.WalkedOut)
	waitUntil(engine, 40, "them to go home", function()
		return customer.Parent == nil
	end)
	assertClean(engine)
end)

local function closeTo(a, b): boolean
	if typeof(a) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
	end
	return math.abs(a - b) < 0.01
end

case("look: the place starts at midnight's mood, and it changes through the night until dawn", function()
	local engine = boot(60)
	local lighting = engine.game:GetService("Lighting")
	local function matches(key, label)
		local targets = { Lighting = lighting, Atmosphere = lighting.Atmosphere, Grade = lighting.Grade }
		for group, target in targets do
			for property, value in key[group] do
				assert(
					closeTo(target[property], value),
					`{label}: {property} is {target[property]}, not {value}`
				)
			end
		end
	end
	equal(lighting.LightingStyle, roblox.Enum.LightingStyle.Realistic)
	matches(Mood[1], "as saved in the place")
	local player = engine:join("P", 1)
	matches(Mood[1], "in the lobby")
	startShift(engine, { player })
	engine:run(15)
	assert(lighting.Atmosphere.Density > Mood[1].Atmosphere.Density + 0.02, "fog thickens")
	waitUntil(engine, 60, "results", function()
		return state(engine) == "Results"
	end)
	engine:run(2)
	assert(lighting.OutdoorAmbient.R > Mood[1].Lighting.OutdoorAmbient.R * 2, "dawn is brighter")
	waitUntil(engine, 30, "the lobby", function()
		return state(engine) == "Lobby"
	end)
	engine:run(2)
	matches(Mood[1], "back in the lobby")
	assertClean(engine)
end)

case("look: faulty lights dip and recover together, and stay steady with reduced motion", function()
	local engine = boot()
	engine:join("P", 1)
	local parts = tagged(engine, "FlickerLight")
	local normal = {}
	for _, part in parts do
		local light = part:FindFirstChildOfClass("SpotLight") or part:FindFirstChildOfClass("PointLight")
		normal[part] = { light = light, brightness = light.Brightness, color = part.Color }
	end
	local function countDips(seconds: number): (number, { [any]: boolean })
		local dips, which = 0, {}
		for _ = 1, seconds / 0.1 do
			engine:run(0.1)
			for part, was in normal do
				local dimmed = was.light.Brightness < was.brightness * 0.5
				equal(dimmed, not closeTo(part.Color, was.color), "the tube and its light go together")
				if dimmed then
					dips += 1
					which[part] = true
				end
			end
		end
		return dips, which
	end
	local dips, which = countDips(240)
	assert(dips > 0)
	for part in normal do
		assert(which[part], `{part:GetFullName()} never flickered`)
	end
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(0.2)
	equal((countDips(120)), 0, "steady")
	for _, was in normal do
		assert(closeTo(was.light.Brightness, was.brightness), "left at full brightness")
	end
	assertClean(engine)
end)

case("register: only the operator, in range, can serve; being served pauses patience", function()
	local engine = boot()
	local a, b = engine:join("A", 1), engine:join("B", 2)
	startShift(engine, { a, b })
	local register = tagged(engine, "Register")[1]
	standBy(a, register)
	standBy(b, register)
	trigger(engine, register, a)
	waitUntil(engine, 200, "a customer with several items", function()
		return button(a, 2)
	end)
	local remotes = engine.game:GetService("ReplicatedStorage").Remotes
	local function scanned(): boolean
		return gui(a, "Register").Panel.Total.Text ~= "Total $0.00"
	end
	engine:asClient(b, function()
		remotes.RegisterScan:FireServer(1)
	end)
	equal(scanned(), false, "B is next to the register but not working it")

	-- A sends a scan from across the lot, before the server has noticed them leave.
	local spot = root(a).CFrame
	root(a).CFrame = spot + roblox.Vector3.new(0, 0, 40)
	engine:asClient(a, function()
		remotes.RegisterScan:FireServer(1)
	end)
	root(a).CFrame = spot
	engine:run(0.5)
	trigger(engine, register, a)
	engine:run(0.3)
	equal(scanned(), false, "too far away")

	local customer
	for _, model in walkers(engine) do
		local gap = (model.HumanoidRootPart.Position - register.Position).Magnitude
		customer = if model:GetAttribute("Patience") and gap < 6 then model else customer
	end
	press(engine, button(a, 1))
	equal(scanned(), true)
	local patience = customer:GetAttribute("Patience")
	engine:run(5)
	equal(customer:GetAttribute("Patience"), patience, "patience while being served")
	engine:run(12)
	assert(customer:GetAttribute("Patience") < patience, "patience drains again if you stop")
	assertClean(engine)
end)

case("stock: box, restock, capacity, and losing the box", function()
	local engine = boot(300)
	local p = engine:join("A", 1)
	startShift(engine, { p })
	local shelf, crate = tagged(engine, "Shelf")[1], tagged(engine, "SupplyCrate")[1]
	equal(shelf:GetAttribute("Stock"), StationConfig.ShelfStartStock)
	standBy(p, shelf)
	trigger(engine, shelf, p)
	engine:run(0.2)
	equal(shelf:GetAttribute("Stock"), StationConfig.ShelfStartStock, "nothing without a box")
	assert(gui(p, "Notices").List.Notice.Text:find("storage"), "told where to go")

	standBy(p, crate)
	trigger(engine, crate, p)
	engine:run(0.2)
	equal(p:GetAttribute("BoxCount"), StationConfig.BoxCapacity)
	assert(p.Character:FindFirstChild("StockBox"), "box is visible")
	assert(gui(p, "HUD").Clock.Box.Visible, "HUD shows the box")
	trigger(engine, crate, p)
	local boxesHeld = 0
	for _, child in p.Character:GetChildren() do
		boxesHeld += if child.Name == "StockBox" then 1 else 0
	end
	equal(boxesHeld, 1)

	standBy(p, shelf)
	trigger(engine, shelf, p)
	engine:run(0.2)
	equal(shelf:GetAttribute("Stock"), StationConfig.ShelfCapacity)
	equal(p:GetAttribute("BoxCount"), StationConfig.BoxCapacity - 1)
	equal(shelf.ProximityPrompt.Enabled, false, "full shelf needs nothing")
	trigger(engine, shelf, p)
	equal(p:GetAttribute("BoxCount"), StationConfig.BoxCapacity - 1, "a disabled prompt does nothing")

	engine:kill(p)
	engine:run(ShiftConfig.RespawnSeconds + 1)
	equal(p:GetAttribute("BoxCount"), nil, "respawning loses the box")
	assertClean(engine)
end)

case("fuel: both pumps at once, by two players, each paid once", function()
	local engine = boot(300)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	startShift(engine, { a, b })
	local pumps = tagged(engine, "FuelPump")
	local function phase(pump)
		return pump:GetAttribute("FuelPhase")
	end
	waitUntil(engine, 280, "both pumps wanted", function()
		return phase(pumps[1]) == "Waiting" and phase(pumps[2]) == "Waiting"
	end)
	local before = shared(engine):GetAttribute("Earnings")
	local price = 0
	for i, p in { a, b } do
		price += pumps[i]:GetAttribute("FuelGallons") * StationConfig.FuelPricePerGallon
		standBy(p, pumps[i])
		trigger(engine, pumps[i], p)
	end
	engine:run(1)
	for i, p in { a, b } do
		equal(phase(pumps[i]), "Fueling")
		assert(pumps[i].Counter.Text.Text:find("/ %d+ gal"), "counter is running")
		trigger(engine, pumps[i], p) -- pressing early does nothing
	end
	engine:run(StationConfig.FuelMaxGallons / StationConfig.FuelGallonsPerSecond + 0.5)
	for i, p in { a, b } do
		equal(phase(pumps[i]), "Payment")
		trigger(engine, pumps[i], p)
		trigger(engine, pumps[i], p)
	end
	engine:run(0.3)
	equal(shared(engine):GetAttribute("Earnings"), before + price)
	assertClean(engine)
end)

case("cars: drawn smoothly by the client and parked exactly at the pump", function()
	local engine = boot(300)
	startShift(engine, { engine:join("A", 1) })
	local car = waitUntil(engine, 200, "a car", function()
		return tagged(engine, "Vehicle")[1]
	end)
	engine:run(0.3)
	local previous = car.PrimaryPart.Position
	local moved = 0
	while not car:GetAttribute("SpeechSerial") do
		engine:run(0.1)
		local position = car.PrimaryPart.Position
		local step = (position - previous).Magnitude
		assert(step < 12, `jumped {step} studs`)
		moved += step
		previous = position
	end
	assert(moved > 200, `only drove {moved} studs`)
	equal(car.Chassis.CanCollide, true, "solid when parked")
	local lane = car:GetAttribute("Lane")
	local pump
	for _, part in tagged(engine, "FuelPump") do
		pump = if part:GetAttribute("PumpId") == lane then part else pump
	end
	assert((car.PrimaryPart.Position - pump.Position).Magnitude < 9, "next to its pump")
	assertClean(engine)
end)

case("customer bodies: a failed download is retried", function()
	math.randomseed(1)
	local engine = Engine.new(PLACE)
	engine.rigFailures = 2
	engine:startServer()
	local p = engine:join("A", 1)
	startShift(engine, { p })
	waitUntil(engine, 120, "a shopper", function()
		return walkers(engine)[1]
	end)
	equal(#engine.warnings, 2)
end)

case("hostile client: register, pumps and shelves refuse remote and out-of-range use", function()
	local engine = boot(300)
	local a = engine:join("A", 1)
	startShift(engine, { a })
	local remotes = engine.game:GetService("ReplicatedStorage").Remotes
	waitUntil(engine, 100, "someone in the queue", function()
		return inQueue(engine)
	end)
	engine:run(8)
	local earnings, rep = shared(engine):GetAttribute("Earnings"), reputation(engine)
	engine:asClient(a, function()
		for i = 1, 4 do
			remotes.RegisterScan:FireServer(i)
			remotes.RegisterPay:FireServer(i)
		end
		remotes.RegisterPay:FireServer(0 / 0)
		remotes.RegisterPay:FireServer("1")
		remotes.RegisterScan:FireServer({})
		remotes.RegisterClose:FireServer("extra")
	end)
	for _, tag in { "Register", "Shelf", "SupplyCrate", "FuelPump" } do
		for _, part in tagged(engine, tag) do
			trigger(engine, part, a)
		end
	end
	engine:run(0.5)
	equal(shared(engine):GetAttribute("Earnings"), earnings)
	equal(reputation(engine), rep)
	equal(a:GetAttribute("BoxCount"), nil)
	equal(gui(a, "Register").Enabled, false)
	assertClean(engine)
end)

case("a shift ending mid-everything leaves the station clean", function()
	local engine = boot(100)
	local a, b = engine:join("A", 1), engine:join("B", 2)
	startShift(engine, { a, b })
	local register, crate = tagged(engine, "Register")[1], tagged(engine, "SupplyCrate")[1]
	standBy(a, register)
	trigger(engine, register, a)
	standBy(b, crate)
	trigger(engine, crate, b)
	engine:run(0.3)
	equal(gui(a, "Register").Enabled, true)
	assert(b:GetAttribute("BoxCount"))
	engine:run(101)
	equal(state(engine), "Results")
	equal(gui(a, "Register").Enabled, false)
	equal(b:GetAttribute("BoxCount"), nil)
	equal(#tagged(engine, "Customer"), 0)
	for _, pump in tagged(engine, "FuelPump") do
		equal(pump:GetAttribute("FuelPhase"), nil)
	end
	assertClean(engine)
end)

Check.finish()
