--[[
	The jumpscare: only for the one who was caught, only with the option on, once, and with nothing left of it afterwards.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/scare
	How it looks: tools/motion/scare.
]]
local roblox = require("@lune/roblox")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local MotionConfig = load("src/shared/Config/MotionConfig")
local ScareConfig = load("src/shared/Config/ScareConfig")
local SettingConfig = load("src/shared/Config/SettingConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local waitUntil = Play.waitUntil

local NAMES = { "Keykeeper", "MeterWatcher", "PayphoneCarrier", "Attendant" }
local FPS = 48
local FLAT = roblox.Vector3.new(1, 0, 1)

local function visit(options: { [string]: any }?)
	local o = options or {}
	local engine, players = Play.boot(o.names or { "Casey" }, 1080, nil, function(engine)
		if o.props then
			Importer.import(engine, { files = { "LastStopCreatures" } })
		end
		if o.sounds then
			Hear.import(engine)
		end
	end)
	engine:run(6) -- the name of the night has gone
	engine.draws, engine.frame = true, 1 / FPS
	for i, player in players do
		Play.place(player, 10 * i, 0)
	end
	return engine, players[1], players[2]
end
local function summon(engine, player, name: string)
	Play.send(engine, player, "DebugRun", `Event:{name}`)
	return waitUntil(engine, 60, name, function()
		return Play.tagged(engine, if name == "Attendant" then "Attendant" else "Creature")[1]
	end)
end
-- As the server does it when somebody is caught.
local function catch(engine, player, by: string?): boolean
	local server = engine.game:GetService("ServerScriptService").Server
	return engine:require(server.Services.CrewService).down(player, true, nil, by)
end
local function choose(engine, player, id: string, choice: number)
	engine:asClient(player, function()
		local client = engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		engine:require(client.Settings).choose(id, choice)
	end)
end
local function scare(engine)
	return engine.workspace:FindFirstChild("Scare")
end
local function view(engine, player)
	return engine:as(player, function()
		return engine.workspace.CurrentCamera.CFrame
	end)
end
local function isAway(engine, player): boolean
	return view(engine, player).Position.Y > 1000
end
local function dark(player): number
	local gui = player.PlayerGui.ScareFade
	return if gui.Enabled then 1 - gui.Dark.BackgroundTransparency else 0
end
local function screens(player): string
	local names = {}
	for _, gui in player.PlayerGui:GetChildren() do
		table.insert(names, `{gui.Name}={gui.Enabled}`)
	end
	table.sort(names)
	return table.concat(names, " ")
end
local function untilOver(engine, player)
	engine:run(ScareConfig.Seconds + ScareConfig.Fade + 0.5)
	equal(scare(engine), nil, "it is still there")
	equal(isAway(engine, player), false, "the player does not see the game again")
	equal(dark(player), 0, "still dark")
	equal(player:FindFirstChild("ScreensAway"), nil)
end

case("it is short, everybody who can catch a player has one, and players can switch it off", function()
	assert(ScareConfig.Seconds <= 1.2, "longer is no longer a shock but a wait")
	assert(MotionConfig.Poses[ScareConfig.Pose])
	for _, name in NAMES do
		assert(ScareConfig.Kinds[name], name)
		assert(rawget(MotionConfig.Styles, name), name)
	end
	local option = SettingConfig[#SettingConfig]
	equal(option.Id, "Jumpscares", "new options go to the end")
	equal(option.Choices[1], "On")
	equal(option.Choices[2], "Off")
	equal(option.Default, 1)
	assert(ScareConfig.From > ScareConfig.Near and ScareConfig.Near > ScareConfig.Nearest)
end)

for _, name in NAMES do
	case(
		`{name}: a face in the middle of the picture, once, and then the player lies there as always`,
		function()
			local engine, player, other = visit({ names = { "Casey", "Robin" }, props = name ~= "Attendant" })
			local model = summon(engine, player, name)
			local was = view(engine, player)
			-- The Payphone Carrier has no face, and his head hangs under what he carries: that has to be in the picture.
			local facing = if name == "PayphoneCarrier" then 0.5 else 0.8
			assert(catch(engine, player, name))
			equal(player:GetAttribute("CaughtBy"), name)
			local seen, cuts, nearest, last = 0, 0, math.huge, false
			local darkness, brighter = 0, 0
			for _ = 1, math.ceil((ScareConfig.Seconds + ScareConfig.Fade + 0.3) * FPS) do
				engine:run(1 / FPS)
				equal(isAway(engine, other), false, "somebody else sees it")
				local isNow = isAway(engine, player)
				cuts += if isNow ~= last then 1 else 0
				last = isNow
				if isNow then
					seen += 1
					equal(dark(player), 0, "dark over the face")
					for _, gui in player.PlayerGui:GetChildren() do
						assert(gui.DisplayOrder >= 40 or not gui.Enabled, `{gui.Name} is over the picture`)
					end
					local head =
						view(engine, player):PointToObjectSpace(scare(engine).Double.Head.CFrame.Position)
					local half = -head.Z * math.tan(math.rad(ScareConfig.View) / 2)
					assert(head.Z < -0.9, `the face is behind the picture: {head}`)
					assert(math.abs(head.X) < 0.2 * half, `the face is beside the picture: {head}`)
					if seen > 2 then -- the first frames only find out where the pose has it
						assert(math.abs(head.Y) < 0.25 * half, `the face is above or below it: {head}`)
					end
					assert(-head.Z < nearest + 0.12, "it goes away again")
					nearest = math.min(nearest, -head.Z)
					local look = scare(engine).Double.Head.CFrame.LookVector
					assert(seen < 0.2 * FPS or look.Z > facing, `it does not look at the player: {look}`)
				elseif seen > 0 then
					local now = dark(player)
					brighter += if now > darkness + 1e-3 then 1 else 0
					darkness = now
				end
			end
			equal(cuts, 2, "one cut there and one back")
			near(seen / FPS, ScareConfig.Seconds, 0.08, "seconds")
			assert(brighter <= 1, "the dark comes back: that would be a flash")
			assert(nearest < ScareConfig.Nearest + ScareConfig.Kinds[name].Back + 0.15, `{nearest} studs`)
			untilOver(engine, player)
			-- As without it.
			assert(player:GetAttribute("Downed"), "still down")
			equal(Play.gui(player, "Danger").Enabled, true)
			assert(Play.item(player, "Danger", "Title").Text:find("You are down"))
			local eye = view(engine, player)
			assert((eye.Position - Play.root(player).CFrame.Position).Magnitude < 6, "not in their own eyes")
			assert(
				(eye.LookVector * FLAT):Dot(was.LookVector * FLAT) > 0.9,
				"they look another way than before"
			)
			-- The real one is what it was.
			if model.Parent then
				equal(model.Name ~= "Double", true)
				equal(#Play.tagged(engine, if name == "Attendant" then "Attendant" else "Creature"), 1)
			end
			Play.assertClean(engine)
		end
	)
end

case("the copy wears what the real one wears, makes no sound and is nobody to the game", function()
	local engine, player = visit({ props = true, sounds = true })
	local model = summon(engine, player, "Keykeeper")
	engine:run(1)
	catch(engine, player, "Keykeeper")
	engine:run(0.4)
	local double = scare(engine).Double
	local skins = 0
	for _, item in double:GetDescendants() do
		skins += if item.Name == "Skin" then 1 else 0
		assert(not item:IsA("Sound"), "a sound")
		if item:IsA("BasePart") then
			equal(item.CanCollide or item.CanTouch or item.CanQuery, false, item.Name)
		end
	end
	equal(skins, 15)
	equal(#double:GetTags(), 0)
	equal(double.HumanoidRootPart.Anchored, true)
	equal(#Play.tagged(engine, "Creature"), 1)
	assert(model:FindFirstChild("Outfit"), "the real one lost its clothes")
	local lights = 0
	for _, item in scare(engine):GetDescendants() do
		if item:IsA("Light") then
			lights += 1
			equal(item.Shadows, false)
		end
	end
	equal(lights, 1)
	Play.assertClean(engine)
end)

case("switched off, it is as it was before there was one", function()
	local engine, player = visit()
	choose(engine, player, "Jumpscares", 2)
	summon(engine, player, "Keykeeper")
	local shown = screens(player)
	catch(engine, player, "Keykeeper")
	for _ = 1, 2 * FPS do
		engine:run(1 / FPS)
		equal(scare(engine), nil)
		equal(isAway(engine, player), false)
		equal(dark(player), 0)
	end
	assert(player:GetAttribute("Downed"))
	equal(Play.gui(player, "Danger").Enabled, true)
	assert(shown ~= screens(player), "the panel says so")
	Play.assertClean(engine)
end)

case("with less camera motion the face does not come rushing: it is there, and still", function()
	for _, way in { "option", "Roblox" } do
		local engine, player = visit()
		if way == "option" then
			choose(engine, player, "Motion", 3)
		else
			engine.game:GetService("GuiService").ReducedMotionEnabled = true
		end
		summon(engine, player, "MeterWatcher")
		catch(engine, player, "MeterWatcher")
		local first, seen = nil, 0
		for _ = 1, FPS do
			engine:run(1 / FPS)
			if isAway(engine, player) then
				seen += 1
				local at = scare(engine).Double.Head.CFrame.Position
				if seen == 6 then
					first = at
				elseif first then
					near((at - first).Magnitude, 0, 0.12, `{way}: it moves`)
				end
			end
		end
		assert(first, way)
		near(-view(engine, player):PointToObjectSpace(first).Z, ScareConfig.Nearest, 0.12, way)
		untilOver(engine, player)
		Play.assertClean(engine)
	end
end)

case("helped up, or the night ends, in the middle of it: everything is back at once", function()
	for _, how in { "helped", "dawn", "gone" } do
		local engine, player, other = visit({ names = { "Casey", "Robin" } })
		summon(engine, player, "PayphoneCarrier")
		local shown = screens(player)
		catch(engine, player, "PayphoneCarrier")
		engine:run(0.4)
		assert(isAway(engine, player), how)
		if how == "helped" then
			local here = Play.root(player).CFrame.Position
			Play.place(other, here.X + 3, here.Z)
			Play.trigger(engine, Play.root(player), other)
			equal(player:GetAttribute("Downed"), nil)
			equal(player:GetAttribute("CaughtBy"), nil)
			engine:run(0.1)
			equal(isAway(engine, player), false)
			equal(dark(player), 0)
			equal(scare(engine), nil)
			engine:run(1)
			equal(screens(player), shown, "the screens")
		elseif how == "dawn" then
			Play.send(engine, player, "DebugRun", "Dawn")
			untilOver(engine, player)
		else
			-- The one who caught them vanishes from the world: the face is a copy, and stays.
			Play.tagged(engine, "Creature")[1]:Destroy()
			engine:run(0.2)
			assert(isAway(engine, player))
			untilOver(engine, player)
		end
	end
end)

case("nobody caught them: no face", function()
	local engine, player = visit()
	catch(engine, player, nil)
	engine:run(0.3)
	equal(scare(engine), nil, "just down")
	equal(player:GetAttribute("CaughtBy"), nil)
	-- A name without anybody of that name near is not worth an error either.
	player:SetAttribute("CaughtBy", "Keykeeper")
	engine:run(0.3)
	equal(scare(engine), nil)
	equal(isAway(engine, player), false)
	player:SetAttribute("CaughtBy", "Nobody")
	engine:run(0.3)
	Play.assertClean(engine)
end)

case("again and again: nothing is left behind", function()
	local engine, player = visit()
	summon(engine, player, "Keykeeper")
	local first = nil
	for i = 1, 4 do
		player:SetAttribute("CaughtBy", "Keykeeper")
		engine:run(0.3)
		assert(isAway(engine, player), i)
		untilOver(engine, player)
		player:SetAttribute("CaughtBy", nil)
		engine:run(0.2)
		local count = Play.countObjects(engine)
		first = first or count
		assert(count <= first + 2, `{first} to {count}`)
	end
	Play.assertClean(engine)
end)

case("the scream is for the one it happens to, and softer for those who want that", function()
	local engine, player = visit({ names = { "Casey", "Robin" }, sounds = true })
	summon(engine, player, "Keykeeper")
	local function screams()
		local found = {}
		for _, start in engine.heard do
			if start.file == "Scream" then
				equal(start.owner, player, "somebody else hears it")
				table.insert(found, start)
			end
		end
		return found
	end
	player:SetAttribute("CaughtBy", "Keykeeper")
	engine:run(2.5)
	equal(#screams(), 1)
	player:SetAttribute("CaughtBy", nil)
	choose(engine, player, "Sudden", 2)
	player:SetAttribute("CaughtBy", "Keykeeper")
	engine:run(2.5)
	equal(#screams(), 2)
	assert(screams()[2].volume < 0.5 * screams()[1].volume, "not softer")
	player:SetAttribute("CaughtBy", nil)
	choose(engine, player, "Jumpscares", 2)
	player:SetAttribute("CaughtBy", "Keykeeper")
	engine:run(2.5)
	equal(#screams(), 2, "without the face there is no scream")
	Play.assertClean(engine)
end)

Check.finish()
