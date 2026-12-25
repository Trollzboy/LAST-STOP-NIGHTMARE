--[[
	Tests the weather: that every player has the same one, that it never rains under a roof, what it costs, and
	that it leaves everything else alone.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/weather
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local Engine = require("./engine")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local EffectConfig = load("src/shared/Config/EffectConfig")
local NightConfig = require("../src/shared/Config/NightConfig")
local Traffic = require("../src/shared/Logic/Traffic")
local OpenSky = require("../src/shared/Logic/OpenSky")
local Weather = load("src/shared/Logic/Weather")
local WeatherConfig = load("src/shared/Config/WeatherConfig")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, press, item, assertClean = Play.boot, Play.tagged, Play.press, Play.item, Play.assertClean
local v = roblox.Vector3.new
local NAMES = { "Rain", "Fog", "Wind", "Wet" }
local MOST_SQUARES = 8 -- that the rain falls from at once

---------------------------------------------------------------- the plans

case("plans: each night has one, with sensible numbers from midnight to 6", function()
	equal(#WeatherConfig.Nights, #NightConfig)
	for night, names in WeatherConfig.Nights do
		for _, name in names do
			assert(WeatherConfig.Plans[name], `night {night}: no plan "{name}"`)
		end
	end
	for name, plan in WeatherConfig.Plans do
		equal(plan[1].Hour, 0, name)
		equal(plan[#plan].Hour, 6, name)
		for i, key in plan do
			assert(i == 1 or key.Hour > plan[i - 1].Hour, `{name}: hours in order`)
			for _, value in NAMES do
				assert(key[value] >= 0 and key[value] <= 1, `{name} at {key.Hour}: {value}`)
			end
			assert(key.Wet >= key.Rain, `{name} at {key.Hour}: it rains, and the ground is dry`)
			-- Only rain makes it wet. Fog leaves a little.
			local before = plan[i - 1]
			if before and before.Rain == 0 and key.Rain == 0 then
				assert(key.Wet <= before.Wet + 0.11, `{name} at {key.Hour}: wet from nothing`)
			end
		end
	end
end)

case("weather: the same for everybody, never a jump, and the last night can have any", function()
	local seen = {}
	for seed = 1.7e9, 1.7e9 + 60000, 997 do
		for night = 1, #NightConfig do
			local name, late = Weather.plan(night, seed)
			local again, later = Weather.plan(night, seed)
			assert(name == again and late == later)
			assert(math.abs(late) <= WeatherConfig.EarlierOrLater)
			if night == #NightConfig then
				seen[name] = true
			end
		end
	end
	for name in WeatherConfig.Plans do
		assert(seen[name], `{name} never comes in the endless night`)
	end
	-- 6 hours in 7.5 minutes is the shortest night: a second is 0.013 hours.
	for name, plan in WeatherConfig.Plans do
		for _, late in { -0.35, 0, 0.35 } do
			local last = Weather.at(name, late, 0)
			for i = 1, 450 do
				local now = Weather.at(name, late, i * 6 / 450)
				for _, value in NAMES do
					assert(now[value] >= 0 and now[value] <= 1, `{name}: {value} is {now[value]}`)
					local step = math.abs(now[value] - last[value])
					assert(step < 0.035, `{name}: {value} jumps by {step} at {i * 6 / 450}`)
				end
				last = now
			end
			near(last.Rain, plan[#plan].Rain, 0.001, `{name} ends as planned`)
		end
	end
end)

case("wind: comes in gusts, reaches one place after another, and is still when it should be", function()
	local least, most, sum = math.huge, -math.huge, 0
	for t = 0, 600 do
		local gust = Weather.gust(t)
		least, most, sum = math.min(least, gust), math.max(most, gust), sum + gust
		assert(math.abs(Weather.gust(t + 0.1) - gust) < 0.05, "a gust that hits like a door")
		near(Weather.gust(t + 3, 3), gust, 1e-6, "the same gust, 3 seconds later")
	end
	assert(least < 0.1 and most > 0.9, `{least} to {most}`)
	near(sum / 601, 0.5, 0.1)
	local still = Weather.breathe({ Rain = 0, Fog = 0, Wind = 0, Wet = 0 }, 77)
	equal(still.Fog + still.Rain + still.Wind + still.Wet, 0, "nothing comes from nothing")
end)

---------------------------------------------------------------- roofs

case(
	"roofs: what is left of a square never overlaps, never lies under a roof, and is all there is",
	function()
		local random = { state = 5 }
		function random:next(low: number, high: number): number
			self.state = (self.state * 16807) % 2147483647
			return low + (high - low) * self.state / 2147483647
		end
		for round = 1, 60 do
			local square = { x0 = -28, x1 = 28, z0 = -28, z1 = 28 }
			local roofs = {}
			for i = 1, round % 6 do
				local x, z = random:next(-34, 34), random:next(-34, 34)
				local w, d = random:next(2, 40), random:next(2, 40)
				roofs[i] = { x0 = x - w / 2, x1 = x + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
			end
			local open = OpenSky.split(OpenSky.cut(square, roofs), 400)
			for _, area in open do
				assert(OpenSky.size(area) <= 400, "split")
			end
			for _ = 1, 400 do
				local x, z = random:next(-28, 28), random:next(-28, 28)
				local count = 0
				for _, area in open do
					count += if OpenSky.covers({ area }, x, z) then 1 else 0
				end
				if OpenSky.covers(roofs, x, z) then
					equal(count, 0, `rain under a roof at {x}, {z}`)
				else
					-- Strips too thin to matter are left out.
					local nearRoof = OpenSky.covers(roofs, x + 0.5, z)
						or OpenSky.covers(roofs, x - 0.5, z)
						or OpenSky.covers(roofs, x, z + 0.5)
						or OpenSky.covers(roofs, x, z - 0.5)
					assert(
						count == 1 or (count == 0 and (nearRoof or math.max(math.abs(x), math.abs(z)) > 27.5)),
						`{count} at {x}, {z}`
					)
				end
			end
		end
	end
)

---------------------------------------------------------------- in the game

local function setWeather(engine, name: string?)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("TestWeather", name)
	engine:run(3)
end
local function emitters(engine, kind: string)
	local found = {}
	for _, instance in engine.workspace:GetDescendants() do
		if instance.ClassName == "ParticleEmitter" and instance.Name == kind then
			table.insert(found, instance)
		end
	end
	return found
end
local function perSecond(engine, kind: string): number
	local sum = 0
	for _, emitter in emitters(engine, kind) do
		sum += if emitter.Enabled then emitter.Rate else 0
	end
	return sum
end
local function look(engine, player, x: number, z: number, atX: number, atZ: number)
	Play.place(player, x, z)
	local camera = engine.workspace.CurrentCamera
	engine:run(0.1)
	player.Character.HumanoidRootPart.CFrame = roblox.CFrame.lookAt(
		v(x, player.Character.HumanoidRootPart.CFrame.Position.Y, z),
		v(atX, player.Character.HumanoidRootPart.CFrame.Position.Y, atZ)
	)
	engine:run(0.5)
	return camera
end

case("rain: a few squares are enough from anywhere, on a computer and on a phone", function()
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	local roofs = {}
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag("Roof") then
			table.insert(roofs, OpenSky.under(part.CFrame, part.Size))
		end
	end
	local config, life = WeatherConfig.Rain, EffectConfig.Emitters.Rain.Lifetime
	local rate = config.Drops / ((life.Min + life.Max) / 2)
	for _, kind in { { config.Window, config.MostPerEmitter }, { config.Phone, config.MostPerEmitterPhone } } do
		local half, most = kind[1].Size / 2, 0
		for x = -112, 112, 4 do
			for z = -100, 140, 4 do
				local square = { x0 = x - half, x1 = x + half, z0 = z - half, z1 = z + half }
				most = math.max(most, #OpenSky.split(OpenSky.cut(square, roofs), kind[2] / rate))
			end
		end
		print(`        (at most {most})`)
		assert(most <= MOST_SQUARES, `{most} squares, each with two emitters`)
	end
end)

case(
	"rain: falls around the camera, never into the shop or under the canopy, within what one emitter can do",
	function()
		local engine, players = boot({ "Casey" })
		setWeather(engine, "Storm")
		local roofs = {}
		for _, part in tagged(engine, "Roof") do
			table.insert(roofs, OpenSky.under(part.CFrame, part.Size))
		end
		assert(#roofs >= 3, "shop, canopy and shed")
		for _, at in
			{
				v(0, 0, 90),
				v(12, 0, 48),
				v(0, 0, 8),
				v(40, 0, 10),
				v(-39, 0, -10),
				v(3, 0, -40),
				v(0, 0, -70),
			}
		do
			Play.place(players[1], at.X, at.Z)
			engine:run(0.6)
			local rains = 0
			for _, emitter in emitters(engine, "Rain") do
				if not emitter.Enabled then
					continue
				end
				rains += 1
				assert(emitter.Rate <= 400, `{emitter.Rate} drops a second from one emitter`)
				local tile = emitter.Parent
				local area = OpenSky.under(tile.CFrame, tile.Size)
				for _, roof in roofs do
					local isApart = area.x1 <= roof.x0 + 0.01
						or area.x0 >= roof.x1 - 0.01
						or area.z1 <= roof.z0 + 0.01
						or area.z0 >= roof.z1 - 0.01
					assert(isApart, `it rains through a roof, seen from {at}`)
				end
				local size = tile.Size
				assert(
					math.abs(tile.Position.X - at.X) - size.X / 2 < 45
						and math.abs(tile.Position.Z - at.Z) - size.Z / 2 < 45,
					"rain that was left behind"
				)
				assert(not tile.CanCollide and not tile.CanQuery and tile.Transparency == 1)
			end
			assert(rains > 0 or at == v(0, 0, 8), `no rain at {at}`)
		end
		Play.place(players[1], -30, 95)
		engine:run(0.6)
		near(perSecond(engine, "Rain") * 0.385, 0.075 * 56 * 56 * 0.9, 60, "about as many drops as planned")
		setWeather(engine, "None")
		equal(perSecond(engine, "Rain"), 0)
		equal(perSecond(engine, "Splash"), 0)
		equal(perSecond(engine, "Drip"), 0)
		assertClean(engine)
	end
)

case("rain: drips from the roofs and runs down the window, on the side of whoever looks", function()
	local engine, players = boot({ "Casey" })
	setWeather(engine, "After")
	Play.place(players[1], 20, 26)
	engine:run(0.5)
	assert(perSecond(engine, "Drip") > 1, "everything drips after the rain")
	equal(perSecond(engine, "Rain"), 0)
	equal(perSecond(engine, "OnGlass"), 0)
	setWeather(engine, "Storm")
	assert(perSecond(engine, "OnGlass") > 5)
	local function sheetZ(): number
		local best, z = 0, 0
		for _, emitter in emitters(engine, "OnGlass") do
			if emitter.Enabled and math.abs(emitter.Parent.Position.X - 20) < 2 then
				best, z = emitter.Rate, emitter.Parent.Position.Z
			end
		end
		assert(best > 0)
		return z
	end
	assert(sheetZ() > 20.4, "seen from outside")
	Play.place(players[1], 20, 14)
	engine:run(0.5)
	assert(sheetZ() < 19.6, "seen from inside")
	assertClean(engine)
end)

case("rain: Fewer and Reduced Motion take it away, the wet ground stays; the lobby stays dry", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	setWeather(engine, "Storm")
	Play.place(p, -30, 95)
	engine:run(0.5)
	assert(perSecond(engine, "Rain") > 100)
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(0.7)
	equal(perSecond(engine, "Rain") + perSecond(engine, "Splash") + perSecond(engine, "Drip"), 0)
	engine.game:GetService("GuiService").ReducedMotionEnabled = false
	engine:run(0.7)
	assert(perSecond(engine, "Rain") > 100)
	press(engine, item(p, "Dock", "Options"))
	press(engine, item(p, "Options", "Effects").Choices.Choice2)
	engine:run(0.7)
	equal(perSecond(engine, "Rain") + perSecond(engine, "OnGlass"), 0)
	assert(engine.workspace.Map.Ground.Road.Reflectance > 0.05, "still wet")
	press(engine, item(p, "Options", "Effects").Choices.Choice1)
	Play.place(p, 0, -420)
	engine:run(0.7)
	equal(perSecond(engine, "Rain"), 0, "in the lobby")
	assertClean(engine)
end)

case("rain: a phone makes less of it, with emitters it can run", function()
	local phone = Engine.new("build/LastStop.rbxl")
	phone.studio = true
	local input = phone.game:GetService("UserInputService")
	input.TouchEnabled, input.KeyboardEnabled = true, false
	phone:startServer()
	local p = phone:join("Robin", 1)
	setWeather(phone, "Storm")
	Play.place(p, -30, 95)
	phone:run(0.6)
	local total = perSecond(phone, "Rain")
	assert(total > 100 and total * 0.385 < 0.075 * 40 * 40 * 1.05, `{total}`)
	for _, emitter in emitters(phone, "Rain") do
		assert(emitter.Rate <= 100, `{emitter.Rate} a second`)
	end
end)

case(
	"ground: gets darker and shines, puddles grow, and it all dries again; the server sees nothing",
	function()
		local engine, players = boot({ "Casey", "Robin" })
		local road, grass = engine.workspace.Map.Ground.Road, engine.workspace.Map.Ground.Ground
		local puddle = tagged(engine, "Puddle")[1]
		setWeather(engine, "None")
		engine:run(1)
		local dry, dryGrass, small = road.Color, grass.Color, puddle.Size
		setWeather(engine, "Storm")
		near(road.Color.R / dry.R, WeatherConfig.Ground.Darkest, 0.03)
		near(road.Reflectance, WeatherConfig.Ground.Shine, 0.01)
		assert(grass.Color.G < dryGrass.G * 0.6)
		equal(grass.Reflectance, 0, "grass does not shine")
		assert(puddle.Size.Y > small.Y * 2.5 and puddle.Size.Z > small.Z * 2.5 and puddle.Size.X == small.X)
		setWeather(engine, "None")
		engine:run(1)
		near(road.Color.R, dry.R, 0.005)
		near(puddle.Size.Y, small.Y, 0.05)
		equal(#players, 2)
		assertClean(engine)
	end
)

case(
	"mirrors: every lamp stands in the wet ground between it and the eye, and none in the dry or indoors",
	function()
		local engine, players = boot({ "Casey" })
		local function images()
			local found = {}
			for _, beam in engine.workspace.Terrain:GetDescendants() do
				if beam.ClassName == "Beam" and beam.Name == "Mirror" and beam.Enabled then
					table.insert(found, beam)
				end
			end
			return found
		end
		setWeather(engine, "None")
		look(engine, players[1], 30, 88, 64, 62)
		equal(#images(), 0, "dry")
		setWeather(engine, "Storm")
		local camera = look(engine, players[1], 30, 88, 64, 62)
		assert(#images() > 0, "wet")
		for _, beam in images() do
			local a, b = beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition
			assert(math.abs(a.Y - 0.17) < 0.03 and math.abs(b.Y - 0.17) < 0.03, "on the ground")
			local eye = camera.CFrame.Position
			assert(
				((a - eye) * v(1, 0, 1)).Magnitude < ((b - eye) * v(1, 0, 1)).Magnitude,
				"away from the eye"
			)
			assert(beam.Transparency.Keypoints[2].Value >= WeatherConfig.Ground.MirrorTransparency - 0.01)
		end
		assert(#images() <= WeatherConfig.Ground.Mirrors)
		look(engine, players[1], 0, 8, 0, 60)
		equal(#images(), 0, "from inside the shop")
		look(engine, players[1], 20, 18.5, 64, 62)
		equal(#images(), 0, "through the window")
		assertClean(engine)
	end
)

case("trees: bend with the wind and stand still without it; their feet never move", function()
	local engine, players = boot({ "Casey" }, nil, nil, function(engine)
		Importer.import(engine)
	end)
	Play.place(players[1], 0, 80)
	local pine
	for _, part in tagged(engine, "Prop") do
		if part:GetAttribute("Prop") == "PineA" then
			pine = part:FindFirstChildOfClass("MeshPart")
			if pine and (pine.Position - v(0, 5, 80)).Magnitude < 200 then
				break
			end
		end
	end
	setWeather(engine, "None")
	local rest, tall = pine.CFrame, pine.Size.Y
	engine:run(1)
	assert((pine.CFrame.Position - rest.Position).Magnitude < 0.001, "not a breath")
	setWeather(engine, "Storm")
	local farthest = 0
	for _ = 1, 60 do
		engine:run(0.25)
		local bent = pine.CFrame * rest:Inverse() -- in the world
		local top, foot = rest.Position + v(0, tall / 2, 0), rest.Position - v(0, tall / 2, 0)
		local moved = (bent * top - top).Magnitude
		assert((bent * foot - foot).Magnitude < 0.05, "its foot moves")
		assert(moved < tall * math.sin(math.rad(2.6)), `the top moves by {moved}`)
		farthest = math.max(farthest, moved)
	end
	assert(farthest > 0.3, `the top moves by {farthest}`)
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(0.5)
	assert((pine.CFrame.Position - rest.Position).Magnitude < 0.001, "still with Reduced Motion")
	assertClean(engine)
end)

case("weeds: only those nearby move, since there are so many", function()
	local engine, players = boot({ "Casey" }, nil, nil, function(engine)
		Importer.import(engine)
	end)
	Play.place(players[1], -40, 50)
	setWeather(engine, "Storm")
	engine:run(3)
	local plants = {}
	for _, part in tagged(engine, "Prop") do
		local spec = WeatherConfig.Wind.Sway[part:GetAttribute("Prop")]
		local mesh = part:FindFirstChildOfClass("MeshPart")
		if spec and spec.Near and mesh then
			table.insert(plants, { part = part, mesh = mesh, near = spec.Near, was = mesh.CFrame })
		end
	end
	assert(#plants >= 40, `{#plants} weeds`)
	engine:run(1.5)
	local eye = engine:as(players[1], function()
		return engine.workspace.CurrentCamera.CFrame.Position
	end)
	local moving = 0
	for _, plant in plants do
		local distance = (plant.part.Position - eye).Magnitude
		local moved = (plant.mesh.CFrame.Position - plant.was.Position).Magnitude
		if distance > plant.near + 5 then
			equal(moved, 0, `{plant.part.Name}, {distance} studs away`)
		elseif distance < plant.near - 5 and moved > 0 then
			moving += 1
		end
	end
	assert(moving >= 5 and moving < #plants * 0.6, `{moving} of {#plants} move`)
	assertClean(engine)
end)

case(
	"highway: now and then one car, fewer at 3, the same for everybody, and never when he is there",
	function()
		local function count(hour: number): number
			local cars, last = 0, nil
			for t = 0, 7200 do
				local car, along, way = Traffic.at(1.7e9 + t, hour)
				if car then
					assert(math.abs(along) <= 600 and math.abs(way) == 1)
					if car ~= last then
						cars += 1
						last = car
					end
				end
			end
			return cars
		end
		local early, late = count(0), count(3)
		assert(early > 100 and early < 170, `{early} in two hours at midnight`)
		assert(late > 30 and late < early * 0.6, `{late} at 3`)

		local engine = boot({ "Casey" }, nil, nil, function(engine)
			Hear.import(engine)
		end)
		local function lights()
			return engine.workspace:FindFirstChild("HighwayCar")
		end
		local xs, seen = {}, 0
		for _ = 1, 700 do
			engine:run(0.2)
			if lights() then
				seen += 1
				table.insert(xs, lights().Head.CFrame.Position.X)
				assert(lights().Head.CFrame.Position.Z > 300)
			end
		end
		assert(seen > 20 and seen < 500, `{seen} of 700`)
		assert(math.min(table.unpack(xs)) < -400 and math.max(table.unpack(xs)) > 400, "all the way")
		assert(Hear.since(engine, 0, engine.players:GetPlayers()[1]).Highway, "never heard")
		Play.waitUntil(engine, 200, "a car", lights)
		engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Danger", "Watching")
		engine:run(0.3)
		equal(lights(), nil)
		assertClean(engine)
	end
)

case("test menu: shows any weather, and gives the night its own back", function()
	local engine, players = boot({ "Casey" })
	Play.command(engine, players[1], "Weather:Storm")
	equal(Play.state(engine, "TestWeather"), "Storm")
	Play.command(engine, players[1], "Weather:Own")
	equal(Play.state(engine, "TestWeather"), nil)
	equal(EffectConfig.Budget >= 420, true)
	assertClean(engine)
end)

Check.finish()
