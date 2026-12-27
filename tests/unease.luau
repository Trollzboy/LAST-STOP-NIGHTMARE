--[[
	Tests the quiet scares: that they are few, never in the way of the work or of a warning, that everything of
	them goes away again, and that only one player's screen shows them.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/unease
	Whether they are frightening can only be found out by playing.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local EventConfig = load("src/shared/Config/EventConfig")
local NightConfig = require("../src/shared/Config/NightConfig")
local SoundConfig = load("src/shared/Config/SoundConfig")
local Unease = load("src/shared/Logic/Unease")
local UneaseConfig = load("src/shared/Config/UneaseConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, press, assertClean = Play.boot, Play.tagged, Play.press, Play.assertClean
local v = roblox.Vector3.new

---------------------------------------------------------------- when

local function dice(seed: number)
	local state = seed * 7919 + 13
	return function(): number
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
end

case("plans: every night has some, more later, and night 1 has figures but nobody who follows", function()
	equal(#UneaseConfig.Nights, #NightConfig)
	local last = 0
	for night, plan in UneaseConfig.Nights do
		assert(plan.Most >= last, `night {night} has fewer`)
		last = plan.Most
		for _, kind in plan.Kinds do
			assert(UneaseConfig.Kinds[kind], `night {night}: {kind}`)
		end
	end
	assert(table.find(UneaseConfig.Nights[1].Kinds, "Figure"))
	for _, kind in UneaseConfig.Nights[1].Kinds do
		assert(kind ~= "Passer" and kind ~= "Follower" and kind ~= "Moved", kind)
	end
end)

case("time: few, far apart, never the same kind twice in a row, never right after an alert", function()
	local report = {}
	for night in NightConfig do
		local sum = 0
		for seed = 1, 60 do
			local seconds = 540
			local unease = Unease.new(night, dice(night * 100 + seed))
			local last, lastKind, count, times = nil, nil, 0, {}
			for t = 0, seconds, 0.5 do
				local isCalm = t % 200 > 30 -- something happens every 200 seconds
				if not isCalm then
					unease:hush(UneaseConfig.AfterDanger)
				end
				if unease:update(0.5, isCalm, t / seconds * 6) then
					assert(isCalm, "during an alert")
					assert(t % 200 > 30 + UneaseConfig.AfterDanger - 1, "right after an alert")
					assert(t >= UneaseConfig.FirstAfter, "in the first minute")
					assert(t / seconds * 6 < UneaseConfig.LastHour, "at dawn")
					local kinds = unease:kinds()
					if #kinds == 0 then
						unease:nothing()
						continue
					end
					local kind = unease:pick(kinds)
					assert(kind ~= lastKind, `{kind} twice in a row`)
					assert(
						not times[kind] or t - times[kind] >= UneaseConfig.Kinds[kind].Again,
						`{kind} again`
					)
					assert(
						not last or t - last >= UneaseConfig.Gap[1] * 0.55,
						`{t - (last or 0)} seconds apart`
					)
					unease:done(kind, `{kind}{count}`, true, t / seconds * 6, false)
					last, lastKind, times[kind] = t, kind, t
					count += 1
				end
			end
			assert(count <= UneaseConfig.Nights[night].Most, `night {night}: {count}`)
			sum += count
		end
		report[night] = string.format("%.1f", sum / 60)
	end
	print(`        ({table.concat(report, ", ")} in a night of nine minutes with two dangers)`)
	assert(tonumber(report[1]) >= 1 and tonumber(report[8]) >= 3, "hardly any")
end)

case("time: one that nobody noticed does not count, and a used place is not used again", function()
	local unease = Unease.new(5, dice(3))
	unease:done("Figure", "there", false, 1, true)
	equal(unease.count, 0)
	equal(unease:isUsed("there"), false)
	assert(table.find(unease:kinds(), "Figure"), "it may try again")
	unease:done("Figure", "there", true, 1, true)
	equal(unease.count, 1)
	equal(unease:isUsed("there"), true)
	equal(table.find(unease:kinds(), "Figure"), nil)
end)

---------------------------------------------------------------- where

case("map: every spot says what it needs, and what it names is there", function()
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	local count = {}
	for _, spot in map.Unease:GetChildren() do
		local a = spot:GetAttributes()
		count[a.Kind] = (count[a.Kind] or 0) + 1
		assert(UneaseConfig.Kinds[a.Kind], `{spot.Name}: {a.Kind}`)
		assert(spot.Transparency == 1 and not spot.CanCollide and not spot.CanQuery, spot.Name)
		if a.Sound then
			assert(SoundConfig.Sounds[a.Sound], `{spot.Name}: no sound {a.Sound}`)
		end
		if a.Thing then
			assert(map.Story:FindFirstChild(a.Thing), `{spot.Name}: no {a.Thing} in Story`)
			assert(not a.After or map.Unease:FindFirstChild(a.After), `{spot.Name}: after what?`)
		end
		for room in (a.From or ""):gmatch("%a+") do
			assert(
				table.find({ "Store", "Back", "Security", "Outside", "Yard" }, room),
				`{spot.Name}: {room}`
			)
		end
		if a.Kind == "Figure" then
			near(spot.CFrame.Position.Y - spot.Size.Y / 2, 0.1, 0.05, `{spot.Name} stands on the ground`)
			assert(spot.CFrame.LookVector.Y == 0)
			assert(a.Group >= 1 and a.Group <= 4, "there were four of them")
			-- They have their backs to the station. That is what nobody ever forgets about them.
			local home = (v(0, 0, 0) - spot.CFrame.Position).Unit
			assert(spot.CFrame.LookVector:Dot(home) < -0.3, `{spot.Name} looks at the station`)
		end
	end
	for kind, least in { Figure = 6, Passer = 3, Steps = 6, Sound = 6, Moved = 3 } do
		assert((count[kind] or 0) >= least, `{count[kind]} spots for {kind}`)
	end
end)

---------------------------------------------------------------- what

local function look(engine, player, x: number, z: number, atX: number, atZ: number)
	local root = player.Character.HumanoidRootPart
	local y = root.CFrame.Position.Y
	root.CFrame = roblox.CFrame.lookAt(v(x, y, z), v(atX, y, atZ))
	engine:run(0.3)
end
local function clientOf(engine)
	return engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
end
local function force(engine, player, kind: string): boolean
	local result
	engine:asClient(player, function()
		result = engine:require(clientOf(engine).Controllers.UneaseController).force(kind)
	end)
	return result == true
end
local function shapes(engine): { any }
	local found = {}
	for _, folder in engine.workspace:GetChildren() do
		if folder.Name == "Shapes" then
			for _, part in folder:GetChildren() do
				table.insert(found, part)
			end
		end
	end
	return found
end
local function middleOf(parts: { any }): any
	local sum = v(0, 0, 0)
	for _, part in parts do
		sum += part.CFrame.Position
	end
	return sum / #parts
end
-- Alone in the shop, at the counter, on the last night. Nothing happens by itself.
local function start(names: { string }?, prepare: ((any) -> ())?)
	local engine, players = boot(names or { "Casey" }, nil, nil, prepare)
	engine:run(9) -- until the title of the night is gone
	return engine, players
end

case("figure: far away, with nothing solid, and gone when somebody keeps looking", function()
	local engine, players = start()
	look(engine, players[1], 5, 82, 5, 0) -- by the road, with the back to it
	for round = 1, 6 do
		look(engine, players[1], 5, 82, 5, 0)
		assert(force(engine, players[1], "Figure"), "nowhere")
		local parts = shapes(engine)
		assert(#parts > 0)
		local at = middleOf(parts)
		local me = players[1].Character.HumanoidRootPart.CFrame.Position
		assert((at - me).Magnitude > UneaseConfig.Figure.Near, "too close")
		for _, part in parts do
			assert(not part.CanCollide and not part.CanQuery and not part.CanTouch and not part.CastShadow)
			assert(part.Transparency == 0)
		end
		look(engine, players[1], 5, 82, at.X, at.Z)
		assert(#shapes(engine) > 0, "gone before anybody saw it")
		engine:run(UneaseConfig.Figure.Stare[2] + UneaseConfig.Figure.Fade + 0.5)
		equal(#shapes(engine), 0, `round {round}: still there`)
	end
	assertClean(engine)
end)

case("figure: gone when somebody looks away, comes close, or does not notice", function()
	local engine, players = start()
	local p = players[1]
	local function begin()
		look(engine, p, 5, 82, 5, 0)
		assert(force(engine, p, "Figure"))
		return middleOf(shapes(engine))
	end
	local at = begin()
	look(engine, p, 5, 82, at.X, at.Z)
	engine:run(0.5)
	look(engine, p, 5, 82, 5 - (at.X - 5), 82 - (at.Z - 82))
	engine:run(0.3)
	equal(#shapes(engine), 0, "looked away: still there")

	at = begin()
	local way = (v(5, 0, 82) - at) * v(1, 0, 1)
	local close = at + way.Unit * (UneaseConfig.Figure.Near - 4)
	look(engine, p, close.X, close.Z, close.X + way.X, close.Z + way.Z)
	engine:run(UneaseConfig.Figure.Fade + 0.3)
	equal(#shapes(engine), 0, "somebody comes: still there")

	begin()
	engine:run(UneaseConfig.Figure.Waits + UneaseConfig.Figure.Fade + 1)
	equal(#shapes(engine), 0, "nobody looks: still there")
	assertClean(engine)
end)

case("figure: only on one screen", function()
	local engine, players = start({ "Casey", "Robin" })
	look(engine, players[1], 5, 82, 5, 0)
	look(engine, players[2], 0, 5, 0, 20)
	assert(force(engine, players[1], "Figure"))
	local serverSees
	for _, child in engine.game:GetService("ServerScriptService"):GetChildren() do
		serverSees = serverSees or child.Name == "Shapes"
	end
	assert(not serverSees)
	local parts = shapes(engine)
	assert(#parts > 0)
	-- Whatever a client makes belongs to that client in the test engine.
	assertClean(engine)
end)

case("passer: past the window at the edge of the view, only when nobody is out there, and gone", function()
	local engine, players = start()
	local p = players[1]
	-- In the shop, looking along the front: the east window is to the right.
	look(engine, p, 2, 6, 14, 6)
	local service = engine.game:GetService("GuiService")
	service.ReducedMotionEnabled = true
	equal(force(engine, p, "Passer"), false, "nothing rushes past with Reduced Motion")
	service.ReducedMotionEnabled = false
	assert(force(engine, p, "Passer"), "it does not fit")
	local least, most, clearest = math.huge, -math.huge, 1
	for _ = 1, 40 do
		engine:run(0.1)
		for _, part in shapes(engine) do
			least, most = math.min(least, part.Position.X), math.max(most, part.Position.X)
			clearest = math.min(clearest, part.Transparency)
			assert(part.Position.Z > 21, "it walks through the shop")
		end
	end
	assert(most - least > 18, `it goes from {least} to {most}`)
	assert(clearest < 0.1, "a ghost")
	equal(#shapes(engine), 0)
	-- Looking straight at the window there is nothing to be missed, so nothing comes.
	look(engine, p, 22, 10, 22, 24)
	equal(force(engine, p, "Passer"), false)
	assertClean(engine)
end)

case("lamp: one by the road goes out slowly, and comes back", function()
	local engine, players = start()
	look(engine, players[1], 5, 80, 64, 62)
	local lights = {}
	for _, lamp in tagged(engine, "LampBeam") do
		if not lamp:HasTag("PowerLight") then
			for _, light in lamp:GetDescendants() do
				if light:IsA("Light") then
					table.insert(lights, light)
				end
			end
		end
	end
	assert(#lights >= 2, `{#lights} road lamps`)
	local before, least = {}, math.huge
	for i, light in lights do
		before[i] = light.Brightness
	end
	assert(force(engine, players[1], "Lamp"))
	local last = table.clone(before)
	for _ = 1, 10 * (UneaseConfig.Lamp.Dark[2] + 2 * UneaseConfig.Lamp.Fade + 1) do
		engine:run(0.1)
		for i, light in lights do
			least = math.min(least, light.Brightness / before[i])
			last[i] = light.Brightness
		end
	end
	assert(least < 0.05, `it goes down to {least}`)
	for i, light in lights do
		near(light.Brightness / before[i], 1, 0.35, "it comes back")
	end
	assertClean(engine)
end)

case("door: ajar by a few degrees, never the rear exit, and a real opening goes first", function()
	local engine, players = start()
	local p = players[1]
	look(engine, p, 0, 12, 0, 40)
	local doors = tagged(engine, "Door")
	local shut, rear = {}, nil
	for _, door in doors do
		shut[door] = door.CFrame
		if door:HasTag("RearDoor") then
			rear = door
		end
	end
	local function angle(door): number
		local now = engine:as(p, function()
			return door.CFrame
		end)
		return math.deg(math.acos(math.clamp(now.LookVector:Dot(shut[door].LookVector), -1, 1)))
	end
	for round = 1, 5 do
		look(engine, p, 0, 12, 0, 40)
		assert(force(engine, p, "Door"), "no door")
		engine:run(2.5)
		local leaning = nil
		for _, door in doors do
			if angle(door) > 1 then
				assert(not leaning, "two at once")
				leaning = door
			end
			equal(door:GetAttribute("IsOpen") == true, false)
		end
		assert(leaning, `none leans: {angle(doors[1])} {angle(doors[2])} {angle(doors[3])}`)
		assert(leaning ~= rear, "the rear exit")
		local range = UneaseConfig.Door.Degrees
		assert(
			angle(leaning) > range[1] - 0.5 and angle(leaning) < range[2] + 0.5,
			`{angle(leaning)} degrees`
		)
		equal((leaning.CFrame.Position - shut[leaning].Position).Magnitude, 0, "for the server it is shut")
		if round == 1 then
			leaning:SetAttribute("IsOpen", true)
			engine:run(2)
			assert(angle(leaning) > 60, `opened for real: {angle(leaning)}`)
			leaning:SetAttribute("IsOpen", nil)
		end
		engine:run(UneaseConfig.Door.Seconds[2] + 4)
		near(angle(leaning), 0, 0.3, `round {round}: shut again`)
	end
	assertClean(engine)
end)

case("moved: the lost shoe comes closer, only while nobody can see it, and is back the next night", function()
	local engine, players = start(nil, function(engine)
		Importer.import(engine)
	end)
	local p = players[1]
	local shoe = engine.workspace.Map.Story.LostShoe
	local function mesh()
		return shoe:FindFirstChildOfClass("MeshPart")
	end
	assert(mesh(), "no shoe")
	local first = mesh().CFrame.Position
	-- In sight of everything it does not move.
	look(engine, p, 12.4, 58, 12.4, 40)
	for _ = 1, 5 do
		force(engine, p, "Moved")
		assert((mesh().CFrame.Position - first).Magnitude < 0.01, "in front of somebody")
	end
	look(engine, p, 26, -18, 26, -24) -- in the security room, with the back to everything
	local places = {}
	for _ = 1, 40 do
		force(engine, p, "Moved")
		local at = mesh().CFrame.Position
		if #places == 0 or (places[#places] - at).Magnitude > 0.5 then
			table.insert(places, at)
		end
	end
	assert(#places >= 1)
	local way = (mesh().CFrame.Position - first).Magnitude
	assert(way > 5, `it moved {way} studs`)
	equal(shoe.CFrame.Position, engine.workspace.Map.Story.LostShoe.CFrame.Position)
	engine:asClient(p, function()
		engine:require(clientOf(engine).Controllers.PropController).unshift()
	end)
	near((mesh().CFrame.Position - first).Magnitude, 0, 0.01, "back")
	assertClean(engine)
end)

case("steps: from an empty room, with a caption, never when somebody could be there", function()
	local engine, players = start({ "Casey", "Robin" }, function(engine)
		Hear.import(engine)
	end)
	look(engine, players[1], 5, 5, 5, 30)
	look(engine, players[2], 0, -420, 0, -410) -- in the lobby
	local from = engine.time
	assert(force(engine, players[1], "Steps"), "nowhere")
	engine:run(6)
	local heard = Hear.since(engine, from, players[1])
	local steps = (heard.StepTile or 0) + (heard.StepStone or 0)
	assert(steps >= UneaseConfig.Steps.Count[1] and steps <= UneaseConfig.Steps.Count[2] + 1, `{steps} steps`)
	local other = Hear.since(engine, from, players[2])
	equal((other.StepTile or 0) + (other.StepStone or 0), 0, "nobody else hears them")
	-- Robin stands in the back: then it could be Robin, and there are no others.
	look(engine, players[2], 0, -15, 0, 0)
	equal(force(engine, players[1], "Follower"), false)
	for _ = 1, 8 do
		from = engine.time
		if force(engine, players[1], "Steps") then
			engine:run(5.5)
			for _, sound in engine.heard do
				if
					sound.at >= from
					and sound.owner == players[1]
					and sound.file:find("^Step[TS]")
					and sound.spot
				then
					local gap = (sound.spot - v(0, sound.spot.Y, -15)).Magnitude
					assert(gap > UneaseConfig.Steps.Alone - 10, `steps {gap} studs from Robin`)
				end
			end
		end
	end
	assertClean(engine)
end)

case("danger: everything is gone at once, and nothing starts", function()
	local engine, players = start()
	local p = players[1]
	look(engine, p, 5, 82, 5, 0)
	assert(force(engine, p, "Figure"))
	assert(#shapes(engine) > 0)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Danger", "Watching")
	engine:run(UneaseConfig.Figure.Fade / 3 + 0.3)
	equal(#shapes(engine), 0, "a shape next to the Attendant")
	for kind in UneaseConfig.Kinds do
		equal(force(engine, p, kind), false, kind)
	end
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Danger", nil)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Power", false)
	engine:run(0.3)
	for kind in UneaseConfig.Kinds do
		equal(force(engine, p, kind), false, `{kind} in a blackout`)
	end
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Power", true)
	engine:run(0.3)

	-- While the player does something else, or has just been warned that he is coming.
	local function nothing(when: string)
		look(engine, p, 5, 82, 5, 0)
		equal(force(engine, p, "Figure"), false, when)
	end
	local ui = clientOf(engine).UI
	local function focus(name: string, isOn: boolean)
		engine:asClient(p, function()
			engine:require(ui.Focus).set(name, isOn)
		end)
	end
	for _, name in { "Register", "Cameras" } do
		focus(name, true)
		nothing(name)
		focus(name, false)
	end
	local handbook = Play.gui(p, "Handbook")
	press(engine, Play.item(p, "Dock", "Handbook"))
	assert(handbook.Enabled, "the Handbook is open")
	nothing("while reading")
	press(engine, Play.item(p, "Handbook", "Close"))
	engine:run(0.5)
	Play.remote(engine, "Cue"):FireClient(p, "Hush")
	nothing("he is coming")
	engine:run(EventConfig.Events.Attendant.Warning.Seconds + 9)
	look(engine, p, 5, 82, 5, 0)
	assert(force(engine, p, "Figure"), "and later there is time for it again")
	assertClean(engine)
end)

case("a night: they come by themselves, few enough, and nothing is left when it ends", function()
	local engine, players = start(nil, function(engine)
		Importer.import(engine)
		Hear.import(engine)
	end)
	local p = players[1]
	local count, wasThere = 0, false
	-- Only the quiet ones: the server read this when the shift began.
	engine.workspace:SetAttribute("TestCalm", nil)
	local places = {
		{ 18, 8, 0, 8 },
		{ 2, 6, 14, 6 },
		{ -20, 12, -20, -8 },
		{ 5, 40, 5, 80 },
		{ 3, -40, 3, -20 },
		{ 24, -18, 24, -24 },
	}
	for i = 1, 100 do
		local at = places[i % #places + 1]
		look(engine, p, at[1], at[2], at[3], at[4])
		engine:run(4.7)
		local isThere = #shapes(engine) > 0
		if isThere and not wasThere then
			count += 1
		end
		wasThere = isThere
	end
	print(`        ({count} shapes in 500 seconds)`)
	assert(count <= UneaseConfig.Nights[8].Most)
	engine.workspace:SetAttribute("TestCalm", true)
	Play.command(engine, p, "Dawn")
	Play.waitUntil(engine, 60, "the end of the shift", function()
		return Play.state(engine, "State") ~= "Shift"
	end)
	engine:run(2)
	equal(#shapes(engine), 0)
	assertClean(engine)
end)

Check.finish()
