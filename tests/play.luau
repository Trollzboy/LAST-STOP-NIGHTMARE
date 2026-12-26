--[[
	Helpers for tests that play a shift through the real buttons and prompts, one thing at a time.
	Used by tests/horror and tests/team.
]]
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local NightConfig = require("../src/shared/Config/NightConfig")
local ProgressConfig = require("../src/shared/Config/ProgressConfig")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Bot = require("./bot")
local Checks = require("./uichecks")
local Engine = require("./engine")
local Layout = require("./layout")

local v = roblox.Vector3.new
local ENDLESS = #NightConfig -- the night that has everything

-- Puts progress in the cloud, as an earlier visit would have left it.
local function given(cloud, userId: number, changes)
	local profile = {
		version = 2,
		coins = 0,
		xp = 0,
		upgrades = {},
		achievements = {},
		stats = {},
		story = {},
		pages = {},
	}
	for name, value in changes do
		(profile :: any)[name] = value
	end
	local json = serde.encode("json", { profile = profile })
	local save = ProgressConfig.Save
	cloud.values[`{save.Store}/Player_{userId}`] = json
	cloud.values[`{save.StudioStore}/Player_{userId}`] = json
	return cloud
end

-- The first players to come have finished the story, so the live game offers them the endless night.
local function giveEveryNight(cloud)
	for userId = 1, 8 do
		given(cloud, userId, { story = { Unlocked = ENDLESS } })
	end
	return cloud
end

local function gui(player, name: string)
	return player.PlayerGui:FindFirstChild(name)
end
-- The first thing with this name on this screen.
local function item(player, screen: string, name: string)
	for _, found in gui(player, screen):GetDescendants() do
		if found.Name == name then
			return found
		end
	end
	error(`{screen} has no {name}`, 2)
end
-- How many objects there are. An icon counts as one: how many parts it has depends on what it shows. The car on
-- the far highway does not count: it comes and goes on its own. Nor do the squares the rain falls from, which are
-- kept for later; tests/weather.luau knows how many there can be. Nor does the breath in front of a player's mouth,
-- which is made once, when they first stand in the cold.
local function countObjects(engine): number
	local count = 0
	local function walk(object)
		if object.Name == "HighwayCar" or object.Name == "RainTile" or object.Name == "SplashTile" then
			return
		elseif object.Name == "Mouth" and object.ClassName == "Attachment" then
			return
		end
		count += 1
		if object:GetAttribute("Icon") == nil then
			for _, child in object:GetChildren() do
				walk(child)
			end
		end
	end
	walk(engine.game)
	return count
end
local function isShowing(object): boolean
	while object.ClassName ~= "ScreenGui" and object.ClassName ~= "BillboardGui" do
		if not object.Visible then
			return false
		end
		object = object.Parent
	end
	return object.Enabled
end

-- `night` picks one full random night. Without it, nothing happens by itself. The crew plays the endless night;
-- `prepare` can change that with the TestNight attribute.
-- `prepare` changes the place before the server starts, as work in Studio would.
local function boot(names: { string }, length: number?, night: number?, prepare: ((any) -> ())?)
	math.randomseed(night or 99)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestShiftSeconds", length or 1080)
	engine.workspace:SetAttribute("TestCalm", night == nil)
	engine.workspace:SetAttribute("TestNight", ENDLESS)
	if prepare then
		prepare(engine)
	end
	engine:startServer()
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	for _, player in players do
		engine.signal(item(player, "Lobby", "Ready"), "Activated"):fire()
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
local function press(engine, button)
	if not (isShowing(button) and button.Interactable) then
		error(`{button:GetFullName()} cannot be pressed now`, 2)
	end
	engine.signal(button, "Activated"):fire()
	engine:run(0.2)
end
local function command(engine, player, text: string)
	-- Works while the menu is closed.
	engine.signal(item(player, "Debug", text), "Activated"):fire()
	engine:run(0.2)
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

--[[
	Lays out everything on the screen of the smallest phone and checks it by the rules of uichecks: nothing cut
	off, covered, off the screen, too faint, or too small to read or tap. tests/ui does the same for every screen
	on every device; this is for states that only this test reaches.
]]
local function assertFitsPhone(engine, player, name: string)
	assert(gui(player, name).Enabled, `{name} is not showing`)
	local camera, device = engine.workspace.CurrentCamera, Layout.Devices.SmallPhone
	local input = engine.game:GetService("UserInputService")
	local size, used = camera.ViewportSize, input.PreferredInput
	camera.ViewportSize = roblox.Vector2.new(device.width, device.height)
	input.PreferredInput = Layout.input(device) -- fingers
	engine:run(0.1)
	local debugMenu = gui(player, "Debug")
	if debugMenu then
		debugMenu.Enabled = false -- only in Studio
	end
	local faults = Checks.run((Layout.screens(player.PlayerGui, device)), device, Checks.around(engine))
	if debugMenu then
		debugMenu.Enabled = true
	end
	camera.ViewportSize, input.PreferredInput = size, used
	engine:run(0.1)
	for i, fault in faults do
		faults[i] = `{fault.kind}  {fault.where}: {fault.detail}`
	end
	assert(#faults == 0, `{name}: {table.concat(faults, "\n")}`)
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
	local register, decide = tagged(engine, "Register")[1], item(player, "Register", "Decide")
	waitUntil(engine, 120, "them at the counter", function()
		if not isShowing(decide) then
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
return {
	boot = boot,
	given = given,
	giveEveryNight = giveEveryNight,
	ENDLESS = ENDLESS,
	state = state,
	tagged = tagged,
	remote = remote,
	gui = gui,
	press = press,
	command = command,
	send = send,
	root = root,
	place = place,
	trigger = trigger,
	waitUntil = waitUntil,
	walkers = walkers,
	assertClean = assertClean,
	notices = notices,
	customerAtCounter = customerAtCounter,
	countObjects = countObjects,
	item = item,
	isShowing = isShowing,
	assertFitsPhone = assertFitsPhone,
	REGISTER_SPOT = REGISTER_SPOT,
}
