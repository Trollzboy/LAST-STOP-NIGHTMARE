--[[
	Tests the interface itself: every screen on every device, everything that hangs in the world, and how
	windows, buttons, keys and prompts behave.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/ui
	See layout.luau for what a laid-out screen can and cannot prove. tools/ui draws the same screens.
]]
local roblox = require("@lune/roblox")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Check = require("./check")
local Checks = require("./uichecks")
local Engine = require("./engine")
local Layout = require("./layout")
local Play = require("./play")
local Tour = require("./tour")
local case, equal, near = Check.case, Check.equal, Check.near
local gui, item, press, isShowing = Play.gui, Play.item, Play.press, Play.isShowing

local SCREENS = 30 -- that the tour visits
local ROUNDING = 0.5 -- pixels of extra text size that must still fit, because Roblox may draw a little wider

local function client(engine): any
	return engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
end
local function theme(engine): any
	return engine:require(client(engine).UI.Theme)
end
local function keyDown(engine, name: string, isUsed: boolean?)
	local input = {
		KeyCode = roblox.Enum.KeyCode[name],
		UserInputType = roblox.Enum.UserInputType.Keyboard,
		UserInputState = roblox.Enum.UserInputState.Begin,
	}
	engine.signal(engine.game:GetService("UserInputService"), "InputBegan"):fire(nil, input, isUsed == true)
	engine:run(0.3)
end
-- One player in the lobby, who has finished the story.
local function lobby(prepare: ((any) -> ())?)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.workspace:SetAttribute("TestCalm", true)
	Play.giveEveryNight(engine.cloud)
	if prepare then
		prepare(engine)
	end
	engine:startServer()
	local player = engine:join("Casey", 1)
	engine:run(1)
	return engine, player
end

---------------------------------------------------------------- every screen

for name, device in Layout.Devices do
	case(
		`{name}, {device.width}x{device.height}: every screen fits, can be read and can be tapped`,
		function()
			local seen, problems, smallest = 0, {}, math.huge
			Tour.run(function(screen, engine, player)
				engine.insets = Layout.insets(device)
				engine.game:GetService("UserInputService").PreferredInput = Layout.input(device)
				engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(device.width, device.height)
				engine:run(0.05)
				gui(player, "Debug").Enabled = false -- only in Studio
				for _, growth in { 0, ROUNDING } do
					local screens = Layout.screens(player.PlayerGui, device, growth)
					local faults, stats = Checks.run(screens, device, Checks.around(engine))
					for _, fault in faults do
						table.insert(problems, `{screen}: {fault.kind}  {fault.where}: {fault.detail}`)
					end
					if growth == 0 then
						smallest = math.min(smallest, stats.minText)
					end
				end
				equal(#engine.errors, 0, "script errors")
				seen += 1
			end)
			assert(#problems == 0, table.concat(problems, "\n"))
			equal(seen, SCREENS, "screens")
			print(string.format("        (%d screens, smallest text %.1f px)", seen, smallest))
		end
	)
end

case("everything uses the design system: its fonts, its text sizes and its buttons", function()
	-- Nothing to see: a dimmer, the touch area of a prompt, and what lets the mouse go.
	local own = { Shade = true, Press = true, Release = true }
	local fonts: { [string]: boolean } = {}
	Tour.run(function(screen, engine, player)
		if next(fonts) == nil then
			for _, value in theme(engine) do
				if typeof(value) == "Font" then
					fonts[tostring(value)] = true
				end
			end
		end
		for _, object in player.PlayerGui:GetDescendants() do
			if object:IsA("TextLabel") or object:IsA("TextButton") then
				local where = `{screen}: {object:GetFullName()}`
				if object.Text ~= "" then
					assert(fonts[tostring(object.FontFace)], `{where} has a font of its own`)
				end
				if object:IsA("TextButton") and not own[object.Name] then
					assert(object:GetAttribute("Kind"), `{where} is not one of Create.button`)
				end
			end
			-- Roblox may draw a turned part outside a list that scrolls.
			if object:IsA("ScrollingFrame") then
				for _, part in object:GetDescendants() do
					assert(
						not part:IsA("GuiObject") or part.Rotation == 0,
						`{screen}: {part:GetFullName()} is turned`
					)
				end
			end
		end
	end)
	assert(next(fonts), "no fonts found")
end)

case("in the world: speech, pumps, markers and prompts fit, with a key, a gamepad and a finger", function()
	local seen, problems = 0, {}
	Tour.world(function(name, board)
		seen += 1
		local laidOut = Layout.board(board)
		local size = { width = laidOut.area.w, height = laidOut.area.h, top = 0, cluster = 0 }
		for _, fault in Checks.run({ laidOut }, size) do
			table.insert(problems, `{name}: {fault.kind}  {fault.where}: {fault.detail}`)
		end
	end)
	assert(#problems == 0, table.concat(problems, "\n"))
	assert(seen > 30, `only {seen} things`)
end)

---------------------------------------------------------------- buttons and motion

case("a button shows when it is pointed at, pressed and switched off", function()
	local engine, p = lobby()
	local button, GuiState = item(p, "Lobby", "Upgrades"), roblox.Enum.GuiState
	local colors, seen = {}, {}
	for _, state in { GuiState.Idle, GuiState.Hover, GuiState.Press } do
		button.GuiState = state
		engine:run(0.3)
		table.insert(colors, button.BackgroundColor3)
	end
	button.GuiState = GuiState.Idle
	button.Interactable = false
	engine:run(0.3)
	table.insert(colors, button.BackgroundColor3)
	equal(button.TextColor3, theme(engine).Muted, "switched off")
	for _, color in colors do
		assert(not seen[tostring(color)], "two states look the same")
		seen[tostring(color)] = true
	end
	button.Interactable = true
	engine:run(0.3)
	equal(button.BackgroundColor3, colors[1])
	equal(button.TextColor3, theme(engine).Text)
	Play.assertClean(engine)
end)

case("windows slide in, unless the player asked Roblox for less motion", function()
	for _, isReduced in { false, true } do
		local engine, p = lobby(function(engine)
			engine.game:GetService("GuiService").ReducedMotionEnabled = isReduced
		end)
		local panel = gui(p, "Upgrades").Panel
		local home = panel.Position
		engine.signal(item(p, "Lobby", "Upgrades"), "Activated"):fire()
		engine:run(0.02)
		equal(gui(p, "Upgrades").Enabled, true)
		equal(panel.Position == home, isReduced, "in its place at once")
		equal(gui(p, "UpgradesShade").Shade.BackgroundTransparency < 1, isReduced, "dimmed at once")
		engine:run(0.5)
		equal(panel.Position, home)
		equal(gui(p, "UpgradesShade").Shade.BackgroundTransparency < 1, true)
		Play.assertClean(engine)
	end
end)

---------------------------------------------------------------- windows

case("windows: one at a time, closed by the button, beside it, B on a gamepad, or danger", function()
	local engine, p = lobby()
	local function open()
		press(engine, item(p, "Lobby", "Upgrades"))
		equal(gui(p, "Upgrades").Enabled, true)
		equal(gui(p, "UpgradesShade").Enabled, true)
	end
	local ways = {
		["the button"] = function()
			press(engine, item(p, "Upgrades", "Close"))
		end,
		["a tap beside it"] = function()
			press(engine, gui(p, "UpgradesShade").Shade)
		end,
		["B on a gamepad"] = function()
			keyDown(engine, "ButtonB")
		end,
		["being hunted"] = function()
			p:SetAttribute("Hunted", true)
			engine:run(0.1)
			p:SetAttribute("Hunted", nil)
		end,
		["another window"] = function()
			keyDown(engine, "H")
			equal(gui(p, "Handbook").Enabled, true)
			press(engine, item(p, "Handbook", "Close"))
		end,
	}
	for name, close in ways do
		open()
		close()
		equal(gui(p, "Upgrades").Enabled, false, name)
		equal(gui(p, "UpgradesShade").Enabled, false, `{name}: the dimmer`)
	end
	-- A page opens in front of the list it was picked from, and closing it leads back there.
	press(engine, item(p, "Lobby", "Pages"))
	Play.remote(engine, "PageOpen"):FireClient(p, "ShiftNotes")
	engine:run(0.3)
	equal(gui(p, "Pages").Enabled, true)
	equal(gui(p, "Page").Enabled, true)
	assert(gui(p, "Page").DisplayOrder > gui(p, "Pages").DisplayOrder)
	keyDown(engine, "ButtonB")
	equal(gui(p, "Page").Enabled, false)
	equal(gui(p, "Pages").Enabled, true)
	Play.assertClean(engine)
end)

case("windows are cut to the room there is, also when a phone is turned or resized", function()
	local engine, p = lobby()
	press(engine, item(p, "Dock", "Handbook"))
	local panel = gui(p, "Handbook").Panel
	local tall = panel.Size.Y.Offset
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(667, 375)
	engine:run(0.1)
	local room = (375 - 58) / 0.75
	assert(panel.Size.Y.Offset < tall and panel.Size.Y.Offset <= room, `{panel.Size.Y.Offset} of {room}`)
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 720)
	engine:run(0.1)
	equal(panel.Size.Y.Offset, tall)
	Play.assertClean(engine)
end)

case("the question about the rule can be closed in any way, and then asked again", function()
	local engine, players = Play.boot({ "Casey" })
	local p = players[1]
	Play.customerAtCounter(engine, p, "FacesAway")
	local before = Play.state(engine, "Reputation")
	for _, button in { gui(p, "ReportShade").Shade, item(p, "Report", "Close") } do
		press(engine, item(p, "Register", "Report"))
		equal(gui(p, "Report").Enabled, true)
		press(engine, button)
		equal(gui(p, "Report").Enabled, false)
		-- The server knows that the question is closed: an answer that comes now counts for nothing.
		Play.send(engine, p, "ReportSubmit", 2)
		engine:run(0.5)
	end
	equal(Play.state(engine, "Reputation"), before, "never mind costs nothing")
	press(engine, item(p, "Register", "Report"))
	press(engine, item(p, "Report", "Rule2"))
	equal(gui(p, "Report").Enabled, false)
	assert(Play.state(engine, "Reputation") > before, "and the right answer still counts")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- keys, prompts and messages

case("keys: H, C, Q and O do what their buttons do, but not while typing", function()
	local engine, players = Play.boot({ "Casey", "Robin" })
	local p = players[1]
	engine:run(10)
	local function isOpen(name: string): boolean
		return if name == "Crew" then gui(p, "Crew").Panel.Visible else gui(p, name).Enabled
	end
	for key, name in { H = "Handbook", C = "Crew", Q = "CallOuts", O = "Options" } do
		local before = isOpen(name)
		keyDown(engine, key, true)
		equal(isOpen(name), before, `{key} while typing`)
		keyDown(engine, key)
		equal(isOpen(name), not before, key)
		keyDown(engine, key)
		equal(isOpen(name), before, `{key} again`)
	end
	-- The key is only shown to those who have one.
	local input = engine.game:GetService("UserInputService")
	equal(item(p, "Dock", "Handbook").Key.Visible, true)
	input.PreferredInput = roblox.Enum.PreferredInput.Touch
	engine:run(0.1)
	equal(item(p, "Dock", "Handbook").Key.Visible, false)
	-- Roblox's own player list would cover these buttons.
	equal(engine.coreGui.PlayerList, false)
	Play.assertClean(engine)
end)

case("Roblox's chat is at the bottom left on a computer, and where Roblox puts it on a phone", function()
	local engine, p = lobby(function(engine)
		engine.studio = true
	end)
	local window = engine.game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")
	local camera = engine.workspace.CurrentCamera
	camera.ViewportSize = roblox.Vector2.new(1920, 1080)
	engine:run(0.1)
	local Alignment = roblox.Enum.VerticalAlignment
	equal(window.VerticalAlignment, Alignment.Bottom)
	local toggle = item(p, "Debug", "Toggle")
	equal(toggle.AnchorPoint.X, 1, "the Test menu is on the other side")
	near(window.WidthScale, 0.7, 1e-6)
	camera.ViewportSize = roblox.Vector2.new(1280, 720)
	engine:run(0.1)
	assert(window.WidthScale < 0.7 and window.WidthScale >= 0.5, `{window.WidthScale}`)
	equal(window.VerticalAlignment, Alignment.Bottom, "narrower, but still there")
	camera.ViewportSize = roblox.Vector2.new(800, 600)
	engine:run(0.1)
	equal(window.VerticalAlignment, Alignment.Top, "no room for it in a small window")
	camera.ViewportSize = roblox.Vector2.new(667, 375)
	engine:run(0.1)
	equal(window.VerticalAlignment, Alignment.Top)
	equal(toggle.AnchorPoint.X, 0)
	equal(window.WidthScale, 1)
	Play.assertClean(engine)
end)

case("prompts: holding works with a finger, two do not overlap, and they go when the thing goes", function()
	local engine, players = Play.boot({ "Casey" })
	local p = players[1]
	local service, inputs =
		engine.game:GetService("ProximityPromptService"), roblox.Enum.ProximityPromptInputType
	local crate = Play.tagged(engine, "SupplyCrate")[1].ProximityPrompt
	equal(crate.Style, roblox.Enum.ProximityPromptStyle.Custom)
	assert(crate.HoldDuration > 0)
	engine.signal(service, "PromptShown"):fire(nil, crate, inputs.Touch)
	engine:run(0.1)
	local board = gui(p, "Prompts").Prompt
	equal(item(p, "Prompts", "Action").Text, "Take a box")
	local fill = board.Panel.Hold.Fill
	local touch = {
		UserInputType = roblox.Enum.UserInputType.Touch,
		UserInputState = roblox.Enum.UserInputState.Begin,
	}
	local began, ended = 0, 0
	crate.PromptButtonHoldBegan:Connect(function()
		began += 1
	end)
	crate.PromptButtonHoldEnded:Connect(function()
		ended += 1
	end)
	engine.signal(board.Press, "InputBegan"):fire(nil, touch)
	engine:run(crate.HoldDuration + 0.1)
	equal(began, 1)
	equal(fill.Size.X.Scale, 1, "the bar is full when the hold is done")
	engine.signal(board.Press, "InputEnded"):fire(nil, touch)
	engine:run(0.3)
	equal(ended, 1)
	equal(fill.Size.X.Scale, 0)
	-- What it says changes while it shows.
	crate.ActionText = "Put it back"
	engine:run(0.1)
	equal(item(p, "Prompts", "Action").Text, "Put it back")
	engine.signal(crate, "PromptHidden"):fire()
	engine:run(0.1)
	equal(gui(p, "Prompts"):FindFirstChild("Prompt"), nil)

	-- Two at the same thing: the second is below the first, by more than its height.
	Play.waitUntil(engine, 90, "a customer", function()
		return Play.walkers(engine)[1]
	end)
	local prompt
	for _, object in engine.workspace:GetDescendants() do
		if object:IsA("ProximityPrompt") and object.UIOffset.Y ~= 0 then
			prompt = object
		end
	end
	assert(prompt, "nothing has two prompts")
	equal(prompt.Style, roblox.Enum.ProximityPromptStyle.Custom, "also on what comes later")
	engine.signal(service, "PromptShown"):fire(nil, prompt, inputs.Keyboard)
	engine:run(0.1)
	board = gui(p, "Prompts").Prompt
	assert(board:FindFirstChild("Press"), "a mouse can also press it")
	-- Another one goes above it, because this is the second of its thing.
	engine.signal(service, "PromptShown"):fire(nil, crate, inputs.Keyboard)
	engine:run(0.1)
	local other
	for _, object in gui(p, "Prompts"):GetChildren() do
		other = if object.Name == "Prompt" and object ~= board then object else other
	end
	local gap = board.Position.Y.Offset - other.Position.Y.Offset
	assert(gap >= other.Size.Y.Offset, `{gap} units apart, {other.Size.Y.Offset} high`)
	engine.signal(crate, "PromptHidden"):fire()
	engine:run(0.1)
	equal(board.Position.Y.Offset, other.Position.Y.Offset, "takes the free place")
	prompt:Destroy()
	engine:run(0.1)
	equal(gui(p, "Prompts"):FindFirstChild("Prompt"), nil)
	Play.assertClean(engine)
end)

case("messages: on a phone there are two at most, and a warning is the last to go", function()
	local engine, players = Play.boot({ "Casey" })
	local p = players[1]
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(667, 375)
	engine:run(1)
	local notice = Play.remote(engine, "Notice")
	notice:FireClient(p, "The lights are failing", "Warning")
	for i = 1, 4 do
		notice:FireClient(p, `Something else {i}`, "Good")
	end
	engine:run(0.3)
	equal(Play.notices(p), "The lights are failing | Something else 4")
	-- The same one again does not push anything out, counts, and stays as long as a new one.
	engine:run(2)
	notice:FireClient(p, "Something else 4", "Good")
	engine:run(0.3)
	equal(Play.notices(p), "The lights are failing | Something else 4  x2")
	engine:run(2.5)
	equal(Play.notices(p), "The lights are failing | Something else 4  x2", "4 seconds from the last time")
	Play.assertClean(engine)
end)

case("the crew list makes way on a phone, and stays on a wide screen", function()
	for _, screen in { { 667, 375, false }, { 1920, 1080, true } } do
		local engine, players = Play.boot({ "Casey", "Robin" })
		local p = players[1]
		engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(screen[1], screen[2])
		engine:run(20)
		local panel = gui(p, "Crew").Panel
		if not panel.Visible then
			press(engine, item(p, "Dock", "Crew"))
		end
		equal(panel.Visible, true)
		Play.place(p, table.unpack(Play.REGISTER_SPOT))
		Play.trigger(engine, Play.tagged(engine, "Register")[1], p)
		engine:run(0.5)
		equal(gui(p, "Register").Enabled, true)
		equal(panel.Visible, screen[3], "at the register")
		press(engine, item(p, "Register", "Leave"))
		engine:run(0.5)
		equal(panel.Visible, true, "back afterwards")
		Play.assertClean(engine)
	end
end)

case("the lobby counts down, and the results say when the lobby is back", function()
	local engine, p = lobby()
	press(engine, item(p, "Lobby", "Ready"))
	equal(item(p, "Lobby", "Ready").Text, "Cancel ready")
	assert(gui(p, "Lobby").Status.Title.Text:match("^Shift starts in %d$"))
	engine:run(ShiftConfig.CountdownSeconds + 1)
	equal(isShowing(gui(p, "Lobby").Tonight), false)
	Play.waitUntil(engine, 1200, "the results", function()
		return Play.state(engine, "State") == "Results"
	end)
	engine:run(1)
	local first = tonumber(item(p, "Results", "Countdown").Text:match("Back to the lobby in (%d+)"))
	engine:run(3)
	local second = tonumber(item(p, "Results", "Countdown").Text:match("Back to the lobby in (%d+)"))
	assert(first and second and first - second >= 2 and first - second <= 4, `{first}, then {second}`)
	-- They stay until then: a tap beside them or B does nothing.
	engine.signal(gui(p, "ResultsShade").Shade, "Activated"):fire()
	keyDown(engine, "ButtonB")
	equal(gui(p, "Results").Enabled, true)
	Play.assertClean(engine)
end)

Check.finish()
