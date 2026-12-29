--[[
	Tests what comes before and between the parts of the game: the loading screen, the title screen, and the
	curtain.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/title
	tests/ui checks how these screens look on every device.
]]
local roblox = require("@lune/roblox")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Check = require("./check")
local Engine = require("./engine")
local Play = require("./play")
local case, equal, near = Check.case, Check.equal, Check.near
local gui, item, press = Play.gui, Play.item, Play.press

local CustomCamera = roblox.Enum.CameraType.Custom

local function service(engine, name: string)
	return engine.game:GetService(name)
end
local function keyDown(engine, name: string, isUsed: boolean?)
	local input = {
		KeyCode = roblox.Enum.KeyCode[name],
		UserInputType = roblox.Enum.UserInputType.Keyboard,
		UserInputState = roblox.Enum.UserInputState.Begin,
	}
	engine.signal(service(engine, "UserInputService"), "InputBegan"):fire(nil, input, isUsed == true)
	engine:run(0.1)
end

-- A server with a title screen. `prepare` changes the place before anyone joins.
local function boot(prepare: ((any) -> ())?)
	math.randomseed(5)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("SkipTitle", false)
	engine.workspace:SetAttribute("TestCalm", true)
	Play.giveEveryNight(engine.cloud)
	if prepare then
		prepare(engine)
	end
	engine:startServer()
	return engine
end
local function atTitle(prepare: ((any) -> ())?)
	local engine = boot(prepare)
	local player = engine:join("Casey", 1)
	engine:run(4)
	assert(gui(player, "TitleScreen"), "no title screen")
	assert(not gui(player, "Loading"), "still loading")
	return engine, player
end
local function setState(engine, name: string)
	service(engine, "ReplicatedStorage").GameState:SetAttribute("State", name)
end

-- What the title screen changes must be as before. `isWorking` when a shift is running.
local function assertRestored(engine, player)
	assert(not gui(player, "TitleScreen") and not gui(player, "TitleShade"), "the title is still there")
	equal(engine.workspace.CurrentCamera.CameraType, CustomCamera, "camera")
	equal(engine.workspace.CurrentCamera.FieldOfView, 70, "field of view")
	equal(service(engine, "GuiService").TouchControlsEnabled, true, "touch controls")
	equal(service(engine, "ProximityPromptService").Enabled, true, "prompts")
	assert(engine.coreGui.Chat ~= false, "no chat")
	for _, name in { "Dock", "Notices", "Debug" } do
		equal(gui(player, name).Enabled, true, name)
	end
end

-- Is the curtain closed: opaque, and both halves over the whole screen?
local function isClosed(player): boolean
	local curtain = gui(player, "Curtain")
	local top, bottom = curtain.Top, curtain.Bottom
	return curtain.Enabled
		and top.Position == roblox.UDim2.fromScale(0, 0)
		and bottom.Position == roblox.UDim2.fromScale(0, 0.5)
		and top.BackgroundTransparency == 0
		and bottom.BackgroundTransparency == 0
end

---------------------------------------------------------------- loading

case("loading: there before the rest of the game, in place of Roblox's own", function()
	local engine = boot()
	for _, script in service(engine, "StarterPlayer"):GetDescendants() do
		if script.ClassName == "LocalScript" then
			script.Parent = nil -- the rest of the client has not arrived yet
		end
	end
	engine.isLoaded = false
	local p = engine:join("Casey", 1)
	assert(gui(p, "Loading"), "no loading screen")
	equal(engine.hasDefaultLoading, false)
	equal(#p.PlayerGui:GetChildren(), 1, "screens")
	-- It moves a little, but does not say that it is done.
	engine:run(4)
	local early = item(p, "Loading", "Red").Size.X.Offset
	assert(early > 10, "the stripe did not start")
	local clock = item(p, "Loading", "Time")
	assert(clock.Text:find("^11:%d%d PM$"), clock.Text)
	engine.isLoaded = true
	engine.signal(engine.game, "Loaded"):fire()
	engine:run(2)
	local later = item(p, "Loading", "Red").Size.X.Offset
	assert(later > early * 2, `{early} and then {later}`)
	assert(later < item(p, "Loading", "RedTrack").Size.X.Offset, "full too soon")
	Play.assertClean(engine)
end)

case("loading: says so when it is slow, and goes away even if the client never starts", function()
	local engine = boot()
	for _, script in service(engine, "StarterPlayer"):GetDescendants() do
		if script.ClassName == "LocalScript" then
			script.Parent = nil
		end
	end
	local p = engine:join("Casey", 1)
	engine:run(10)
	assert(item(p, "Loading", "Line").Text:find("Still loading", 1, true), "no word about it")
	engine:run(18)
	assert(not gui(p, "Loading"), "stuck on the loading screen")
	Play.assertClean(engine)
end)

case("loading: the game starts even if the map reaches the player late", function()
	local engine = boot()
	local map = engine.workspace.Map
	map.Parent = nil
	local p = engine:join("Casey", 1)
	engine:run(1)
	assert(gui(p, "Loading"), "the title is shown before there is anything to see")
	map.Parent = engine.workspace
	engine:run(6)
	assert(not gui(p, "Loading"), "stuck on the loading screen")
	assert(gui(p, "TitleScreen"), "no title")
	Play.assertClean(engine)
end)

case("loading: in Studio it says why the game could not start", function()
	for _, isStudio in { true, false } do
		local engine = boot(function(engine)
			engine.studio = isStudio
		end)
		for _, script in service(engine, "StarterPlayer"):GetDescendants() do
			if script.ClassName == "LocalScript" then
				script.Parent = nil
			end
		end
		engine.signal(service(engine, "ScriptContext"), "Error"):fire(nil, "Main:12: a mistake")
		local p = engine:join("Casey", 1)
		engine:run(28)
		equal(gui(p, "Loading") ~= nil, isStudio, "players never see it")
		if isStudio then
			equal(item(p, "Loading", "Line").Text, "Main:12: a mistake")
			equal(item(p, "Loading", "Time").Text, "The game could not start")
		end
	end
end)

case("loading: ends at midnight, and the logo stops exactly where the title has it", function()
	for _, size in { { 667, 375 }, { 1024, 768 }, { 1920, 1080 } } do
		local engine = boot(function(engine)
			engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(table.unpack(size))
		end)
		local p = engine:join("Casey", 1)
		local last, text
		for _ = 1, 400 do
			local loading = gui(p, "Loading")
			if not loading then
				break
			end
			local logo = loading.Middle.Logo
			last = { at = logo.AbsolutePosition, size = logo.AbsoluteSize }
			text = loading.Middle.Time.Text
			local real = gui(p, "TitleScreen") and item(p, "TitleScreen", "Logo")
			assert(not real or not real.Visible, "two logos at the same time")
			engine:run(1 / 60)
		end
		assert(not gui(p, "Loading"), "still loading")
		engine:run(0.05)
		local logo = item(p, "TitleScreen", "Logo")
		equal(text, "12:00 AM")
		equal(logo.Visible, true)
		near(last.at.X, logo.AbsolutePosition.X, 0.1, "x")
		near(last.at.Y, logo.AbsolutePosition.Y, 0.1, "y")
		near(last.size.X, logo.AbsoluteSize.X, 0.5, "width")
		Play.assertClean(engine)
	end
end)

case(
	"loading: a quick connection waits less than 3 seconds, and pictures hold it for 3 more at most",
	function()
		for _, queue in { 0, 50 } do
			local engine = boot(function(engine)
				service(engine, "ContentProvider").RequestQueueSize = queue
			end)
			local began = engine.time
			local p = engine:join("Casey", 1)
			Play.waitUntil(engine, 20, "the title", function()
				return not gui(p, "Loading")
			end)
			local took = engine.time - began
			assert(took < (if queue == 0 then 3 else 6), `{took} seconds with {queue} pictures to go`)
			print(string.format("        (%.1f s with %d pictures to go)", took, queue))
			Play.assertClean(engine)
		end
	end
)

---------------------------------------------------------------- the title screen

case("title: alone on the screen, and Play gives everything back in the lobby", function()
	local engine, p = atTitle()
	for _, name in { "Lobby", "Dock", "Notices", "Debug", "HUD" } do
		equal(gui(p, name).Enabled, false, name)
	end
	equal(engine.coreGui.Chat, false, "chat")
	equal(service(engine, "GuiService").TouchControlsEnabled, false, "touch controls")
	equal(service(engine, "ProximityPromptService").Enabled, false, "prompts")
	equal(engine.workspace.CurrentCamera.CameraType, roblox.Enum.CameraType.Scriptable)
	local start = item(p, "TitleScreen", "Start")
	press(engine, start)
	engine.signal(start, "Activated"):fire() -- twice does nothing more
	engine:run(2)
	assertRestored(engine, p)
	equal(gui(p, "Lobby").Enabled, true)
	equal(gui(p, "Curtain").Enabled, false)
	-- And the game goes on as always.
	press(engine, item(p, "Lobby", "Ready"))
	engine:run(ShiftConfig.CountdownSeconds + 1)
	equal(Play.state(engine, "State"), "Shift")
	Play.assertClean(engine)
end)

case("title: the change to the lobby happens behind the closed curtain", function()
	local engine, p = atTitle()
	engine.signal(item(p, "TitleScreen", "Start"), "Activated"):fire()
	local sawClosed = false
	for _ = 1, 120 do
		local wasThere = gui(p, "TitleScreen") ~= nil
		engine:run(1 / 60)
		if wasThere and not gui(p, "TitleScreen") then
			sawClosed = isClosed(p)
			break
		end
	end
	assert(sawClosed, "the title went away in plain sight")
	Play.assertClean(engine)
end)

case("title: Enter plays, but not while a window is open or while typing", function()
	local engine, p = atTitle()
	press(engine, item(p, "TitleScreen", "Handbook"))
	equal(gui(p, "Handbook").Enabled, true)
	keyDown(engine, "Return")
	keyDown(engine, "Escape")
	press(engine, item(p, "Handbook", "Close"))
	engine:run(1)
	assert(gui(p, "TitleScreen"), "Enter played behind the window")
	keyDown(engine, "Return", true)
	keyDown(engine, "H")
	engine:run(1)
	assert(gui(p, "TitleScreen"), "gone")
	equal(gui(p, "Handbook").Enabled, false, "a key of the lobby works")
	keyDown(engine, "Return")
	engine:run(2)
	assertRestored(engine, p)
	Play.assertClean(engine)
end)

case("title: every button in the menu opens its window over it", function()
	local engine, p = atTitle()
	for _, name in { "Handbook", "Upgrades", "Record", "Pages" } do
		press(engine, item(p, "TitleScreen", name))
		engine:run(0.4)
		equal(gui(p, name).Enabled, true, name)
		assert(gui(p, name).DisplayOrder > gui(p, "TitleScreen").DisplayOrder, `{name} is behind the title`)
		press(engine, item(p, name, "Close"))
		engine:run(0.4)
	end
	Play.assertClean(engine)
end)

case("title: a gamepad can use it at once, and is let go of afterwards", function()
	local engine, p = atTitle(function(engine)
		service(engine, "UserInputService").PreferredInput = roblox.Enum.PreferredInput.Gamepad
	end)
	local guiService = service(engine, "GuiService")
	equal(guiService.SelectedObject, item(p, "TitleScreen", "Start"))
	equal(item(p, "TitleScreen", "Key").Visible, false, "the name of a key")
	press(engine, item(p, "TitleScreen", "Start"))
	engine:run(2)
	equal(guiService.SelectedObject, nil)
	assertRestored(engine, p)
	Play.assertClean(engine)
end)

case("title: the camera shows every shot of the map in order, moves slowly, and cuts in the dark", function()
	local engine, p = atTitle()
	local shots = Play.tagged(engine, "TitleShot")
	table.sort(shots, function(a, b)
		return a:GetAttribute("Order") < b:GetAttribute("Order")
	end)
	local camera, caption = engine.workspace.CurrentCamera, item(p, "TitleScreen", "Caption")
	local seen, last = {}, camera.CFrame.Position
	for _ = 1, 60 * 62 do
		engine:run(1 / 60)
		local position = camera.CFrame.Position
		local step = (position - last).Magnitude
		if step > 5 then
			equal(gui(p, "TitleShade").Dip.BackgroundTransparency, 0, "dark during a cut")
		else
			assert(step < 0.15, `the camera jumped {step} studs`)
		end
		last = position
		if caption.TextTransparency == 0 and caption.Text ~= seen[#seen] then
			table.insert(seen, caption.Text)
			local shot = shots[(#seen - 1) % #shots + 1]
			near(camera.FieldOfView, shot:GetAttribute("FieldOfView"), 0.001)
			assert((position - shot.Position).Magnitude < 10, "somewhere else")
		end
	end
	assert(#seen > #shots, `only {#seen} shots`)
	for i, text in seen do
		equal(text, shots[(i - 1) % #shots + 1]:GetAttribute("Caption"))
	end
	Play.assertClean(engine)
end)

case("title: a squarer screen sees as much to the sides, and a wide one does not see less", function()
	local function across(engine): number
		local camera = engine.workspace.CurrentCamera
		local size = camera.ViewportSize
		return math.tan(math.rad(camera.FieldOfView) / 2) * size.X / size.Y
	end
	local seen = {}
	for i, size in { { 1280, 720 }, { 1024, 768 }, { 844, 390 } } do
		local engine = atTitle(function(engine)
			engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(table.unpack(size))
		end)
		seen[i] = across(engine)
	end
	near(seen[2], seen[1], 0.001, "tablet")
	assert(seen[3] > seen[1], "a wide phone sees less")
end)

case("title: shots that arrive late are used, and it works without any", function()
	local parts, homes = {}, {}
	local engine, p = atTitle(function(engine)
		for i, part in Play.tagged(engine, "TitleShot") do
			parts[i], homes[i] = part, part.Parent
			part.Parent = nil
		end
	end)
	equal(gui(p, "TitleShade").Dip.BackgroundTransparency, 0, "dark")
	equal(item(p, "TitleScreen", "Start").Visible, true)
	for i, part in parts do
		part.Parent = homes[i]
	end
	engine:run(3)
	equal(gui(p, "TitleShade").Dip.BackgroundTransparency, 1, "dark")
	equal(engine.workspace.CurrentCamera.CameraType, roblox.Enum.CameraType.Scriptable)
	press(engine, item(p, "TitleScreen", "Start"))
	engine:run(2)
	assertRestored(engine, p)
	Play.assertClean(engine)
end)

case("title: skipped by who joins during a shift, and by the test setting", function()
	local engine, first = atTitle()
	press(engine, item(first, "TitleScreen", "Start"))
	engine:run(2)
	press(engine, item(first, "Lobby", "Ready"))
	engine:run(ShiftConfig.CountdownSeconds + 5)
	local late = engine:join("Robin", 2)
	assert(not gui(late, "TitleScreen"), "a title during a shift")
	engine:run(2)
	assert(not gui(late, "Loading"), "still loading")
	assertRestored(engine, late)
	Play.assertClean(engine)

	engine = boot(function(engine)
		engine.workspace:SetAttribute("SkipTitle", true)
	end)
	local p = engine:join("Casey", 1)
	engine:run(1.5)
	assert(not gui(p, "Loading") and not gui(p, "TitleScreen"), "not skipped")
	equal(gui(p, "Lobby").Enabled, true)
	Play.assertClean(engine)
end)

case("title: goes by itself when a shift starts, even while it is still loading", function()
	for _, wait in { 0, 0.3, 0.9, 1.5, 5 } do
		local engine = boot(function(engine)
			service(engine, "ContentProvider").RequestQueueSize = 3
		end)
		local p = engine:join("Casey", 1)
		engine:run(wait)
		setState(engine, "Shift")
		engine:run(5)
		assert(not gui(p, "Loading"), `loading stayed after {wait}`)
		assertRestored(engine, p)
		equal(gui(p, "Curtain").Enabled, false)
		Play.assertClean(engine)
	end
end)

case("title: a shift that starts while Play is closing the curtain leaves nothing behind", function()
	local engine, p = atTitle()
	engine.signal(item(p, "TitleScreen", "Start"), "Activated"):fire()
	engine:run(0.1)
	setState(engine, "Shift")
	engine:run(5)
	assertRestored(engine, p)
	equal(gui(p, "Curtain").Enabled, false)
	equal(gui(p, "Lobby").Enabled, false)
	Play.assertClean(engine)
end)

case("title: tells the night and how many are here", function()
	local engine, p = atTitle()
	equal(item(p, "TitleScreen", "Here").Text, "")
	local other = engine:join("Robin", 2)
	equal(item(p, "TitleScreen", "Here").Text, "2 here")
	engine:leave(other)
	engine:run(0.1)
	equal(item(p, "TitleScreen", "Here").Text, "")
	assert(item(p, "TitleScreen", "Night").Text:find("%a"), "no night")
	Play.assertClean(engine)
end)

case("nothing on the title or the loading screen flashes", function()
	local engine = boot()
	local p = engine:join("Casey", 1)
	local last, changed = {}, {}
	for frame = 1, 60 * 45 do
		engine:run(1 / 60)
		for _, screen in p.PlayerGui:GetChildren() do
			if not screen.Enabled then
				continue
			end
			for _, object in screen:GetDescendants() do
				if not object:IsA("GuiObject") then
					continue
				end
				local value = object.BackgroundTransparency
				if object:IsA("TextLabel") then
					value += 10 * object.TextTransparency
				end
				if last[object] and last[object] ~= value then
					local before = changed[object]
					assert(
						not before or frame - before >= 30,
						`{object:GetFullName()} changed twice in {frame - (before or 0)} frames`
					)
					changed[object] = frame
				end
				last[object] = value
			end
		end
	end
	assert(next(changed), "nothing changed at all")
	Play.assertClean(engine)
end)

case("less motion: the camera and the logo keep still", function()
	local engine, p = atTitle(function(engine)
		service(engine, "GuiService").ReducedMotionEnabled = true
	end)
	local camera = engine.workspace.CurrentCamera
	local at = camera.CFrame
	engine:run(3)
	assert((camera.CFrame.Position - at.Position).Magnitude < 0.001, "the camera moved")
	for _ = 1, 100 do
		engine:run(0.1)
		equal(item(p, "TitleScreen", "Letter9").TextTransparency, 0, "a letter that keeps still")
	end
	press(engine, item(p, "TitleScreen", "Start"))
	local top = gui(p, "Curtain").Top
	equal(top.Position, roblox.UDim2.fromScale(0, 0), "the curtain slid")
	equal(top.Stripe.Visible, false)
	engine:run(2)
	assertRestored(engine, p)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the curtain

local function inLobby(names: { string })
	local engine = boot(function(engine)
		engine.workspace:SetAttribute("SkipTitle", true)
		engine.workspace:SetAttribute("TestShiftSeconds", 60)
	end)
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	engine:run(2)
	return engine, players
end
local function waitForState(engine, name: string, seconds: number)
	local finish = engine.time + seconds
	while engine.time < finish do
		engine:run(1 / 60)
		if Play.state(engine, "State") == name then
			return
		end
	end
	error(`no {name} after {seconds} seconds`, 2)
end

case("curtain: closed for everyone at the moment they are moved, both ways, and open soon after", function()
	local engine, players = inLobby({ "Casey", "Robin" })
	for _, p in players do
		press(engine, item(p, "Lobby", "Ready"))
	end
	engine:run(ShiftConfig.CountdownSeconds - 1.5)
	equal(gui(players[1], "Curtain").Enabled, false, "closed too early")
	waitForState(engine, "Shift", 3)
	for _, p in players do
		assert(isClosed(p), "the jump to the station can be seen")
	end
	engine:run(0.8)
	assert(isClosed(players[1]), "open before the name of the night was there")
	equal(item(players[1], "NightTitle", "Title").TextTransparency, 0)
	-- The stripe of the night's name lies on the seam: red on red, cream on cream.
	for name, half in { Red = "Top", Cream = "Bottom" } do
		local seam, stripe = gui(players[1], "Curtain")[half].Stripe, item(players[1], "NightTitle", name)
		near(stripe.AbsolutePosition.Y, seam.AbsolutePosition.Y, 1.1, name)
		near(stripe.AbsoluteSize.Y, seam.AbsoluteSize.Y, 0.5, name)
	end
	engine:run(2)
	for _, p in players do
		equal(gui(p, "Curtain").Enabled, false, "still closed")
	end

	waitForState(engine, "Results", 90)
	engine:run(0.2)
	equal(gui(players[1], "Curtain").Enabled, false, "between the shift and its results")
	waitForState(engine, "Lobby", 70)
	for _, p in players do
		assert(isClosed(p), "the jump to the lobby can be seen")
	end
	engine:run(1.5)
	for _, p in players do
		equal(gui(p, "Curtain").Enabled, false, "still closed")
	end
	Play.assertClean(engine)
end)

case("curtain: opens again when someone is not ready after all", function()
	local engine, players = inLobby({ "Casey" })
	local p = players[1]
	press(engine, item(p, "Lobby", "Ready"))
	engine:run(ShiftConfig.CountdownSeconds - 0.4)
	equal(gui(p, "Curtain").Enabled, true)
	press(engine, item(p, "Lobby", "Ready"))
	equal(Play.state(engine, "State"), "Lobby")
	engine:run(1)
	equal(gui(p, "Curtain").Enabled, false)
	Play.assertClean(engine)
end)

case("curtain: never stays closed, whatever happens", function()
	local engine, players = inLobby({ "Casey" })
	local p = players[1]
	local Curtain
	engine:asClient(p, function()
		Curtain = engine:require(service(engine, "StarterPlayer").StarterPlayerScripts.Client.UI.Curtain)
	end)
	for _, name in { "close", "cut" } do
		engine:asClient(p, Curtain[name])
		engine:run(0.5)
		assert(isClosed(p), `{name} did not close it`)
		engine:run(7)
		equal(gui(p, "Curtain").Enabled, false, name)
	end
	-- Opening and closing across each other ends with the last one.
	engine:asClient(p, function()
		Curtain.close()
		Curtain.open(0.1)
		Curtain.close()
	end)
	engine:run(1)
	assert(isClosed(p), "the last one was to close")
	engine:asClient(p, function()
		Curtain.open()
	end)
	engine:run(1)
	equal(gui(p, "Curtain").Enabled, false)
	Play.assertClean(engine)
end)

Check.finish()
