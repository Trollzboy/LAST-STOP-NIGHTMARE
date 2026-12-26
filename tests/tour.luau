--[[
	Plays the real game to every screen a player can see, and calls `visit(name, engine, player)` at each.
	Used by tests/ui, and by tools/ui to draw pictures. The texts are the longest ones that can really happen.
	  only   names of the screens to visit. All of them without it
]]
local roblox = require("@lune/roblox")
local PageConfig = require("../src/shared/Config/PageConfig")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Engine = require("./engine")
local Play = require("./play")

local gui, press, tagged, trigger, place = Play.gui, Play.press, Play.tagged, Play.trigger, Play.place
local NAMES = { "Casey", "Robin", "NightOwl_1989", "ALongDisplayNameX20c" } -- 20 letters is the longest there is

local REST = { -- every screen after the title
	"Lobby",
	"Upgrades",
	"Record",
	"Pages",
	"Jobs",
	"Page",
	"Countdown",
	"NightCard",
	"NightTitle",
	"Crew",
	"Hud",
	"Handbook",
	"Options",
	"CallOuts",
	"RegisterEmpty",
	"Decide",
	"Register",
	"Report",
	"Payment",
	"Cameras",
	"Hiding",
	"Alerts",
	"Danger",
	"Down",
	"Results",
	"Ending",
}

local Tour = {}

local function find(root, name: string)
	for _, item in root:GetDescendants() do
		if item.Name == name then
			return item
		end
	end
	error(`{root:GetFullName()} has no {name}`, 2)
end
Tour.find = find

local function progress(level: number)
	local pages = {}
	for i = 1, 9 do
		pages[PageConfig[i].Id] = 1
	end
	return {
		coins = 415,
		xp = 1234 * level,
		upgrades = { Storage = 1, Lighting = 2, Cameras = 1 },
		achievements = { FirstNight = 1, Perfect = 1, Regular = 1 },
		stats = { Nights = 12, PerfectNights = 2, UntouchedNights = 1 },
		story = { Unlocked = 6, Met1 = 10, Let1 = 2 },
		pages = pages,
	}
end

local function newEngine(size)
	math.randomseed(12)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestCalm", true)
	engine.workspace:SetAttribute("TestShiftSeconds", 0)
	if size then
		engine.workspace.CurrentCamera.ViewportSize = size
	end
	return engine
end

-- What the server sends at the end of a night, with as much in it as there can be.
local function longResults(player)
	local function worker(i: number, title: string)
		return { key = i, name = NAMES[i], hours = 6, pay = 127, title = title }
	end
	local crew = {
		worker(1, "Sharpest eye: 11 right calls"),
		worker(2, "Lifesaver: helped 3 up"),
		worker(3, "Face of the store: served 24"),
		worker(4, "Pump captain: refueled 13"),
	}
	crew[1].key = player.UserId;
	(crew[1] :: any).bonus = 12
	(crew[1] :: any).earned = {
		coins = 127,
		bonus = 75,
		xp = 640,
		level = 6,
		isNewLevel = true,
		unlocked = 7,
		achievements = { "By the book", "Spotless", "Nobody fooled you", "Regular" },
	}
	return {
		outcome = "Survived",
		endedHour = 6,
		night = 6,
		crew = crew,
		team = {
			done = 2,
			goals = {
				{ text = "Put 24 items on shelves", state = "Done" },
				{ text = "End with a reputation of 80", state = "Done" },
				{ text = "Lose no more than 2 customers", state = "Failed" },
			},
		},
		station = {
			grade = "A",
			isHeld = true,
			served = 24,
			walkedOut = 3,
			reputation = 92,
			earnings = 41875,
		},
		anomalies = {
			met = 9,
			stopped = 7,
			served = 2,
			mistakes = {
				"One made no footsteps (rule 1)",
				"One was not Mr. Briggs. It answered at once (rule 5)",
			},
		},
		regulars = { hurt = { "Elena" }, taken = { "Mr. Briggs" } },
	}
end

-- Roblox shows these prompts to a player, for the device they use, until the function it returns is called.
local function showPrompts(engine, player, prompts: { any }): () -> ()
	local input = engine.game:GetService("UserInputService")
	local service = engine.game:GetService("ProximityPromptService")
	local types = roblox.Enum.ProximityPromptInputType
	local function hide()
		for _, prompt in prompts do
			engine.signal(prompt, "PromptHidden"):fire()
		end
	end
	local function again()
		hide()
		local name = tostring(input.PreferredInput):match("%w+$")
		local inputType = if name == "Touch"
			then types.Touch
			elseif name == "Gamepad" then types.Gamepad
			else types.Keyboard
		for _, prompt in prompts do
			engine.signal(service, "PromptShown"):fire(function(owner)
				return owner == player
			end, prompt, inputType)
		end
	end
	local connection = input:GetPropertyChangedSignal("PreferredInput"):Connect(again)
	again()
	return function()
		connection:Disconnect()
		hide()
	end
end

-- The two a customer has: to serve and to report.
local function customerPrompts(engine): { any }
	local found = {}
	for _, object in engine.workspace:GetDescendants() do
		if object:IsA("ProximityPrompt") and object:GetAttribute("Kind") == "Customer" then
			return { tagged(engine, "Register")[1].ProximityPrompt, object }
		end
	end
	return found
end

function Tour.run(visit: (string, any, any) -> (), only: { string }?, size: any?)
	local function wants(name: string): boolean
		return only == nil or table.find(only, name) ~= nil
	end
	local function wantsAny(names: { string }): boolean
		for _, name in names do
			if wants(name) then
				return true
			end
		end
		return false
	end
	-- During a shift, with as many messages at the side as there can be, and long ones.
	local function show(name: string, engine, player)
		if not wants(name) then
			return
		end
		if Play.state(engine, "State") == "Shift" and name ~= "Hud" then
			local notice = Play.remote(engine, "Notice")
			notice:FireClient(player, "You hear a lock turn at the rear exit.", "Warning")
			notice:FireClient(player, "ALongDisplayN… got the power back on", "Good")
			notice:FireClient(player, "Take a box from the storage room first", "Bad")
			engine:run(0.4)
		end
		visit(name, engine, player)
	end

	-- From joining to the lobby. The loading screen waits for pictures, so that there is time to look at it.
	if wantsAny({ "Loading", "Title", "TitleWindow" }) then
		local first = newEngine(size)
		first.workspace:SetAttribute("SkipTitle", false)
		local content = first.game:GetService("ContentProvider")
		content.RequestQueueSize = 9
		Play.given(first.cloud, 1, progress(6))
		first:startServer()
		first:join(NAMES[2], 2)
		first:join(NAMES[3], 3)
		local new = first:join(NAMES[1], 1)
		first:run(0.5)
		if wants("Loading") then
			visit("Loading", first, new)
		end
		content.RequestQueueSize = 0
		first:run(4)
		if wants("Title") then
			visit("Title", first, new)
		end
		if wants("TitleWindow") then
			press(first, find(gui(new, "TitleScreen"), "Record"))
			first:run(0.5)
			visit("TitleWindow", first, new)
		end
	end

	-- The lobby and the screens that open from it, for a crew that has come far.
	local engine = newEngine(size)
	for i = 1, 4 do
		Play.given(engine.cloud, i, progress(i))
	end
	engine:startServer()
	local players = {}
	for i, name in NAMES do
		players[i] = engine:join(name, i)
	end
	if not wantsAny(REST) then
		return
	end
	local p = players[1]
	engine:run(1)
	press(engine, find(gui(players[2], "Lobby"), "Ready"))
	press(engine, find(gui(players[4], "Lobby"), "Ready"))
	engine:run(8)
	show("Lobby", engine, p)
	for _, name in { "Upgrades", "Record", "Pages" } do
		if wants(name) then
			press(engine, find(gui(p, "Lobby"), name))
			engine:run(0.5)
			visit(name, engine, p)
			press(engine, find(gui(p, name), "Close"))
			engine:run(0.5)
		end
	end
	if wants("Jobs") then
		press(engine, find(gui(p, "Lobby"), "Job"))
		engine:run(0.5)
		visit("Jobs", engine, p)
		press(engine, find(gui(p, "Jobs"), "Close"))
		engine:run(0.5)
	end
	if wants("Page") then
		Play.remote(engine, "PageOpen"):FireClient(p, "ShiftNotes")
		engine:run(0.5)
		visit("Page", engine, p)
		press(engine, find(gui(p, "Page"), "Close"))
		engine:run(0.5)
	end
	press(engine, find(gui(p, "Lobby"), "Ready"))
	press(engine, find(gui(players[3], "Lobby"), "Ready"))
	show("Countdown", engine, p)
	if
		not wantsAny({
			"NightCard",
			"NightTitle",
			"Handbook",
			"Options",
			"CallOuts",
			"Hiding",
			"Alerts",
			"Danger",
			"Down",
			"Crew",
			"Results",
			"Ending",
		})
	then
		if
			not wantsAny({
				"Hud",
				"Register",
				"Decide",
				"Report",
				"Payment",
				"Cameras",
				"CamerasDown",
				"TwoPrompts",
			})
		then
			return
		end
	end
	engine:run(ShiftConfig.CountdownSeconds + 0.8)
	if wants("NightCard") then
		visit("NightCard", engine, p) -- on the closed curtain
	end
	engine:run(2.2)
	show("NightTitle", engine, p)
	engine:run(4.5)

	-- The shift.
	show("Crew", engine, p)
	engine:run(9)
	p:SetAttribute("BoxCount", 12)
	place(p, 4, 6)
	Play.send(engine, players[3], "CallOut", 1)
	engine:run(0.4)
	local hidePrompts = showPrompts(engine, p, { tagged(engine, "Shelf")[1].ProximityPrompt })
	show("Hud", engine, p)
	hidePrompts()
	p:SetAttribute("BoxCount", nil)
	if wants("Handbook") then
		press(engine, find(gui(p, "Dock"), "Handbook"))
		engine:run(0.5)
		show("Handbook", engine, p)
		press(engine, find(gui(p, "Handbook"), "Close"))
		engine:run(0.5)
	end
	if wants("Options") then
		press(engine, find(gui(p, "Dock"), "Options"))
		engine:run(0.5)
		show("Options", engine, p)
		press(engine, find(gui(p, "Options"), "Close"))
		engine:run(0.5)
	end
	if wants("CallOuts") then
		press(engine, find(gui(p, "Dock"), "CallOuts"))
		engine:run(0.5)
		show("CallOuts", engine, p)
		press(engine, find(gui(p, "Dock"), "CallOuts"))
		engine:run(0.5)
	end
	if wantsAny({ "Register", "Decide", "Report", "TwoPrompts" }) then
		place(p, table.unpack(Play.REGISTER_SPOT))
		trigger(engine, tagged(engine, "Register")[1], p)
		engine:run(0.5)
		show("RegisterEmpty", engine, p)
		Play.command(engine, p, "Tell:NoSteps")
		Play.waitUntil(engine, 200, "someone at the counter", function()
			return find(gui(p, "Register"), "Decide").Visible
		end)
		-- Everything the clock can show at the same time.
		p:SetAttribute("BoxCount", 12)
		Play.command(engine, p, "Event:Blackout")
		engine:run(0.6)
		hidePrompts = showPrompts(engine, p, customerPrompts(engine))
		show("Decide", engine, p)
		show("Register", engine, p)
		press(engine, find(gui(p, "Register"), "Report"))
		engine:run(0.5)
		show("Report", engine, p)
		press(engine, find(gui(p, "Report"), "Close"))
		press(engine, find(gui(p, "Register"), "Leave"))
		engine:run(0.3)
		show("TwoPrompts", engine, p)
		hidePrompts()
		p:SetAttribute("BoxCount", nil)
		engine:run(5)
		place(p, 8, -20)
		trigger(engine, tagged(engine, "Generator")[1], p)
	end
	if wants("Payment") then
		-- Change to give, with one amount tried for nothing.
		Play.remote(engine, "RegisterView"):FireClient(p, {
			waiting = 4,
			power = true,
			phase = "Payment",
			method = "Cash",
			total = 2725,
			tendered = 10000,
			options = { 7275, 7175, 8275 },
			wrong = { 2 },
			items = {},
		})
		engine:run(0.5)
		show("Payment", engine, p)
		Play.remote(engine, "RegisterView"):FireClient(p, nil)
		engine:run(0.3)
	end
	if wantsAny({ "Cameras", "CamerasDown" }) then
		place(p, 26, -18)
		trigger(engine, tagged(engine, "SecurityConsole")[1], p)
		engine:run(0.5)
		press(engine, find(gui(p, "Cameras"), "Next"))
		engine:run(0.5)
		show("Cameras", engine, p)
		press(engine, find(gui(p, "Cameras"), "Close"))
		engine:run(0.5)
	end
	if wants("Hiding") then
		local spot = tagged(engine, "HidingSpot")[1]
		place(p, spot.Position.X + 2, spot.Position.Z + 2)
		trigger(engine, spot, p)
		engine:run(0.5)
		show("Hiding", engine, p)
		press(engine, find(gui(p, "Hiding"), "Leave"))
	end
	if wants("Alerts") then
		-- As much wrong at once as there can be, with a box in the arms.
		local shared = engine.game:GetService("ReplicatedStorage").GameState
		local door = tagged(engine, "RearDoor")[1]
		shared:SetAttribute("Power", false)
		shared:SetAttribute("CamerasDown", true)
		shared:SetAttribute("Danger", "Hunting")
		door:SetAttribute("IsOpen", true)
		p:SetAttribute("BoxCount", 5)
		engine:run(0.5)
		show("Alerts", engine, p)
		shared:SetAttribute("Power", true)
		shared:SetAttribute("CamerasDown", false)
		shared:SetAttribute("Danger", nil)
		door:SetAttribute("IsOpen", false)
		p:SetAttribute("BoxCount", nil)
		engine:run(0.5)
	end
	if wants("Danger") then
		p:SetAttribute("Hunted", true)
		engine:run(0.5)
		show("Danger", engine, p)
		p:SetAttribute("Hunted", nil)
		engine:run(0.5)
	end
	if wants("Down") then
		place(p, 0, 0)
		Play.command(engine, p, "Down")
		engine:run(0.7)
		show("Down", engine, p)
	end
	if wants("Results") then
		p:SetAttribute("Downed", nil)
		engine:run(0.5)
		Play.remote(engine, "ShiftResults"):FireClient(p, longResults(p))
		engine:run(1.5)
		visit("Results", engine, p)
	end

	if wants("Ending") then
		-- The real last night, up to the real ending.
		engine = newEngine(size)
		Play.given(engine.cloud, 1, { story = { Unlocked = 7 }, pages = progress(1).pages })
		engine:startServer()
		p = engine:join(NAMES[1], 1)
		engine:run(1)
		press(engine, find(gui(p, "Lobby"), "Ready"))
		engine:run(ShiftConfig.CountdownSeconds + 20)
		Play.command(engine, p, "Dawn")
		Play.waitUntil(engine, 300, "the ending", function()
			return gui(p, "Ending").Enabled
		end)
		engine:run(14)
		visit("Ending", engine, p)
	end
end

-- The longest thing a customer can say.
local function longestSpeech(engine): string
	local longest = ""
	local function walk(value: any, isSpeech: boolean)
		if type(value) == "table" then
			for key, item in value do
				walk(item, isSpeech or key == "Lines" or key == "KnowingLines" or key == "Story")
			end
		elseif isSpeech and type(value) == "string" then
			local text = value:gsub("{product}", "Iced Coffee"):gsub("{name}", "ALongDisplayN…")
			longest = if #text > #longest then text else longest
		end
	end
	local configs = engine.game:GetService("ReplicatedStorage").Shared.Config
	walk(engine:require(configs.Customers), false)
	walk(engine:require(configs.AnomalyConfig), false)
	walk(engine:require(configs.StoryConfig).Finale, true)
	return longest
end

--[[
	What hangs in the world: `visit(name, board)` for each thing over a customer, a pump, a player, and for
	every button at something that can be used, with a key, a gamepad and a finger.
]]
function Tour.world(visit: (string, any) -> ())
	local engine = newEngine()
	engine:startServer()
	local p = engine:join(NAMES[1], 1)
	local other = engine:join(NAMES[4], 4)
	engine:run(1)
	press(engine, find(gui(p, "Lobby"), "Ready"))
	press(engine, find(gui(other, "Lobby"), "Ready"))
	engine:run(ShiftConfig.CountdownSeconds + 20)

	local customer
	Play.waitUntil(engine, 200, "a customer in the store", function()
		customer = tagged(engine, "Customer")[1]
		return customer ~= nil and find(engine.workspace, "Bubble") ~= nil
	end)
	customer:SetAttribute("Speech", longestSpeech(engine))
	customer:SetAttribute("SpeechSerial", 99)
	for name, patience in { Bubble = 1, BubbleTired = 0.5, BubbleAngry = 0.2 } do
		customer:SetAttribute("Patience", patience)
		engine:run(0.1)
		visit(name, find(customer, "Bubble"))
	end
	local pump = tagged(engine, "FuelPump")[1]
	pump:SetAttribute("FuelGallons", 12)
	for _, phase in { "Waiting", "Fueling", "Payment" } do
		pump:SetAttribute("FuelStartedAt", engine.time + 1.7e9 - 4)
		pump:SetAttribute("FuelDuration", 8)
		pump:SetAttribute("FuelPhase", phase)
		engine:run(0.2)
		visit(`Pump{phase}`, find(pump, "Counter"))
	end
	Play.send(engine, other, "CallOut", 1)
	engine:run(0.3)
	visit("CallMarker", find(other.Character, "CallMarker"))
	Play.command(engine, other, "Down")
	engine:run(0.5)
	visit("DownMarker", find(other.Character, "DownMarker"))

	-- What someone with a box sees: a sign at the shelves, and prompts that say how many fit.
	Play.command(engine, p, "Event:Blackout")
	engine:run(5)
	place(p, -30, 40)
	engine:run(0.5)
	visit("GuideMark", find(tagged(engine, "Generator")[1], "GuideMark"))
	p:SetAttribute("BoxCount", 24)
	engine:run(0.3)
	visit("ShelfSign", find(tagged(engine, "Shelf")[1], "Room"))
	local inputs = roblox.Enum.ProximityPromptInputType
	for _, tag in { "Shelf", "SupplyCrate" } do
		for box, count in { None = false, Full = 12, Some = 11 } do
			p:SetAttribute("BoxCount", count or nil)
			local prompt = tagged(engine, tag)[1].ProximityPrompt
			engine
				.signal(engine.game:GetService("ProximityPromptService"), "PromptShown")
				:fire(nil, prompt, inputs.Touch)
			engine:run(0.2)
			visit(`Prompt{tag}{box}`, gui(p, "Prompts"):FindFirstChild("Prompt"))
			engine.signal(prompt, "PromptHidden"):fire()
			engine:run(0.1)
		end
	end
	p:SetAttribute("BoxCount", nil)
	local prompts = engine.game:GetService("ProximityPromptService")
	for _, prompt in engine.workspace:GetDescendants() do
		-- A customer may have left since the list was made.
		if prompt.ClassName == "ProximityPrompt" and prompt.Enabled and prompt.Parent then
			for name, inputType in
				{ Keyboard = inputs.Keyboard, Gamepad = inputs.Gamepad, Touch = inputs.Touch }
			do
				engine.signal(prompts, "PromptShown"):fire(nil, prompt, inputType)
				engine:run(0.3)
				visit(`Prompt{name}:{prompt.ActionText}`, gui(p, "Prompts"):FindFirstChild("Prompt"))
				engine.signal(prompt, "PromptHidden"):fire()
				engine:run(0.1)
				assert(not gui(p, "Prompts"):FindFirstChild("Prompt"), "a prompt stayed on the screen")
			end
		end
	end
end

return Tour
