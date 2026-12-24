--[[
	Plays the horror systems one at a time, through the Studio test menu and the real buttons and prompts.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/horror
	Almost nothing happens by itself here (TestCalm), so each case controls exactly what it tests.
]]
local roblox = require("@lune/roblox")
local AnomalyConfig = require("../src/shared/Config/AnomalyConfig")
local EntityConfig = require("../src/shared/Config/EntityConfig")
local EventConfig = require("../src/shared/Config/EventConfig")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local StationConfig = require("../src/shared/Config/StationConfig")
local Bot = require("./bot")
local Check = require("./check")
local Engine = require("./engine")
local case, equal, near = Check.case, Check.equal, Check.near

local CREW, ATTENDANT = EntityConfig.Crew, EntityConfig.Attendant
local v = roblox.Vector3.new

-- `night` picks one full random night. Without it, nothing happens by itself.
local function boot(names: { string }, length: number?, night: number?)
	math.randomseed(night or 99)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestShiftSeconds", length or 1080)
	engine.workspace:SetAttribute("TestCalm", night == nil)
	engine:startServer()
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	for _, player in players do
		engine.signal(player.PlayerGui:FindFirstChild("Lobby").Panel.Ready, "Activated"):fire()
	end
	engine:run(ShiftConfig.CountdownSeconds + 1)
	return engine, players
end
local function state(engine, name: string)
	return engine.game:GetService("ReplicatedStorage").GameState:GetAttribute(name)
end
local function tagged(engine, tag: string)
	return engine.game:GetService("CollectionService"):GetTagged(tag)
end
local function remote(engine, name: string)
	return engine.game:GetService("ReplicatedStorage").Remotes:FindFirstChild(name)
end
local function gui(player, name: string)
	return player.PlayerGui:FindFirstChild(name)
end
local function press(engine, button)
	engine.signal(button, "Activated"):fire()
	engine:run(0.2)
end
local function command(engine, player, text: string)
	press(engine, gui(player, "Debug").Panel:FindFirstChild(text))
end
local function send(engine, player, name: string, ...)
	local args = table.pack(...)
	engine:asClient(player, function()
		remote(engine, name):FireServer(table.unpack(args, 1, args.n))
	end)
end
local function root(player)
	return player.Character.HumanoidRootPart
end
local function place(player, x: number, z: number)
	root(player).CFrame = roblox.CFrame.new(x, 3.5, z)
end
local function trigger(engine, part, player)
	engine.signal(part.ProximityPrompt, "Triggered"):fire(nil, player)
	engine:run(0.2)
end
local function waitUntil(engine, seconds: number, what: string, check: () -> any): any
	local finish = engine.time + seconds
	while engine.time < finish do
		local result = check()
		if result then
			return result
		end
		engine:run(0.1)
		Bot.observe(engine)
	end
	error(`Waited {seconds}s for {what}`, 2)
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
local function assertClean(engine)
	assert(#engine.errors == 0, table.concat(engine.errors, "\n"))
	assert(#engine.warnings == 0, table.concat(engine.warnings, "\n"))
end
local function notices(player): string
	local texts = {}
	for _, label in gui(player, "Notices").List:GetChildren() do
		if label:IsA("TextLabel") then
			table.insert(texts, label.Text)
		end
	end
	return table.concat(texts, " | ")
end

local REGISTER_SPOT = { 26, 8 }
-- Makes the next customer an anomaly, and waits until it is at the counter with the player at the register.
local function customerAtCounter(engine, player, tell: string?)
	local known = {}
	for _, model in walkers(engine) do
		known[model] = true
	end
	if tell then
		command(engine, player, `Tell:{tell}`)
	end
	local model = waitUntil(engine, 90, "a customer", function()
		for _, other in walkers(engine) do
			if not known[other] then
				return other
			end
		end
		return nil
	end)
	place(player, table.unpack(REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], player)
	local register, decide = tagged(engine, "Register")[1], gui(player, "Register").Panel.Decide
	waitUntil(engine, 120, "them at the counter", function()
		if not decide.Visible then
			return false
		end
		local first, best = nil, math.huge
		for _, other in walkers(engine) do
			local distance = (other.HumanoidRootPart.Position - register.Position).Magnitude
			if distance < best then
				first, best = other, distance
			end
		end
		if first ~= model then
			press(engine, decide.Refuse) -- someone else is ahead of them
		end
		return first == model
	end)
	return model
end
local RULE = {}
for i, rule in AnomalyConfig.Rules do
	RULE[rule.Id] = i
end

---------------------------------------------------------------- tells and secrecy

for _, rule in AnomalyConfig.Rules do
	case(`tell: {rule.Id} can be seen in time, and reported from the register`, function()
		local engine, players = boot({ "Casey", "Robin" })
		local p, q = players[1], players[2]
		if rule.CameraOnly then
			place(q, 26, -18)
			trigger(engine, tagged(engine, "SecurityConsole")[1], q)
			equal(gui(q, "Cameras").Enabled, true)
		end
		local model = customerAtCounter(engine, p, rule.Id)
		waitUntil(engine, 15, "someone to notice", function()
			return engine.evidence and engine.evidence[model]
		end)
		equal(engine.evidence[model], rule.Id, "what it looked like")
		if rule.CameraOnly then
			-- Whoever is not watching the cameras is told nothing.
			press(engine, gui(q, "Cameras").Panel.Buttons.Close)
			assert(model.Head.Color ~= roblox.Color3.new(0, 0, 0), "normal again off camera")
		end
		local before = state(engine, "Reputation")
		press(engine, gui(p, "Register").Panel.Decide.Report)
		equal(gui(p, "Report").Enabled, true)
		press(engine, gui(p, "Report").Panel:FindFirstChild(`Rule{RULE[rule.Id]}`))
		equal(gui(p, "Report").Enabled, false)
		equal(state(engine, "Reputation"), before + StationConfig.Reputation.Reported)
		equal(model.HumanoidRootPart:FindFirstChild("ProximityPrompt"), nil, "cannot be reported twice")
		waitUntil(engine, 60, "it to leave", function()
			return model.Parent == nil
		end)
		assertClean(engine)
	end)
end

case("nothing on a customer's body says what they are", function()
	local engine, players = boot({ "Casey" })
	local function describe(model): string
		local facts = {}
		for name in engine._data[model].attributes do
			table.insert(facts, name)
		end
		for _, instance in model:GetDescendants() do
			table.insert(facts, instance.ClassName .. " " .. instance.Name)
			for name in engine._data[instance].attributes do
				table.insert(facts, `{instance.Name}.{name}`)
			end
			for tag in engine._data[instance].tags do
				table.insert(facts, `{instance.Name}#{tag}`)
			end
		end
		table.sort(facts)
		return table.concat(facts, ",")
	end
	local normal = describe(customerAtCounter(engine, players[1]))
	for _, rule in AnomalyConfig.Rules do
		press(engine, gui(players[1], "Register").Panel.Decide.Refuse)
		equal(describe(customerAtCounter(engine, players[1], rule.Id)), normal, rule.Id)
	end
	assertClean(engine)
end)

case("ordinary customers never look like an anomaly", function()
	local engine, players = boot({ "Casey" })
	local seen = {}
	Bot.run(engine, { Bot.new(engine, players[1]) }, 700, function()
		for _, model in walkers(engine) do
			seen[model] = true
		end
		return false
	end)
	local count = 0
	for model in seen do
		count += 1
		equal(engine.evidence[model], nil, "looked wrong")
		local slid = engine.slid[model] or 0
		assert(slid < 0.3, `slid {slid} studs without stepping, which is how an anomaly moves`)
	end
	assert(count >= 18, `only {count} customers`)
	assertClean(engine)
end)

---------------------------------------------------------------- verdicts

case("verdicts: wrong rule, refusing, and accusing a real person", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local R = StationConfig.Reputation
	local function reputationChange(action: () -> ()): number
		local before = state(engine, "Reputation")
		action()
		return state(engine, "Reputation") - before
	end
	local function report(number: number)
		press(engine, gui(p, "Register").Panel.Decide.Report)
		press(engine, gui(p, "Report").Panel:FindFirstChild(`Rule{number}`))
	end
	customerAtCounter(engine, p, "FacesAway")
	equal(
		reputationChange(function()
			report(RULE.NoSteps)
		end),
		R.WrongRule
	)
	customerAtCounter(engine, p, "NoSteps")
	equal(
		reputationChange(function()
			press(engine, gui(p, "Register").Panel.Decide.Refuse)
		end),
		R.Refused
	)
	local person = customerAtCounter(engine, p)
	equal(
		reputationChange(function()
			report(RULE.NoSteps)
		end),
		R.ReportedWrongly
	)
	assert(person:GetAttribute("Speech") ~= "...", "a person complains")
	person = customerAtCounter(engine, p)
	equal(
		reputationChange(function()
			press(engine, gui(p, "Register").Panel.Decide.Refuse)
		end),
		R.RefusedWrongly
	)
	assertClean(engine)
end)

case("a reported customer leaves everything: queue, basket, register and their place in line", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local function stock(): number
		local total = 0
		for _, shelf in tagged(engine, "Shelf") do
			total += shelf:GetAttribute("Stock")
		end
		return total
	end
	local full = stock()
	local model = customerAtCounter(engine, p, "FacesAway")
	-- Everyone still in the store has items in hand, so compare by how many this one holds.
	local before, held = stock(), 0
	for _, button in gui(p, "Register").Panel.Buttons:GetChildren() do
		held += if button:IsA("TextButton") then 1 else 0
	end
	assert(held > 0 and before < full)
	press(engine, gui(p, "Register").Panel.Decide.Refuse)
	assert(stock() >= before + held - 1, `{held} items: {before} on the shelves, then {stock()}`)
	equal(gui(p, "Register").Panel.Decide.Visible, false, "nobody at the counter")
	equal(model:GetAttribute("Patience"), nil)
	customerAtCounter(engine, p) -- the next one can still be served
	assertClean(engine)
end)

case("walking up to a customer works from anywhere, once, even if two players try", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	command(engine, p, "Tell:NoSteps")
	local model = waitUntil(engine, 60, "a customer in the store", function()
		local m = walkers(engine)[1]
		return m and m.HumanoidRootPart.Position.Z < 14 and m
	end)
	local part = model.HumanoidRootPart
	trigger(engine, part, p)
	equal(gui(p, "Report").Enabled, false, "too far away")
	for _, player in players do
		place(player, part.Position.X + 2, part.Position.Z)
		trigger(engine, part, player)
		equal(gui(player, "Report").Enabled, true)
	end
	local before = state(engine, "Reputation")
	press(engine, gui(p, "Report").Panel.Rule1)
	equal(state(engine, "Reputation"), before + StationConfig.Reputation.Reported)
	equal(gui(q, "Report").Enabled, false, "closed for the other player")
	send(engine, q, "ReportSubmit", 1)
	send(engine, p, "ReportSubmit", 1)
	equal(state(engine, "Reputation"), before + StationConfig.Reputation.Reported, "counted once")
	assertClean(engine)
end)

case("an anomaly that is served pays, is not announced, and shows up in the results", function()
	local engine, players = boot({ "Casey" }, 200)
	local p = players[1]
	customerAtCounter(engine, p, "KnowsName")
	local bot = Bot.new(engine, p, { judges = false, jobs = { register = true } })
	waitUntil(engine, 1, "a tick", function()
		return true
	end)
	local shown = ""
	Bot.run(engine, { bot }, 60, function()
		shown ..= notices(p)
		return state(engine, "Earnings") > 0
	end)
	assert(state(engine, "Earnings") > 0, "it paid")
	engine:run(1)
	shown ..= notices(p)
	assert(not shown:find("person"), `gave it away: {shown}`)
	waitUntil(engine, 200, "the results", function()
		return state(engine, "State") == "Results"
	end)
	engine:run(0.5)
	local text = {}
	for _, child in gui(p, "Results").Panel:GetChildren() do
		if child.Name == "Line" then
			table.insert(text, child.Text)
		end
	end
	local all = table.concat(text, "; ")
	assert(all:find("One knew your name (rule 3)", 1, true), all)
	assertClean(engine)
end)

---------------------------------------------------------------- cameras

case("cameras: each player has their own view, which ends whenever it should", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	local console = tagged(engine, "SecurityConsole")[1]
	local camera = engine.workspace.CurrentCamera
	local function watch(player)
		place(player, 26, -18)
		trigger(engine, console, player)
		equal(gui(player, "Cameras").Enabled, true)
	end
	place(p, 0, 0)
	trigger(engine, console, p)
	equal(gui(p, "Cameras").Enabled, false, "too far away")

	watch(p)
	equal(gui(q, "Cameras").Enabled, false, "only for the player at the desk")
	equal(camera.CameraType, roblox.Enum.CameraType.Scriptable)
	local panel = gui(p, "Cameras").Panel
	local labels = {}
	for i = 1, 5 do
		labels[i] = panel.Title.Text
		press(engine, panel.Buttons.Next)
	end
	equal(labels[1], "CAM 1  Store Floor")
	equal(labels[4], "CAM 4  Parking Lot")
	equal(labels[5], labels[1], "wraps around")
	press(engine, panel.Buttons.Previous)
	equal(panel.Title.Text, labels[1])
	press(engine, panel.Buttons.Previous)
	equal(panel.Title.Text, labels[4])

	press(engine, panel.Buttons.Close)
	equal(gui(p, "Cameras").Enabled, false)
	equal(camera.CameraType, roblox.Enum.CameraType.Custom, "normal camera again")
	equal(engine.game:GetService("ProximityPromptService").Enabled, true)

	watch(p)
	place(p, 0, 0)
	engine:run(0.6)
	equal(gui(p, "Cameras").Enabled, false, "walked away")
	watch(p)
	command(engine, q, "Down")
	watch(p)
	command(engine, p, "Down")
	engine:run(0.6)
	equal(gui(p, "Cameras").Enabled, false, "caught while watching")
	assertClean(engine)
end)

case("cameras: nonsense requests change nothing", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	send(engine, p, "CameraSwitch", 1)
	send(engine, p, "CameraClose")
	equal(gui(p, "Cameras").Enabled, false, "not at the desk")
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	for _, bad in { 0, 2, -5, 0.5, math.huge, 0 / 0, "1" } do
		send(engine, p, "CameraSwitch", bad)
		equal(gui(p, "Cameras").Panel.Title.Text, "CAM 1  Store Floor")
		engine:run(0.5)
	end
	assertClean(engine)
end)

---------------------------------------------------------------- events

-- Starts an event from the test menu. Checks that the warning comes first.
local function begin(engine, player, name: string, hasHappened: () -> any)
	command(engine, player, `Event:{name}`)
	local warning = EventConfig.Events[name].Warning
	assert(notices(player):find(warning.Text, 1, true), `{name}: no warning in "{notices(player)}"`)
	engine:run(warning.Seconds - 0.7)
	assert(not hasHappened(), `{name} happened before the warning was over`)
	return waitUntil(engine, 15, name, hasHappened)
end

case("event: blackout stops the register, pumps, cameras and lights until the generator is reset", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local generator = tagged(engine, "Generator")[1]
	equal(generator.ProximityPrompt.Enabled, false, "nothing to reset yet")
	customerAtCounter(engine, p)
	begin(engine, p, "Blackout", function()
		return not state(engine, "Power")
	end)
	engine:run(0.3)
	assert(gui(p, "Register").Panel.Title.Text:find("No power"), gui(p, "Register").Panel.Title.Text)
	send(engine, p, "RegisterScan", 1)
	equal(tagged(engine, "SecurityConsole")[1].ProximityPrompt.Enabled, false)
	for _, part in tagged(engine, "PowerLight") do
		for _, light in part:GetDescendants() do
			if light:IsA("Light") then
				equal(light.Enabled, false, part.Name)
			end
		end
	end
	equal(tagged(engine, "EmergencyLight")[1].PointLight.Enabled, true)
	equal(gui(p, "HUD").Clock.Alert.Text, "No power. Reset the generator")

	trigger(engine, generator, p)
	equal(state(engine, "Power"), false, "too far away")
	place(p, 8, -20)
	trigger(engine, generator, p)
	equal(state(engine, "Power"), true)
	engine:run(0.3)
	equal(tagged(engine, "EmergencyLight")[1].PointLight.Enabled, false)
	for _, part in tagged(engine, "PowerLight") do
		for _, light in part:GetDescendants() do
			if light:IsA("Light") then
				assert(light.Enabled and light.Brightness > 0.1, part.Name)
			end
		end
	end
	place(p, table.unpack(REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], p)
	equal(gui(p, "Register").Panel.Total.Text, "Total $0.00", "nothing was scanned in the dark")
	assertClean(engine)
end)

case("event: a pump cannot be used without power, and works again afterwards", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local pump = waitUntil(engine, 200, "a car", function()
		for _, part in tagged(engine, "FuelPump") do
			if part:GetAttribute("FuelPhase") == "Waiting" then
				return part
			end
		end
		return nil
	end)
	begin(engine, p, "Blackout", function()
		return not state(engine, "Power")
	end)
	equal(pump.ProximityPrompt.Enabled, false)
	place(p, 8, -20)
	trigger(engine, tagged(engine, "Generator")[1], p)
	equal(pump.ProximityPrompt.Enabled, true)
	assertClean(engine)
end)

case("event: camera interference, reset at the desk or over by itself", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local console = tagged(engine, "SecurityConsole")[1]
	place(p, 26, -18)
	trigger(engine, console, p)
	begin(engine, p, "CameraInterference", function()
		return state(engine, "CamerasDown")
	end)
	engine:run(0.3)
	equal(gui(p, "CameraScreen").NoSignal.Visible, true)
	press(engine, gui(p, "Cameras").Panel.Buttons.Close)
	equal(console.ProximityPrompt.ActionText, "Reset cameras")
	trigger(engine, console, p)
	equal(state(engine, "CamerasDown"), false)
	equal(gui(p, "Cameras").Enabled, false, "resetting does not start watching")
	engine:run(1)
	command(engine, p, "Event:CameraInterference")
	engine:run(10)
	equal(state(engine, "CamerasDown"), true)
	engine:run(60)
	equal(state(engine, "CamerasDown"), false, "passes")
	assertClean(engine)
end)

case("event: the rear exit opens; closing it is safe, ignoring it is not", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local door = tagged(engine, "RearDoor")[1]
	local function isOpen()
		return door.ProximityPrompt.ActionText == "Close"
	end
	begin(engine, p, "UnlockedDoor", isOpen)
	place(p, 3, -22)
	trigger(engine, door, p)
	engine:run(1)
	assert(notices(p):find("is closed"), notices(p))
	begin(engine, p, "UnlockedDoor", isOpen)
	engine:run(36)
	assert(notices(p):find("Something noticed"), notices(p))
	command(engine, p, "Event:UnlockedDoor")
	assert(notices(p):find("cannot start"), "it is already open")
	assertClean(engine)
end)

case("event: two shelves are emptied, and can be refilled", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local function empty()
		local found = {}
		for _, shelf in tagged(engine, "Shelf") do
			if shelf:GetAttribute("Stock") == 0 then
				table.insert(found, shelf)
			end
		end
		return #found > 0 and found
	end
	local shelves = begin(engine, p, "MissingStock", empty)
	equal(#shelves, 2)
	equal(shelves[1].ProximityPrompt.Enabled, true, "can be refilled")
	assert(notices(p):find("Gone from the shelves"), notices(p))
	assertClean(engine)
end)

case("event: the dark car. Fuelling it is a mistake; ignored, it leaves", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local function darkCar()
		for _, model in tagged(engine, "Vehicle") do
			local lights = 0
			for _, part in model:GetDescendants() do
				lights += if part:IsA("SpotLight") then 1 else 0
			end
			if lights == 0 then
				return model
			end
		end
		return nil
	end
	local function pumpOf(car)
		for _, pump in tagged(engine, "FuelPump") do
			if pump:GetAttribute("PumpId") == car:GetAttribute("Lane") then
				return pump
			end
		end
		error("no pump")
	end
	local car = begin(engine, p, "DarkCar", darkCar)
	local pump = pumpOf(car)
	waitUntil(engine, 20, "it to ask for fuel", function()
		return pump:GetAttribute("FuelPhase") == "Waiting"
	end)
	local reputation, earnings = state(engine, "Reputation"), state(engine, "Earnings")
	local told = ""
	waitUntil(engine, 60, "it to leave", function()
		told ..= notices(p)
		return car.Parent == nil
	end)
	assert(told:find("is leaving"), "told it is over")
	assert(state(engine, "Reputation") >= reputation - 8, "ignoring it costs nothing")

	car = begin(engine, p, "DarkCar", darkCar)
	pump = pumpOf(car)
	waitUntil(engine, 20, "it to ask for fuel", function()
		return pump:GetAttribute("FuelPhase") == "Waiting"
	end)
	place(p, pump.Position.X, pump.Position.Z - 5)
	trigger(engine, pump, p)
	engine:run(0.5)
	assert(notices(p):find("Nobody was in that car"), notices(p))
	equal(state(engine, "Earnings"), earnings, "it never pays")
	waitUntil(engine, 30, "it to leave", function()
		return car.Parent == nil
	end)
	assertClean(engine)
end)

case("every event is cleaned up when the shift ends in the middle of it", function()
	for name in EventConfig.Events do
		local engine, players = boot({ "Casey", "Robin" }, 40)
		local p = players[1]
		engine:run(18)
		command(engine, p, `Event:{name}`)
		waitUntil(engine, 60, "the results", function()
			return state(engine, "State") == "Results"
		end)
		engine:run(0.5)
		equal(state(engine, "Power"), true, name)
		equal(state(engine, "CamerasDown"), false, name)
		equal(state(engine, "Danger"), nil, name)
		equal(#tagged(engine, "Attendant"), 0, name)
		equal(#tagged(engine, "Vehicle"), 0, name)
		equal(#tagged(engine, "Customer"), 0, name)
		for _, player in players do
			equal(player:GetAttribute("Hunted"), nil)
			equal(player:GetAttribute("Downed"), nil)
			equal(root(player).Anchored, false)
		end
		assertClean(engine)
	end
end)

---------------------------------------------------------------- the Attendant

local function attendant(engine)
	return tagged(engine, "Attendant")[1]
end
-- Calls the Attendant with every player out of its sight in the storage room, and returns its body.
local function call(engine, player)
	return begin(engine, player, "Attendant", function()
		return attendant(engine)
	end)
end

case("the Attendant: watches, hunts, and leaves by itself if nobody is seen", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local spot = tagged(engine, "HidingSpot")[1]
	local body = call(engine, p)
	equal(state(engine, "Danger"), "Watching")
	local from = body.HumanoidRootPart.Position
	assert((from - root(p).Position).Magnitude >= 34, "appears far away")
	engine:run(ATTENDANT.WatchSeconds - 1)
	assert((body.HumanoidRootPart.Position - from).Magnitude < 1, "stands still at first")

	-- Hide. The view changes, nothing else can be used, and the prompt is taken.
	place(p, spot.Position.X + 2, spot.Position.Z + 2)
	local cameFrom = root(p).CFrame.Position
	trigger(engine, spot, p)
	equal(p:GetAttribute("Hiding"), spot:GetAttribute("Label"))
	equal(spot.ProximityPrompt.Enabled, false, "one person each")
	equal(engine.workspace.CurrentCamera.CameraType, roblox.Enum.CameraType.Scriptable)
	equal(engine.game:GetService("ProximityPromptService").Enabled, false)
	local moved, visited = 0, body.HumanoidRootPart.Position
	waitUntil(engine, 130, "it to leave", function()
		if attendant(engine) then
			local at = body.HumanoidRootPart.Position
			moved += (at - visited).Magnitude
			visited = at
			equal(p:GetAttribute("Hunted"), nil, "never seen while hiding")
		end
		return not attendant(engine)
	end)
	assert(moved > 150, `it only walked {moved} studs`)
	equal(state(engine, "Danger"), nil)
	press(engine, gui(p, "Hiding").Panel.Leave)
	equal(p:GetAttribute("Hiding"), nil)
	near((root(p).Position - cameFrom).Magnitude, 0, 0.1, "back where they were")
	equal(root(p).Anchored, false)
	equal(engine.workspace.CurrentCamera.CameraType, roblox.Enum.CameraType.Custom)
	assertClean(engine) -- getting stuck prints a warning, which fails this
end)

-- Puts a player in front of the Attendant, in the open, and waits until it notices.
local function getSeen(engine, player)
	waitUntil(engine, ATTENDANT.WatchSeconds + 3, "the hunt", function()
		return state(engine, "Danger") == "Hunting"
	end)
	local body = attendant(engine).HumanoidRootPart
	local spot = body.CFrame.Position + body.CFrame.LookVector * 20
	place(player, spot.X, spot.Z)
	waitUntil(engine, 3, "it to notice", function()
		return player:GetAttribute("Hunted")
	end)
end

case("the Attendant: warns, chases, catches; a teammate helps them up", function()
	local engine, players = boot({ "Casey", "Robin" })
	local p, q = players[1], players[2]
	place(q, -32, -12) -- in the storage room
	call(engine, p)
	getSeen(engine, p)
	local noticedAt, body = engine.time, attendant(engine)
	local stoodAt = body.HumanoidRootPart.Position
	equal(gui(p, "Danger").Enabled, true)
	assert(gui(p, "Danger").Panel.Title.Text:find("Run"))
	equal(gui(q, "Danger").Enabled, false)
	engine:run(ATTENDANT.NoticeSeconds - 0.3)
	assert((body.HumanoidRootPart.Position - stoodAt).Magnitude < 1.2, "stares before it moves")
	-- Standing next to a hiding place does not help once it has seen you.
	waitUntil(engine, 15, "the catch", function()
		return p:GetAttribute("Downed")
	end)
	assert(engine.time - noticedAt > ATTENDANT.NoticeSeconds, "warned first")
	equal(p:GetAttribute("Hunted"), nil)
	equal(root(p).Anchored, true)
	equal(state(engine, "State"), "Shift", "the shift goes on")
	assert(gui(p, "Danger").Panel.Title.Text:find("You are down"))
	engine:run(0.5)
	assert(root(p):FindFirstChild("DownMarker"), "teammates can find them")

	-- Down means down: nothing they send does anything.
	local register = tagged(engine, "Register")[1]
	root(p).CFrame = register.CFrame
	trigger(engine, register, p)
	equal(gui(p, "Register").Enabled, false)
	trigger(engine, root(p), p)
	assert(p:GetAttribute("Downed"), "cannot help themselves up")

	place(q, root(p).Position.X + 3, root(p).Position.Z)
	trigger(engine, root(p), q)
	equal(p:GetAttribute("Downed"), nil)
	equal(root(p).Anchored, false)
	engine:run(0.5)
	equal(root(p):FindFirstChild("DownMarker"), nil)
	equal(root(p):FindFirstChild("ProximityPrompt"), nil)
	assertClean(engine)
end)

case("the Attendant: hiding in front of it is refused, and running out of sight works", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	call(engine, p)
	getSeen(engine, p)
	local spot = tagged(engine, "HidingSpot")[1]
	local body = attendant(engine)
	-- Bring the chase to a hiding place, in plain view.
	body:PivotTo(roblox.CFrame.new(spot.Position + v(8, 0.5, 6)))
	place(p, spot.Position.X + 2, spot.Position.Z + 2)
	trigger(engine, spot, p)
	equal(p:GetAttribute("Hiding"), nil)
	assert(notices(p):find("It can see you"), notices(p))
	-- Far away behind walls, it gives up.
	place(p, 28, -40)
	engine:run(ATTENDANT.LoseSeconds + 0.5)
	equal(p:GetAttribute("Hunted"), nil, "lost them")
	assert(not p:GetAttribute("Downed"))
	assertClean(engine)
end)

case("caught alone: one second chance, then the shift is lost, once", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	place(p, 0, 0)
	command(engine, p, "Down")
	near(p:GetAttribute("Downed") - engine.workspace:GetServerTimeNow(), CREW.SoloWakeSeconds, 0.5)
	engine:run(CREW.SoloWakeSeconds + 0.5)
	equal(p:GetAttribute("Downed"), nil)
	assert(root(p).Position.Z < -8, "wakes in the backroom")
	command(engine, p, "Down")
	equal(p:GetAttribute("Downed"), nil, "a moment of safety first")
	engine:run(CREW.GraceSeconds)
	command(engine, p, "Down")
	engine:run(0.6)
	equal(state(engine, "State"), "Results")
	equal(gui(p, "Results").Panel.Title.Text, "Shift failed")
	equal(root(p).Anchored, false, "free again")
	engine:run(ShiftConfig.ResultsSeconds + 1)
	equal(state(engine, "State"), "Lobby")
	equal(state(engine, "ShiftNumber"), 1)
	assertClean(engine)
end)

case("being caught in any pose is harmless: they get up where they were, upright", function()
	for _, pose in { { 0, 0, 0 }, { 90, 0, 0 }, { -90, 40, 0 }, { 180, 0, 90 } } do
		local engine, players = boot({ "Casey", "Robin" })
		local p, q = players[1], players[2]
		local at = v(0, 3.5, 0)
		root(p).CFrame = roblox.CFrame.new(at)
			* roblox.CFrame.Angles(math.rad(pose[1]), math.rad(pose[2]), math.rad(pose[3]))
		command(engine, p, "Down")
		assert(p:GetAttribute("Downed"))
		assert(math.abs(root(p).CFrame.LookVector.Y) > 0.99, "lies flat")
		place(q, 2, 0)
		trigger(engine, root(p), q)
		equal(p:GetAttribute("Downed"), nil)
		near((root(p).Position - at).Magnitude, 0, 0.01, "same place")
		near(root(p).CFrame.UpVector.Y, 1, 0.001, "upright")
		assertClean(engine)
	end
end)

case("everyone down loses; one still up does not; leaving players do not count", function()
	local engine, players = boot({ "Casey", "Robin", "Sam" })
	command(engine, players[1], "Down")
	command(engine, players[2], "Down")
	engine:run(1)
	equal(state(engine, "State"), "Shift")
	-- Resetting the character is no way out.
	engine:kill(players[1])
	engine:run(ShiftConfig.RespawnSeconds + 1)
	assert(players[1]:GetAttribute("Downed"), "still down after a reset")
	equal(root(players[1]).Anchored, true)
	engine:run(CREW.WakeSeconds)
	for i = 1, 2 do
		equal(players[i]:GetAttribute("Downed"), nil, "woke by themselves")
	end
	engine:run(CREW.GraceSeconds)
	command(engine, players[1], "Down")
	command(engine, players[2], "Down")
	engine:leave(players[3])
	engine:run(0.6)
	equal(state(engine, "State"), "Results", "the last one standing left")
	assertClean(engine)
end)

case("hiding: get out by jumping, leave the game, or let the shift end", function()
	local engine, players = boot({ "Casey", "Robin" }, 60)
	local p, q = players[1], players[2]
	local spot = tagged(engine, "HidingSpot")[1]
	local function hide(player)
		place(player, spot.Position.X + 2, spot.Position.Z + 2)
		trigger(engine, spot, player)
		assert(player:GetAttribute("Hiding"), "hidden")
	end
	hide(p)
	engine.signal(engine.game:GetService("UserInputService"), "JumpRequest"):fire()
	engine:run(0.3)
	equal(p:GetAttribute("Hiding"), nil)
	hide(q)
	engine:leave(q)
	equal(spot.ProximityPrompt.Enabled, true, "free again")
	hide(p)
	waitUntil(engine, 60, "the results", function()
		return state(engine, "State") == "Results"
	end)
	engine:run(0.3)
	equal(p:GetAttribute("Hiding"), nil)
	equal(root(p).Anchored, false)
	equal(engine.workspace.CurrentCamera.CameraType, roblox.Enum.CameraType.Custom)
	assertClean(engine)
end)

---------------------------------------------------------------- the rest

case("the handbook opens from its button and from the counter, and lists every rule", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local book = gui(p, "Handbook")
	equal(book.Panel.Visible, false)
	press(engine, book.Open)
	equal(book.Panel.Visible, true)
	local text = {}
	for _, label in book.Panel.Pages:GetChildren() do
		if label:IsA("TextLabel") then
			table.insert(text, label.Text)
		end
	end
	local all = table.concat(text, "\n")
	for i, rule in AnomalyConfig.Rules do
		assert(all:find(`{i}. {rule.Title}`, 1, true), `rule {i} is missing`)
	end
	press(engine, book.Panel.Close)
	equal(book.Panel.Visible, false)
	place(p, 19, 3)
	trigger(engine, tagged(engine, "Handbook")[1], p)
	equal(book.Panel.Visible, true)
	assertClean(engine)
end)

case("every screen fits a 667x375 phone, with buttons big enough to tap", function()
	local engine, players = boot({ "Casey", "Robin", "Sam", "Alex" }, 400)
	local p = players[1]
	local SCALE = 0.75 -- the smallest the UI gets (UI/Responsive)
	local WIDTH, HEIGHT = 667 / SCALE, 375 / SCALE
	-- Adds up a panel the way its list layout does.
	local function heightOf(panel): number
		local total, count = 24, 0
		for _, child in panel:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				total += child.Size.Y.Offset
				count += 1
			end
		end
		return total + 6 * math.max(0, count - 1)
	end
	local function check(name: string, spare: number?)
		local panel = gui(p, name).Panel
		assert(panel.Visible and gui(p, name).Enabled, `{name} is not showing`)
		local height = heightOf(panel)
		assert(height + (spare or 16) <= HEIGHT, `{name} is {height} high, of {HEIGHT}`)
		assert(panel.Size.X.Offset + 16 <= WIDTH, `{name} is too wide`)
		for _, button in panel:GetDescendants() do
			if button:IsA("TextButton") and button.Parent:IsA("Frame") then
				local offset = if button.Size.Y.Offset > 0
					then button.Size.Y.Offset
					else button.Parent.Size.Y.Offset
				assert(offset * SCALE >= 44, `{name}.{button.Name} is too small to tap`)
			end
		end
	end
	-- The register while the clock shows everything it can.
	customerAtCounter(engine, p, "NoSteps")
	p:SetAttribute("BoxCount", 3)
	command(engine, p, "Event:Blackout")
	local tallest = 0
	for _ = 1, 40 do
		engine:run(0.2)
		tallest = math.max(tallest, heightOf(gui(p, "Register").Panel))
	end
	local clock = heightOf(gui(p, "HUD").Clock)
	assert(gui(p, "HUD").Clock.Alert.Visible)
	print(`        (register {tallest} + clock {clock} of {HEIGHT})`)
	assert(tallest + clock + 16 <= HEIGHT, "the register reaches the clock")
	check("Register", clock + 16)
	place(p, 8, -20)
	trigger(engine, tagged(engine, "Generator")[1], p)

	place(p, table.unpack(REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], p)
	waitUntil(engine, 60, "someone at the counter", function()
		return gui(p, "Register").Panel.Decide.Visible
	end)
	press(engine, gui(p, "Register").Panel.Decide.Report)
	check("Report")
	press(engine, gui(p, "Report").Panel.Cancel)
	press(engine, gui(p, "Handbook").Open)
	check("Handbook")
	press(engine, gui(p, "Handbook").Panel.Close)
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	check("Cameras")
	press(engine, gui(p, "Cameras").Panel.Buttons.Close)
	local spot = tagged(engine, "HidingSpot")[1]
	place(p, spot.Position.X + 2, spot.Position.Z + 2)
	trigger(engine, spot, p)
	check("Hiding")
	press(engine, gui(p, "Hiding").Panel.Leave)
	command(engine, p, "Down")
	check("Danger")
	-- The longest possible results.
	engine:asClient(p, function() end)
	remote(engine, "ShiftResults"):FireAllClients({
		outcome = "Failed",
		endedHour = 5.5,
		shiftNumber = 3,
		reason = "The station lost its reputation",
		crew = {
			{ name = "A", hours = 1 },
			{ name = "B", hours = 1 },
			{ name = "C", hours = 1 },
			{ name = "D", hours = 1 },
		},
		station = { grade = "F", served = 10, walkedOut = 9, reputation = 0, earnings = 1000 },
		anomalies = { met = 9, stopped = 2, mistakes = { "one", "two" } },
	})
	engine:run(0.3)
	check("Results")
	print(`        (results {heightOf(gui(p, "Results").Panel)} of {HEIGHT})`)
end)

case("a crew that reports nothing and ignores every event never does well", function()
	for night = 1, 2 do
		local engine, players = boot({ "Casey" }, nil, night)
		Bot.run(engine, { Bot.new(engine, players[1], { judges = false, careful = false }) }, 1100, function()
			return state(engine, "State") == "Results"
		end)
		engine:run(0.5)
		local grade = nil
		for _, line in gui(players[1], "Results").Panel:GetChildren() do
			grade = grade or (line:IsA("TextLabel") and line.Text:match("^Grade (%S+)"))
		end
		assert(grade and grade ~= "S" and grade ~= "A", `grade {grade}`)
		print(`        (grade {grade})`)
		assertClean(engine)
	end
end)

case("reports cannot be faked", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	customerAtCounter(engine, p, "NoSteps")
	press(engine, gui(p, "Register").Panel.Leave)
	local before = state(engine, "Reputation")
	send(engine, p, "ReportSubmit", 1)
	send(engine, p, "RegisterRefuse")
	send(engine, p, "RegisterReport")
	equal(gui(p, "Report").Enabled, false, "not at the register")
	trigger(engine, tagged(engine, "Register")[1], p)
	for _, bad in { 0, -1, 99, 1.5, 0 / 0, "1", true } do
		press(engine, gui(p, "Register").Panel.Decide.Report)
		send(engine, p, "ReportSubmit", bad)
		engine:run(1)
	end
	equal(state(engine, "Reputation"), before)
	assertClean(engine)
end)

case("the test menu does nothing in the live game", function()
	local engine = Engine.new("build/LastStop.rbxl")
	engine:startServer()
	local p = engine:join("Casey", 1)
	engine.signal(gui(p, "Lobby").Panel.Ready, "Activated"):fire()
	engine:run(ShiftConfig.CountdownSeconds + 1)
	equal(gui(p, "Debug"), nil)
	send(engine, p, "DebugRun", "Down")
	send(engine, p, "DebugRun", "Event:Blackout")
	engine:run(8)
	equal(p:GetAttribute("Downed"), nil)
	equal(state(engine, "Power"), true)
	assertClean(engine)
end)

Check.finish()
