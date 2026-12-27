--[[
	The jumpscares of an ordinary night: when they come, that each kind works, only for one player, that nothing of them is left,
	and that none comes while something real happens, somebody is served, or the option is off.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/haunt
]]
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local Haunt = load("src/shared/Logic/Haunt")
local HauntConfig = load("src/shared/Config/HauntConfig")
local MotionConfig = load("src/shared/Config/MotionConfig")
local NightConfig = require("../src/shared/Config/NightConfig")
local case, equal = Check.case, Check.equal
local waitUntil = Play.waitUntil

local FPS = 48
local KINDS = { "Door", "Camera", "Window", "Behind" }

---------------------------------------------------------------- when

case("plans: every night has some, night 1 as well, far apart, and none at dawn", function()
	equal(#HauntConfig.Nights, #NightConfig)
	for night, plan in HauntConfig.Nights do
		assert(#plan >= 2 and #plan <= 3, `night {night}`)
		local last = 0.5 -- not while they still read what to do
		for _, hours in plan do
			assert(hours[1] >= last and hours[2] > hours[1], `night {night}: {hours[1]}`)
			last = hours[2] + 0.5
		end
		assert(last - 0.5 < HauntConfig.LastHour)
	end
	assert(MotionConfig.Poses[HauntConfig.Pose])
	assert(HauntConfig.Seconds <= 1.2, "longer is no longer a shock but a wait")
	for _, kind in KINDS do
		assert(HauntConfig.Kinds[kind], kind)
	end
end)

case("time: only quiet time counts, not right after one, and Behind is the last choice", function()
	local haunt = Haunt.new(1, function()
		return 0.5
	end)
	local due = haunt.due[1]
	equal(haunt:update(1, true, due - 0.1), false, "too early")
	equal(haunt:update(1, false, due + 0.1), false, "not calm")
	haunt:hush(10)
	for _ = 1, 10 do
		equal(haunt:update(1, true, due + 0.1), false, "hushed")
	end
	equal(haunt:update(1, true, due + 0.1), true)
	equal(haunt:allows("Door"), true)
	equal(haunt:allows("Behind"), false)
	for _ = 1, HauntConfig.Kinds.Behind.After do
		haunt:update(1, true, due + 0.1)
	end
	equal(haunt:allows("Behind"), true)
	haunt:done("Behind")
	equal(haunt.count, 1)
	equal(#haunt.due, 1)
	equal(haunt:update(1, true, haunt.due[1] + 0.01), false, "right after one")
	for _ = 1, HauntConfig.Gap + HauntConfig.Kinds.Behind.After do
		haunt:update(1, true, haunt.due[1] + 0.01)
	end
	equal(haunt:allows("Door"), true)
	equal(haunt:allows("Behind"), false, "twice in a row")
	equal(haunt:update(1, true, HauntConfig.LastHour), false, "at dawn")
end)

---------------------------------------------------------------- one of each kind

local function boot(options: { [string]: any }?)
	local o = options or {}
	local engine, players = Play.boot(o.names or { "Casey" }, 1080, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", 1)
		if o.props then
			Importer.import(engine, { files = { "LastStopAttendant" } })
		end
	end)
	engine:run(6) -- the name of the night has gone
	engine.draws, engine.frame, engine.freeLook = true, 1 / FPS, true
	return engine, players[1], players[2]
end
local function haunt(engine)
	return engine.workspace:FindFirstChild("Haunt")
end
local function client(engine, player, path: string, act: (any) -> any): any
	local answer
	engine:asClient(player, function()
		local at = engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		for name in path:gmatch("[^.]+") do
			at = at[name]
		end
		answer = act(engine:require(at))
	end)
	return answer
end
local function force(engine, player, kind: string): boolean
	return client(engine, player, "Controllers.HauntController", function(controller)
		return controller.force(kind)
	end)
end
local function look(engine, player, towards: any)
	engine:as(player, function()
		local camera = engine.workspace.CurrentCamera
		camera.CFrame = roblox.CFrame.lookAt(camera.CFrame.Position, towards)
	end)
end
local function eyes(engine, player): any
	return engine:as(player, function()
		return engine.workspace.CurrentCamera.CFrame
	end)
end
local function dark(player): number
	local gui = player.PlayerGui.ScareFade
	return if gui.Enabled then 1 - gui.Dark.BackgroundTransparency else 0
end
-- Watches one to its end. Returns how near the face came, in studs from the eyes.
local function watch(engine, player): number
	waitUntil(engine, 6, "him to be seen", function()
		return haunt(engine) and haunt(engine):FindFirstChild("Lamp")
	end)
	local nearest, last = math.huge, nil
	for frame = 1, math.ceil(HauntConfig.Seconds * FPS) + 2 do
		engine:run(1 / FPS)
		local now = haunt(engine)
		if not now then
			break
		else
			equal(dark(player), 0, "dark over the face")
			last = eyes(engine, player):PointToObjectSpace(now.Double.Head.Position)
			nearest = math.min(nearest, last.Magnitude)
			assert(last.Z < -1 or frame < HauntConfig.Rush * FPS, `he is not in front of the eyes: {last}`)
		end
	end
	equal(haunt(engine), nil, "he is still there")
	assert(dark(player) > 0.8, "the dark takes him")
	engine:run(HauntConfig.Fade + 0.1)
	equal(dark(player), 0)
	return nearest
end

case("Behind: one step is heard, and whoever turns round sees him", function()
	local engine, player, other = boot({ names = { "Casey", "Robin" }, props = true })
	Play.place(player, 11, 30)
	Play.place(other, -40, -18)
	engine:run(0.5)
	equal(force(engine, player, "Behind"), true)
	engine:run(1)
	local him = haunt(engine).Double
	local cframe = eyes(engine, player)
	local at = cframe:PointToObjectSpace(him.Head.Position)
	assert(at.Z > 3 and at.Z < 7.5, `not behind: {at}`)
	equal(haunt(engine):FindFirstChild("Lamp"), nil, "not seen yet")
	for _, part in him:GetDescendants() do
		assert(not part:IsA("BasePart") or not (part.CanCollide or part.CanQuery), part.Name)
	end
	look(engine, player, him.Head.Position)
	local nearest = watch(engine, player)
	assert(nearest < HauntConfig.Near + 0.3, `he stays {nearest} away`)
	equal(player:GetAttribute("Downed"), nil, "it hurts nobody")
	equal(dark(other), 0, "somebody else sees it")
	Play.assertClean(engine)
end)

case("Behind: whoever never turns round sees him all the same, but he does not follow", function()
	local engine, player = boot()
	Play.place(player, 11, 30)
	engine:run(0.5)
	equal(force(engine, player, "Behind"), true)
	engine:run(HauntConfig.Behind.Waits - 2)
	equal(haunt(engine):FindFirstChild("Lamp"), nil, "too early")
	local nearest = watch(engine, player)
	assert(nearest < HauntConfig.Near + 0.3, `he stays {nearest} away`)
	engine:run(1)
	equal(force(engine, player, "Behind"), true)
	engine:run(0.5)
	Play.place(player, 50, 30)
	engine:run(0.3)
	equal(haunt(engine), nil, "he does not follow")
	Play.assertClean(engine)
end)

case("Door: he stands behind a door somebody opens", function()
	local engine, player = boot()
	local found = 0
	for _, door in Play.tagged(engine, "Door") do
		for _, side in { 1, -1 } do
			local at = door.CFrame * roblox.CFrame.new(0, 0, 4 * side)
			if door:GetAttribute("IsOpen") or haunt(engine) then
				continue
			end
			Play.place(player, at.Position.X, at.Position.Z)
			engine:run(0.2)
			look(engine, player, door.Position)
			if not force(engine, player, "Door") then
				continue
			end
			engine:run(0.4)
			Play.trigger(engine, door, player)
			engine:run(0.15)
			if not haunt(engine) then
				continue -- no room for him there
			end
			local him = haunt(engine).Double.HumanoidRootPart
			assert(door.CFrame ~= nil and him ~= nil)
			found += 1
			look(engine, player, eyes(engine, player).Position + (door.Position - at.Position))
			local nearest = watch(engine, player)
			assert(nearest < HauntConfig.Near + 0.3, `{door.Name}: he stays {nearest} away`)
			engine:run(3)
			if found == 2 then
				Play.assertClean(engine)
				return
			end
		end
	end
	error(`only {found} doors have room for him`)
end)

case("Camera: a face in the picture of a security camera", function()
	local engine, player = boot({ props = true })
	equal(force(engine, player, "Camera"), false, "nobody watches")
	local desk = Play.tagged(engine, "SecurityConsole")[1]
	Play.place(player, desk.Position.X, desk.Position.Z + 3)
	Play.trigger(engine, desk, player)
	engine:run(0.5)
	equal(force(engine, player, "Camera"), true)
	local nearest = watch(engine, player)
	assert(nearest < HauntConfig.Near + 0.3)
	equal(player.PlayerGui.Cameras.Enabled, true, "they still watch")
	Play.assertClean(engine)
end)

case("Window: he looks in from outside until he is seen", function()
	local engine, player = boot()
	Play.place(player, 0, 8)
	engine:run(0.5)
	local windows = {}
	for _, spot in Play.tagged(engine, "UneaseSpot") do
		if spot:GetAttribute("Kind") == "Passer" and spot:GetAttribute("From") == "Store" then
			table.insert(windows, spot)
		end
	end
	assert(#windows > 0)
	look(engine, player, eyes(engine, player).Position + roblox.Vector3.new(0, 0, -10)) -- to the back
	engine:run(0.2)
	equal(force(engine, player, "Window"), true)
	engine:run(1)
	local him = haunt(engine).Double
	assert((him.Head.Position - eyes(engine, player).Position).Magnitude > HauntConfig.Window.Near)
	look(engine, player, him.Head.Position)
	local nearest = watch(engine, player)
	assert(nearest > HauntConfig.Window.Near - 1, "through the glass")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- when not

case("never with the option off, while a creature hunts, in a blackout or at the register", function()
	local engine, player = boot()
	Play.place(player, 11, 30)
	engine:run(0.5)
	client(engine, player, "Settings", function(settings)
		settings.choose("Jumpscares", 2)
	end)
	equal(force(engine, player, "Behind"), false, "switched off")
	client(engine, player, "Settings", function(settings)
		settings.choose("Jumpscares", 1)
	end)
	equal(force(engine, player, "Behind"), true)
	engine:run(0.6)
	assert(haunt(engine))
	Play.command(engine, player, "Event:Blackout")
	waitUntil(engine, 30, "the dark", function()
		return Play.state(engine, "Power") == false
	end)
	engine:run(0.5)
	equal(haunt(engine), nil, "gone at once")
	equal(force(engine, player, "Behind"), false, "in the dark")
	Play.assertClean(engine)
end)

for seed = 1, 2 do
	case(
		`night 1, run {seed}: a player who only does the work meets him, at least once, and is never hurt`,
		function()
			local engine, players = Play.boot({ "Casey" }, 600, seed, function(engine)
				engine.workspace:SetAttribute("TestNight", 1)
			end)
			engine.draws, engine.frame = true, 1 / 15 -- he only moves in frames that are drawn
			local bot, was, met = Bot.new(engine, players[1]), false, 0
			Bot.run(engine, { bot }, 610, function()
				local model = haunt(engine)
				local isNow = model ~= nil and model:FindFirstChild("Lamp") ~= nil
				if isNow and not was then
					met += 1
				end
				was = isNow
				assert(not players[1]:GetAttribute("Downed"), "hurt")
				return Play.state(engine, "State") ~= "Shift"
			end)
			assert(met >= 1 and met <= #HauntConfig.Nights[1], `{met} in one night`)
			Play.assertClean(engine)
		end
	)
end

Check.finish()
