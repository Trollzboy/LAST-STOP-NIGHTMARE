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
local Engine = require("./engine")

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

-- The smallest phone, in UI units. The UI is drawn at 0.75 there (UI/Responsive).
local SCALE = 0.75
local PHONE = { width = 667 / SCALE, height = 375 / SCALE }

-- Adds up a panel the way its list layout does.
local function heightOf(panel): number
	local total, count = 24, 0
	for _, child in panel:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			local tallest = child.Size.Y.Offset
			if child.Name == "Columns" then
				for _, side in child:GetChildren() do
					tallest = math.max(tallest, heightOf(side) - 24)
				end
			elseif child.Name == "Players" then
				tallest = 0
				for _, row in child:GetChildren() do
					tallest += if row:IsA("GuiObject") then row.Size.Y.Offset else 0
				end
			end
			total += tallest
			count += 1
		end
	end
	return total + 6 * math.max(0, count - 1)
end

-- A panel that is showing must fit the smallest phone, with its buttons in one row and big enough to tap.
local function assertFitsPhone(player, name: string, spare: number?)
	local panel = gui(player, name).Panel
	assert(panel.Visible and gui(player, name).Enabled, `{name} is not showing`)
	local height = heightOf(panel)
	assert(height + (spare or 16) <= PHONE.height, `{name} is {height} high, of {PHONE.height}`)
	assert(panel.Size.X.Offset + 16 <= PHONE.width, `{name} is too wide`)
	for _, grid in panel:GetDescendants() do
		if grid:IsA("UIGridLayout") and grid.CellSize.Y.Scale == 1 then
			local count = #grid.Parent:GetChildren() - 1
			local space = panel.Size.X.Offset - 32
			local cell = grid.CellSize.X.Scale * space + grid.CellSize.X.Offset
			local used = count * cell + (count - 1) * grid.CellPadding.X.Offset
			assert(used <= space + 0.01, `{name}: {count} buttons need {used} of {space}, so one wraps`)
		end
	end
	for _, button in panel:GetDescendants() do
		if button:IsA("TextButton") and button.Parent:IsA("Frame") then
			local offset = if button.Size.Y.Offset > 0
				then button.Size.Y.Offset
				else button.Parent.Size.Y.Offset
			assert(offset * SCALE >= 44, `{name}.{button.Name} is too small to tap`)
		end
	end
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
	PHONE = PHONE,
	heightOf = heightOf,
	assertFitsPhone = assertFitsPhone,
	REGISTER_SPOT = REGISTER_SPOT,
}
