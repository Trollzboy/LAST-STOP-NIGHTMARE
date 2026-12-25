--[[
	Four players who do not know what they are doing: they press any button they see, use anything in the world,
	run about, open windows in the middle of everything, turn their phones, leave and come back, all over a slow
	connection. Nothing may break, get stuck or stay behind. The numbers pick what happens, so a failure repeats.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/monkey
	     EVENINGS="20 26" lune run tests/monkey     other ones
]]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Check = require("./check")
local Engine = require("./engine")
local Hear = require("./hear")
local Layout = require("./layout")
local Play = require("./play")
local equal, isShowing, tagged, state = Check.equal, Play.isShowing, Play.tagged, Play.state

local SECONDS = 420
local STEP = 0.35
local NAMES = { "Casey", "Robin", "Sam", "Alex" }
local DEVICES = { "SmallPhone", "Phone", "Tablet", "Laptop", "Desktop", "SmallAndroid", "Window", "Console" }
local KEYS = { "H", "C", "Q", "O", "E", "Return" }
for _, key in { "LeftShift", "LeftControl", "F", "Tab", "One", "Three", "ButtonL3", "ButtonB", "DPadUp" } do
	table.insert(KEYS, key)
end
-- What players without Studio do not have.
local NOT_THEIRS = { Debug = true }

local function evening(seed: number)
	local random = {}
	do -- its own numbers, so that the game's do not change what the players do
		local value = seed * 7919 + 17
		function random.next(): number
			value = value * 16807 % 2147483647 -- stays exact in a double, unlike larger factors
			return value / 2147483647
		end
		function random.pick(list)
			return list[math.floor(random.next() * #list) + 1]
		end
	end
	math.randomseed(seed)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.workspace:SetAttribute("TestNight", seed % 8)
	engine.workspace:SetAttribute("TestShiftSeconds", 200)
	engine.studio = true
	Hear.import(engine)
	engine:startServer()
	local input = engine.game:GetService("UserInputService")
	local prompts = engine.game:GetService("ProximityPromptService")
	local before = engine._signals
	local here, away, did = {}, { 1, 2, 3, 4 }, { buttons = 0, things = 0, keys = 0, left = 0, shifts = 0 }
	local pressed, used = {}, {}

	local function join()
		local id = table.remove(away, 1)
		table.insert(here, engine:join(NAMES[id], id))
	end
	local function leave(index: number)
		local player = table.remove(here, index)
		table.insert(away, player.UserId)
		engine:leave(player)
		did.left += 1
	end
	-- What this player can press now: on the screen, switched on, and not under a window.
	local function buttonsOf(player): { any }
		local screens, top = {}, -math.huge
		for _, screen in player.PlayerGui:GetChildren() do
			if screen.ClassName == "ScreenGui" and screen.Enabled and not NOT_THEIRS[screen.Name] then
				table.insert(screens, screen)
				local dimmer = screen:FindFirstChild("Dimmer")
				if dimmer and dimmer.Visible then
					top = math.max(top, screen.DisplayOrder)
				end
			end
		end
		local found = {}
		for _, screen in screens do
			if screen.DisplayOrder >= top then
				for _, object in screen:GetDescendants() do
					if object.ClassName == "TextButton" and object.Interactable and isShowing(object) then
						table.insert(found, object)
					end
				end
			end
		end
		return found
	end
	local function act(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local roll = random.next()
		if roll < 0.45 then
			local list = buttonsOf(player)
			if #list > 0 then
				local button = random.pick(list)
				pressed[button.Name] = true
				engine.signal(button, "Activated"):fire()
				if random.next() < 0.3 then -- twice at once
					engine.signal(button, "Activated"):fire()
				end
				did.buttons += 1
			end
		elseif roll < 0.75 and root and not root.Anchored then
			local list = {}
			for _, object in engine.workspace:GetDescendants() do
				if object.ClassName == "ProximityPrompt" and object.Enabled then
					table.insert(list, object)
				end
			end
			if #list > 0 then
				local prompt = random.pick(list)
				local at = prompt.Parent.CFrame.Position
				root.CFrame = roblox.CFrame.new(at.X + 2, root.CFrame.Position.Y, at.Z + 2)
				used[prompt:GetAttribute("Kind") or "?"] = true
				engine.signal(prompts, "PromptShown"):fire(function(owner)
					return owner == player
				end, prompt, roblox.Enum.ProximityPromptInputType.Touch)
				if prompt.HoldDuration > 0 then
					engine.signal(prompt, "PromptButtonHoldBegan"):fire(nil, player)
					engine:run(if random.next() < 0.3 then 0.1 else prompt.HoldDuration)
					if prompt.Parent then
						engine.signal(prompt, "PromptButtonHoldEnded"):fire(nil, player)
					end
				end
				-- Roblox has the last word on the distance, as in the game itself.
				if prompt.Parent and prompt.Enabled and random.next() < 0.85 then
					engine.signal(prompt, "Triggered"):fire(nil, player)
				end
				engine:run(0)
				if prompt.Parent and random.next() < 0.7 then
					engine.signal(prompt, "PromptHidden"):fire()
				end
				did.things += 1
			end
		elseif roll < 0.85 then
			local key = roblox.Enum.KeyCode[random.pick(KEYS)]
			-- Some keys are let go again, others stay down.
			engine
				.signal(input, if random.next() < 0.75 then "InputBegan" else "InputEnded")
				:fire(function(owner)
					return owner == player
				end, { KeyCode = key }, random.next() < 0.1)
			did.keys += 1
		elseif roll < 0.95 and root and not root.Anchored then
			root.CFrame =
				roblox.CFrame.new(-40 + random.next() * 80, root.CFrame.Position.Y, -30 + random.next() * 90)
		elseif roll < 0.97 then
			local device = Layout.Devices[random.pick(DEVICES)]
			engine.insets = Layout.insets(device)
			input.PreferredInput = Layout.input(device)
			engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(device.width, device.height)
		elseif roll < 0.98 then
			engine.lag = random.next() * 0.4
		elseif roll < 0.988 and #here > 1 then
			leave(table.find(here, player))
		elseif #away > 0 and roll > 0.992 then
			join()
		end
	end

	for _ = 1, 4 do
		join()
	end
	local seen, last = {}, nil
	local finish = engine.time + SECONDS
	while engine.time < finish do
		-- In the lobby they are calmer, or the next shift would never start.
		local isLobby = state(engine, "State") == "Lobby" or state(engine, "State") == "Intermission"
		for _, player in table.clone(here) do
			if player.Parent and (not isLobby or random.next() < 0.12) then
				act(player)
			end
		end
		engine:run(STEP)
		local now = state(engine, "State")
		seen[now] = (seen[now] or 0) + 1
		did.shifts += if now == "Shift" and last ~= "Shift" then 1 else 0
		last = now
		-- Someone has to start the next one.
		if now == "Lobby" and random.next() < 0.15 then
			for _, player in here do
				local ready = player.PlayerGui.Lobby:FindFirstChild("Ready", true)
				if not player:GetAttribute("Ready") and isShowing(ready) then
					engine.signal(ready, "Activated"):fire()
				end
			end
		end
	end

	-- Everybody stops. What is open can be closed, and then the game is as it was.
	engine.lag = 0
	for _, player in here do
		for _ = 1, 6 do
			for _, button in buttonsOf(player) do
				if button.Name == "Close" or button.Name == "Leave" or button.Name == "Play" then
					engine.signal(button, "Activated"):fire()
				end
			end
			engine:run(0.6)
		end
		for _, screen in player.PlayerGui:GetChildren() do
			local dimmer = screen:FindFirstChild("Dimmer")
			assert(not (dimmer and screen.Enabled and dimmer.Visible), `{screen.Name} cannot be closed`)
		end
	end
	engine:run(ShiftConfig.ResultsSeconds + 200 + 30)
	Play.waitUntil(engine, 400, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	engine:run(5)
	for _, player in here do
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		equal(root.Anchored, false, "free to move")
		equal(player:GetAttribute("Downed"), nil)
		equal(player:GetAttribute("Hiding"), nil)
		equal(player:GetAttribute("BoxCount"), nil)
		equal(player.PlayerGui.Lobby.Enabled, true, "the lobby is there")
	end
	while #here > 0 do
		leave(1)
	end
	engine:run(20)
	equal(state(engine, "State"), "Lobby")
	for _, tag in { "Customer", "Vehicle", "Attendant" } do
		equal(#tagged(engine, tag), 0, `{tag} left over`)
	end
	equal(engine._signals, before, "connections left behind")
	equal(#engine.warnings, 0, table.concat(engine.warnings, "\n"))
	assert(did.shifts > 0, "they never got to work")
	local kinds, names = 0, 0
	for _ in used do
		kinds += 1
	end
	for _ in pressed do
		names += 1
	end
	print(
		`        ({did.buttons} presses of {names} buttons, {did.things} uses of {kinds} kinds of things, `
			.. `{did.keys} keys, {did.left} left, {did.shifts} shifts)`
	)
end

local from, to = (process.env.EVENINGS or "1 4"):match("^(%d+) (%d+)$")
for seed = tonumber(from), tonumber(to) do
	Check.case(`an evening of doing everything wrong ({seed})`, function()
		evening(seed)
	end)
end
Check.finish()
