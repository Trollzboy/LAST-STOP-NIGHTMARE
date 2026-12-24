--[[
	Helpers for tests that play a shift through the real buttons and prompts, one thing at a time.
	Used by tests/horror and tests/team.
]]
local roblox = require("@lune/roblox")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Bot = require("./bot")
local Engine = require("./engine")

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
return {
	boot = boot,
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
	REGISTER_SPOT = REGISTER_SPOT,
}
