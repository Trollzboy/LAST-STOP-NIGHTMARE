--[[
	Tests the light, the look of the picture and the effects: that everyone can see what they need, that nothing
	flashes, and what it all costs.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/light

	What a colour looks like on a real screen is worked out here with a rough copy of what Roblox does to it.
	It is good for comparing, not for judging beauty.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Flicker = require("../src/shared/Logic/Flicker")
local PowerSweep = require("../src/shared/Logic/PowerSweep")
local SettingConfig = require("../src/shared/Config/SettingConfig")
local Check = require("./check")
local Engine = require("./engine")
local Play = require("./play")
local load = require("./load")
local Mood = load("src/shared/Config/MoodConfig")
local LookConfig = load("src/shared/Config/LookConfig")
local EffectConfig = load("src/shared/Config/EffectConfig")
local Look = load("src/shared/Logic/Look")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, state, tagged, command = Play.boot, Play.state, Play.tagged, Play.command
local press, item, gui, waitUntil, assertClean =
	Play.press, Play.item, Play.gui, Play.waitUntil, Play.assertClean
local v, cf = roblox.Vector3.new, roblox.CFrame.new

local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
local function inMap(tag: string)
	local found = {}
	for _, instance in map:GetDescendants() do
		if instance:HasTag(tag) then
			table.insert(found, instance)
		end
	end
	return found
end

---------------------------------------------------------------- the look, by itself

-- The look at an hour in a place while these events are going on and this weather is at its worst, as
-- AtmosphereController adds it up.
local function lookAt(hour: number, place: string?, ...)
	local look = Look.at(Mood, hour)
	if place and LookConfig.Places[place] then
		Look.add(look, LookConfig.Places[place], 1)
	end
	for _, name in { ... } do
		Look.add(look, LookConfig.Moments[name] or LookConfig.Weather[name], 1)
	end
	return look
end

local function linear(c: number): number
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end
local function brightnessOf(color): number
	return 0.299 * linear(color.R) + 0.587 * linear(color.G) + 0.114 * linear(color.B)
end
-- From 0 (black) to 1: how bright a surface in this much light ends up on the screen.
local function shown(look, light: number, paint: number): number
	local x = light * paint * 2 ^ look.Lighting.ExposureCompensation
	x = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
	local s = if x <= 0.0031308 then x * 12.92 else 1.055 * x ^ (1 / 2.4) - 0.055
	return math.clamp((s - 0.5) * (1 + look.Grade.Contrast) + 0.5, 0, 1) * look.Grade.TintColor.G
end

local HOURS = { 0, 0.75, 1.5, 2.25, 3, 3.9, 4.75, 5.4, 6 }
local EVENTS = { "Blackout", "Hunted", "Down", "Hiding", "Camera" }
local WEATHERS = { {}, { "Fog" }, { "Rain" }, { "Rain", "Fog" } }
local PLACES = {}
for place in LookConfig.Places do
	table.insert(PLACES, place)
end

case("look: every hour, place and event has only things that exist, in the right order", function()
	local GROUPS = {
		Lighting = "Lighting",
		Atmosphere = "Atmosphere",
		Grade = "ColorCorrectionEffect",
		Glow = "BloomEffect",
		Focus = "DepthOfFieldEffect",
	}
	local db = roblox.getReflectionDatabase()
	local function checkChange(name: string, change)
		for group, values in change do
			if type(values) == "table" then
				assert(GROUPS[group], `{name}: {group}`)
				for property in values do
					assert(db:GetClass(GROUPS[group]).Properties[property], `{name}: no {group}.{property}`)
					assert(
						group == "Focus" or Mood[1][group][property] ~= nil,
						`{name}: {property} is not in MoodConfig`
					)
				end
			else
				assert(group == "Hour" or group == "In" or group == "Out", `{name}: {group}`)
			end
		end
	end
	for i, key in Mood do
		checkChange(`hour {key.Hour}`, key)
		assert(i == 1 or key.Hour > Mood[i - 1].Hour)
	end
	for name, change in LookConfig.Places do
		checkChange(name, change)
	end
	for name, change in LookConfig.Weather do
		checkChange(name, change)
	end
	for name, change in LookConfig.Moments do
		checkChange(name, change)
		assert(change.In and change.Out, name)
	end
	for _, zone in inMap("LightZone") do
		assert(LookConfig.Places[zone:GetAttribute("Place")], `{zone.Name}: unknown Place`)
	end
end)

case(
	"visible: a lit lamp's floor reads clearly at every hour, in every place and weather, whatever happens",
	function()
		local cases = {}
		for _, weather in WEATHERS do
			table.insert(cases, weather)
			for _, event in EVENTS do
				table.insert(cases, { event, table.unpack(weather) })
			end
		end
		for _, hour in HOURS do
			for _, place in PLACES do
				for _, events in cases do
					local look = lookAt(hour, place, table.unpack(events))
					local where = `{place} at {hour}, {table.concat(events, " and ")}`
					local dim, bright = shown(look, 0.3, 0.25), shown(look, 1.6, 0.5)
					assert(dim > 0.12, `{where}: a dim floor is {dim}`)
					assert(bright > dim + 0.2, `{where}: too flat, {dim} to {bright}`)
					assert(shown(look, 1, 0.8) < 0.985, `{where}: a white wall burns out`)
				end
			end
		end
	end
)

case("visible: no event makes the picture darker, and a blackout opens the eyes", function()
	for _, hour in HOURS do
		for _, place in PLACES do
			local before = shown(lookAt(hour, place), 0.2, 0.3)
			for _, event in EVENTS do
				local after = shown(lookAt(hour, place, event), 0.2, 0.3)
				assert(after > before * 0.85, `{event} in {place} at {hour}: {before} to {after}`)
			end
			assert(shown(lookAt(hour, place, "Blackout"), 0.2, 0.3) > before * 1.25, `{place} at {hour}`)
			-- The worst there is: everything at once.
			local worst = lookAt(hour, place, "Blackout", "Hunted")
			assert(shown(worst, 0.2, 0.3) > before, `{place} at {hour}: hunted in a blackout`)
		end
	end
end)

case("visible: outside, dark shapes stand out against the fog", function()
	for _, hour in HOURS do
		for _, place in { "Outside", "Yard" } do
			for _, weather in WEATHERS do
				local look = lookAt(hour, place, table.unpack(weather))
				local fog, shape =
					brightnessOf(look.Atmosphere.Color), 0.05 * brightnessOf(look.Lighting.OutdoorAmbient)
				assert(fog > shape * 6, `{place} at {hour}: fog {fog}, shape {shape}`)
				assert(look.Atmosphere.Density <= 0.62, `{place} at {hour}: nobody finds the way in this fog`)
			end
		end
	end
	assert(lookAt(3).Atmosphere.Density > lookAt(0).Atmosphere.Density + 0.08, "the fog comes in")
	assert(lookAt(3, "Store").Atmosphere.Density < lookAt(3).Atmosphere.Density - 0.1, "less of it indoors")
end)

case("look: walking anywhere never jumps, and places share what is between them", function()
	local boxes = {}
	for _, zone in inMap("LightZone") do
		table.insert(boxes, { place = zone:GetAttribute("Place"), at = zone.CFrame, half = zone.Size / 2 })
	end
	local function at(position)
		local weights, sum = Look.places(boxes, position, LookConfig.SoftEdge), 0
		local look = Look.at(Mood, 2)
		for place, weight in weights do
			sum += weight
			Look.add(look, LookConfig.Places[place], weight)
		end
		assert(sum <= 1.0001, `{sum} in all at {position}`)
		return look, weights
	end
	local routes = {
		{ v(0, 5, 50), v(0, 5, -40) }, -- pumps, store, hall, rear door, yard
		{ v(-23, 5, 4), v(-23, 5, -20) }, -- store to storage
		{ v(26, 5, 4), v(26, 5, -20) }, -- store to security
		{ v(-60, 5, 50), v(60, 5, 50) }, -- along the forecourt
		{ v(50, 5, 20), v(50, 5, -60) }, -- round the side
	}
	for _, route in routes do
		local length, last = (route[2] - route[1]).Magnitude, nil
		for step = 0, length / 0.25 do
			local look = at(route[1]:Lerp(route[2], step * 0.25 / length))
			if last then
				near(look.Lighting.ExposureCompensation, last.Lighting.ExposureCompensation, 0.05, "exposure")
				near(look.Atmosphere.Density, last.Atmosphere.Density, 0.012, "fog")
			end
			last = look
		end
	end
	local _, inside = at(v(0, 5, 8))
	equal(inside.Store, 1)
	equal(next(select(2, at(v(-60, 5, 60)))), nil, "nothing far from every box")

	-- What cannot blend changes once on the way through a door, and not while standing in it.
	local main, changes = "Store", 0
	for z = 200, -200, -1 do
		local new = Look.main(Look.places(boxes, v(3, 5, -8 + z / 20), LookConfig.SoftEdge), main)
		changes += if new == main then 0 else 1
		main = new
	end
	equal(main, "Back")
	equal(changes, 1)
	equal(Look.main({ Store = 0.5, Back = 0.5 }, "Back"), "Back")
	equal(Look.main({ Store = 0.5, Back = 0.5 }, "Store"), "Store")
	equal(Look.main({}, "Store"), "Outside")
end)

---------------------------------------------------------------- the lamps in the map

-- Rough light on a spot 1.5 studs above the floor, from the lamps that burn. Walls block all of them.
local walls = {}
for _, part in map:GetDescendants() do
	if part:IsA("BasePart") and part.CanCollide and part.Transparency < 0.5 then
		local s = part.Size
		if
			math.max(s.X, s.Y, s.Z) > 5
			and s.Y > 0.6
			and part.Name ~= "LampPost"
			and part.Name ~= "LightFixture"
		then
			table.insert(walls, { inverse = part.CFrame:Inverse(), half = s / 2 })
		end
	end
end
local function isBlocked(from, to): boolean
	for _, wall in walls do
		local a, b = wall.inverse * from, wall.inverse * to
		local low, high = 0.02, 0.98
		for _, axis in { "X", "Y", "Z" } do
			local start, way, half = a[axis], b[axis] - a[axis], wall.half[axis]
			if math.abs(way) < 1e-6 then
				if math.abs(start) > half then
					high = -1
				end
			else
				local t1, t2 = (-half - start) / way, (half - start) / way
				low, high = math.max(low, math.min(t1, t2)), math.min(high, math.max(t1, t2))
			end
		end
		if low <= high then
			return true
		end
	end
	return false
end
local function lampsThatBurn(hasPower: boolean)
	local lamps = {}
	for _, light in map:GetDescendants() do
		if light:IsA("Light") then
			local part = if light.Parent:IsA("Attachment") then light.Parent.Parent else light.Parent
			if not part:HasTag(if hasPower then "EmergencyLight" else "PowerLight") then
				local cframe = if light.Parent:IsA("Attachment")
					then part.CFrame * light.Parent.CFrame
					else part.CFrame
				table.insert(lamps, { at = cframe.Position, light = light, isSpot = light:IsA("SpotLight") })
			end
		end
	end
	return lamps
end
local function lightOn(position, lamps): number
	local sum = 0
	for _, lamp in lamps do
		local way = lamp.at - position
		local distance, light = way.Magnitude, lamp.light
		if distance < light.Range then
			local amount = (1 - (distance / light.Range) ^ 2) ^ 2
				* light.Brightness
				* brightnessOf(light.Color)
			amount *= 0.4 + 0.6 * math.max(way.Unit.Y, 0)
			if lamp.isSpot and way.Unit.Y < math.cos(math.rad(light.Angle / 2)) then
				amount = 0
			end
			if amount > 0.002 and not isBlocked(lamp.at, position) then
				sum += amount
			end
		end
	end
	return sum
end
-- The light on the free floor of an area: what all but the darkest tenth of it has, and the mean.
local function survey(low, high, lamps): (number, number)
	local all, sum = {}, 0
	for x = low[1], high[1], 3 do
		for z = low[2], high[2], 3 do
			local here = v(x, 1.5, z)
			local isFree = true
			for _, wall in walls do
				local p = wall.inverse * here
				if
					math.abs(p.X) < wall.half.X + 0.3
					and math.abs(p.Y) < wall.half.Y
					and math.abs(p.Z) < wall.half.Z + 0.3
				then
					isFree = false
				end
			end
			if isFree then
				local light = lightOn(here, lamps)
				sum += light
				table.insert(all, light)
			end
		end
	end
	table.sort(all)
	return all[math.ceil(#all / 10)], sum / #all
end

case("lamps: no dark holes where people work, and the store is not outshone", function()
	local lamps = lampsThatBurn(true)
	local means = {}
	for name, area in
		{
			-- low corner, high corner, least for all but a tenth, least mean. The store was brighter once
			-- (0.1 and 0.35), and nobody was afraid in it. Two tubes are nearly dead, and players have flashlights
			Store = { { -34, -6 }, { 34, 18 }, 0.06, 0.2 },
			Hall = { { -8, -24 }, { 14, -10 }, 0.04, 0.14 },
			Storage = { { -34, -24 }, { -12, -10 }, 0.04, 0.12 },
			Security = { { 18, -24 }, { 34, -10 }, 0.02, 0.08 },
			Pumps = { { -6, 38 }, { 30, 58 }, 0.25, 0.6 },
			Lobby = { { -16, -430 }, { 16, -410 }, 0.05, 0.25 },
		}
	do
		local dark, mean = survey(area[1], area[2], lamps)
		means[name] = mean
		assert(dark >= area[3], `{name}: a tenth of it has less than {dark}`)
		assert(mean >= area[4], `{name}: {mean} on average`)
	end
	assert(
		means.Pumps < means.Store * 3.2,
		`the pumps are {means.Pumps / means.Store} times as bright as the store`
	)
	assert(means.Store > means.Hall * 1.1 and means.Hall > means.Storage, "darker the farther back you go")
end)

case("lamps: in a blackout the red lamps show the way to the generator", function()
	local lamps = lampsThatBurn(false)
	local generator = inMap("Generator")[1].CFrame.Position
	-- From the front door through the store and the hall to the generator.
	for _, spot in
		{ { 0, 16 }, { 0, 6 }, { 3, -4 }, { 3, -12 }, { 7, -17 }, { generator.X - 4, generator.Z + 2 } }
	do
		local light = lightOn(v(spot[1], 1.5, spot[2]), lamps)
		assert(light > 0.05, `only {light} at {spot[1]}, {spot[2]}`)
		local seen = shown(lookAt(3, if spot[2] > -8 then "Store" else "Back", "Blackout"), light, 0.3)
		assert(seen > 0.06, `the floor at {spot[1]}, {spot[2]} is shown as {seen}`)
	end
end)

case("lamps: each place has its own, at most four with shadows, taken in turn", function()
	local counts = {}
	for _, fixture in inMap("PlaceShadow") do
		assert(fixture.CastShadow == false, "or it would stand in its own light")
		for name, order in fixture:GetAttributes() do
			local place = name:match("^Shadow(%a+)$")
			if place then
				assert(place == "Outside" or LookConfig.Places[place], `{name}: no such place`)
				counts[place] = counts[place] or {}
				assert(not counts[place][order], `{place} has two lamps numbered {order}`)
				counts[place][order] = true
			end
		end
	end
	for _, place in PLACES do
		assert(counts[place], `no shadows in {place}`)
		for i in counts[place] do
			assert(
				i >= 1 and i <= 4 and (i == 1 or counts[place][i - 1]),
				`{place} skips a number before {i}`
			)
		end
	end
end)

---------------------------------------------------------------- power, without flashes

case("power: lamps die one after another towards the generator, and none ever blinks", function()
	for _, hasPower in { true, false } do
		for far = 0, 1, 0.1 do
			local last = if hasPower then 0 else 1
			for since = 0, PowerSweep.Seconds + 0.1, 0.02 do
				local level = PowerSweep.lamp(far, hasPower, since)
				assert(level >= 0 and level <= 1)
				assert(if hasPower then level >= last else level <= last, "a lamp only goes one way")
				last = level
			end
			equal(last, if hasPower then 1 else 0)
		end
		equal(PowerSweep.emergency(hasPower, PowerSweep.Seconds + 0.1), if hasPower then 0 else 1)
		equal(PowerSweep.lamp(0.5, hasPower, math.huge), if hasPower then 1 else 0, "for whoever joins later")
	end
	assert(PowerSweep.lamp(1, false, 0.3) < 0.1 and PowerSweep.lamp(0, false, 0.3) == 1, "far lamps go first")
	assert(
		PowerSweep.lamp(0, true, 0.3) > 0.4 and PowerSweep.lamp(1, true, 0.3) == 0,
		"near lamps come back first"
	)
end)

-- Every lamp's brightness, 10 times a second, while `during` runs.
local function record(engine, seconds: number): { [any]: { number } }
	local levels = {}
	for _ = 1, seconds * 10 do
		engine:run(0.1)
		for _, tag in { "PowerLight", "EmergencyLight", "FlickerLight", "LampBeam" } do
			for _, part in tagged(engine, tag) do
				local light = part:FindFirstChildWhichIsA("Light")
				if light then
					levels[light] = levels[light] or {}
					table.insert(levels[light], if light.Enabled then light.Brightness else 0)
				end
			end
		end
	end
	return levels
end
-- The most times in any one second that a lamp goes clearly darker and then clearly brighter again.
local function mostFlashes(levels: { number }): number
	local step = 0
	for _, level in levels do
		step = math.max(step, level * 0.1)
	end
	local flashes, most = {}, 0
	local isFalling, turn = false, levels[1] -- the brightest or darkest since the last turn
	for i, level in levels do
		if isFalling then
			turn = math.min(turn, level)
			if level > turn + step then
				isFalling, turn = false, level
				table.insert(flashes, i)
			end
		else
			turn = math.max(turn, level)
			if level < turn - step then
				isFalling, turn = true, level
			end
		end
		while #flashes > 0 and flashes[1] <= i - 10 do
			table.remove(flashes, 1)
		end
		most = math.max(most, #flashes)
	end
	return most
end

case("no lamp flashes more than twice a second, through a blackout and a hunt", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	Play.place(p, 0, 6)
	command(engine, p, "Event:Attendant")
	local worst = 0
	local function watch(seconds: number)
		for light, levels in record(engine, seconds) do
			local flashes = mostFlashes(levels)
			assert(flashes <= 2, `{light:GetFullName()} flashes {flashes} times in a second`)
			worst = math.max(worst, flashes)
		end
	end
	watch(16)
	command(engine, p, "Event:Blackout")
	watch(20)
	Play.place(p, 8, -20)
	Play.trigger(engine, tagged(engine, "Generator")[1], p)
	watch(12)
	equal(mostFlashes({ 1, 0.2, 1, 0.2, 1, 0.2, 1 }), 3, "the test itself can count")
	assertClean(engine)
end)

---------------------------------------------------------------- in the game

local function closeTo(a, b): boolean
	if typeof(a) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.012
	end
	return math.abs(a - b) < math.max(0.01, math.abs(b) * 0.01)
end
local function assertLook(engine, look, label: string)
	local lighting = engine.game:GetService("Lighting")
	for group, values in look do
		local target = if group == "Lighting" then lighting else lighting:FindFirstChild(group)
		for property, value in values do
			assert(closeTo(target[property], value), `{label}: {property} is {target[property]}, not {value}`)
		end
	end
end
local function inTheLobby()
	math.randomseed(3)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine:startServer()
	local player = engine:join("Casey", 1)
	engine:run(1)
	return engine, player
end
-- In front of the counter: the lamps of the station burn only while the camera is there.
local function atTheStation()
	local engine, player = inTheLobby()
	player.Character.HumanoidRootPart.CFrame = cf(0, 3.5, 6)
	engine.workspace.CurrentCamera.CFrame = cf(0, 5, 6)
	engine:run(0.3)
	return engine, player
end
-- These look at the hour, the places and the events alone. tests/weather has the weather.
local function noWeather(engine)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("TestWeather", "None")
	engine:run(0.2)
end
local function setPower(engine, isOn: boolean)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("Power", isOn)
end

case("look: saved as midnight; the lobby has its own; the night thickens; dawn is warm; and back", function()
	local engine = Engine.new("build/LastStop.rbxl")
	assertLook(engine, Look.at(Mood, 0), "as saved in the place")
	local lighting = engine.game:GetService("Lighting")
	equal(lighting.LightingStyle, roblox.Enum.LightingStyle.Realistic)
	local shift, players = boot({ "Casey" }, 60)
	noWeather(shift)
	lighting = shift.game:GetService("Lighting")
	Play.place(players[1], -60, 60)
	waitUntil(shift, 60, "3 o'clock", function()
		return lighting.ClockTime >= 3
	end)
	shift:run(0.6)
	assert(lighting.Atmosphere.Density > Mood[1].Atmosphere.Density + 0.08, "fog thickens")
	waitUntil(shift, 60, "results", function()
		return state(shift, "State") == "Results"
	end)
	shift:run(1)
	assert(lighting.OutdoorAmbient.R > Mood[1].Lighting.OutdoorAmbient.R * 1.6, "dawn is brighter")
	waitUntil(shift, 40, "the lobby", function()
		return state(shift, "State") == "Lobby"
	end)
	shift:run(2)
	assertLook(shift, lookAt(0, "Lobby"), "back in the lobby")
	assertClean(shift)
end)

case("look: each place, a blackout, being hunted, being down, hiding and the cameras", function()
	local engine, players = boot({ "Casey" })
	noWeather(engine)
	local p = players[1]
	local lighting = engine.game:GetService("Lighting")
	local function hour(): number
		return lighting.ClockTime
	end
	for place, at in
		{
			Store = { 0, 6 },
			Back = { 2, -17 },
			Security = { 26, -17 },
			Canopy = { 12, 52 },
			Yard = { 10, -50 },
			Outside = { -60, 60 },
		}
	do
		Play.place(p, at[1], at[2])
		engine:run(0.6)
		assertLook(engine, lookAt(hour(), place), place)
	end
	Play.place(p, 0, 6)
	setPower(engine, false)
	engine:run(1)
	local from = lookAt(hour(), "Store").Lighting.ExposureCompensation
	local to = lookAt(hour(), "Store", "Blackout").Lighting.ExposureCompensation
	local share = (lighting.ExposureCompensation - from) / (to - from)
	assert(share > 0.05 and share < 0.6, `after one second the eyes are {share} used to the dark`)
	engine:run(5)
	assertLook(engine, lookAt(hour(), "Store", "Blackout"), "eyes used to the dark")
	setPower(engine, true)
	engine:run(2)
	p:SetAttribute("Hunted", true)
	engine:run(1)
	assertLook(engine, lookAt(hour(), "Store", "Hunted"), "hunted")
	p:SetAttribute("Downed", engine.time + 100)
	engine:run(3)
	assertLook(engine, lookAt(hour(), "Store", "Down"), "down")
	p:SetAttribute("Downed", nil)
	p:SetAttribute("Hunted", nil)
	engine:run(3)
	assertLook(engine, lookAt(hour(), "Store"), "over")

	local console = tagged(engine, "SecurityConsole")[1]
	Play.place(p, console.Position.X, console.Position.Z + 3)
	Play.trigger(engine, console, p)
	engine:run(0.6)
	assert(gui(p, "Cameras").Enabled)
	assertLook(engine, lookAt(hour(), "Store", "Camera"), "camera 1 is in the store")
	press(engine, item(p, "Cameras", "Close"))
	engine:run(0.6)
	assertLook(engine, lookAt(hour(), "Security"), "after the cameras")

	local spot = tagged(engine, "HidingSpot")[1]
	Play.place(p, spot.Position.X + 2, spot.Position.Z + 2)
	Play.trigger(engine, spot, p)
	engine:run(2)
	assert(p:GetAttribute("Hiding"))
	local place = "Back"
	for _, zone in tagged(engine, "LightZone") do
		local at = zone.CFrame:PointToObjectSpace(engine.workspace.CurrentCamera.CFrame.Position)
		local half = zone.Size / 2
		if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then
			place = zone:GetAttribute("Place")
		end
	end
	assertLook(engine, lookAt(hour(), place, "Hiding"), "hiding")
	assertClean(engine)
end)

case("look: only the title has the soft background of a film camera", function()
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("SkipTitle", false)
	engine:startServer()
	local p = engine:join("Casey", 1)
	noWeather(engine)
	engine:run(4)
	local focus = engine.game:GetService("Lighting").Focus
	assert(gui(p, "TitleScreen"))
	equal(focus.Enabled, true)
	near(focus.FarIntensity, LookConfig.Moments.Title.Focus.FarIntensity, 0.001)
	press(engine, item(p, "TitleScreen", "Options"))
	assert(gui(p, "Options").Enabled, "the options open here too")
	press(engine, item(p, "Options", "Close"))
	press(engine, item(p, "TitleScreen", "Start"))
	engine:run(3)
	assert(not gui(p, "TitleScreen"))
	equal(focus.Enabled, false)
	assertLook(engine, lookAt(0, "Lobby"), "the lobby")
	assertClean(engine)
end)

case("look: faulty lights dip and recover together, and stay steady with reduced motion", function()
	local engine = atTheStation()
	local parts = tagged(engine, "FlickerLight")
	local normal = {}
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(0.2)
	for _, part in parts do
		local light = part:FindFirstChildOfClass("SpotLight") or part:FindFirstChildOfClass("PointLight")
		normal[part] = { light = light, brightness = light.Brightness, color = part.Color }
	end
	engine.game:GetService("GuiService").ReducedMotionEnabled = false
	local function countDips(seconds: number): (number, { [any]: boolean })
		local dips, which = 0, {}
		for _ = 1, seconds / 0.1 do
			engine:run(0.1)
			for part, was in normal do
				-- An old tube is always a little weaker, but only a dip is dark.
				local dimmed = was.light.Brightness < was.brightness * 0.5
				-- Half way to the grey of a tube without power, or further.
				local isGrey = was.color.R - part.Color.R > (was.color.R - 46 / 255) * 0.5
				equal(dimmed, isGrey, "the tube and its light go together")
				if dimmed then
					dips += 1
					which[part] = true
				end
			end
		end
		return dips, which
	end
	local dips, which = countDips(240)
	assert(dips > 0)
	for part in normal do
		assert(which[part], `{part:GetFullName()} never flickered`)
	end
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(0.2)
	equal((countDips(120)), 0, "steady")
	for _, was in normal do
		assert(closeTo(was.light.Brightness, was.brightness), "left at full brightness")
	end
	assertClean(engine)
end)

case("lamps: go out from the far end, the red ones follow, and all come back", function()
	local engine = atTheStation()
	local function level(x: number, z: number): number
		for _, part in tagged(engine, "PowerLight") do
			if part.Name == "LightFixture" and (part.Position - v(x, part.Position.Y, z)).Magnitude < 1 then
				local light = part:FindFirstChildWhichIsA("Light")
				return if light.Enabled then light.Brightness else 0
			end
		end
		error("no such lamp")
	end
	local red = tagged(engine, "EmergencyLight")[1].PointLight
	local canopy, hall = level(2, 55), level(3, -17)
	setPower(engine, false)
	engine:run(0.4)
	equal(level(2, 55), 0, "the canopy first")
	assert(level(3, -17) > 0 and not red.Enabled, "the hall is still lit")
	engine:run(PowerSweep.Seconds)
	equal(level(3, -17), 0)
	assert(red.Enabled and red.Brightness > 0.5)
	setPower(engine, true)
	engine:run(0.4)
	assert(level(3, -17) > 0 and level(2, 55) == 0, "back from the generator outwards")
	engine:run(PowerSweep.Seconds)
	near(level(2, 55), canopy, canopy * 0.18, "as before: an old tube is never quite the same")
	assert(level(3, -17) > hall * 0.15)
	equal(red.Enabled, false)
	assertClean(engine)
end)

case("lamps: only those near the camera burn, the station's or the lobby's", function()
	local engine, player = inTheLobby()
	local function burning(): (number, number)
		local station, lobby = 0, 0
		for _, light in engine.workspace.Map:GetDescendants() do
			if not light:IsA("Light") then
				continue
			end
			local part = if light.Parent:IsA("Attachment") then light.Parent.Parent else light.Parent
			if table.find({ "BarrierLamp", "ShedLanternGlass", "ShelterLamp" }, part.Name) then
				continue -- three weak ones without the station's power: nothing switches them
			end
			if light.Enabled and light.Brightness > 0.01 then
				if part.CFrame.Position.Z < -300 then
					lobby += 1
				else
					station += 1
				end
			end
		end
		return station, lobby
	end
	engine:run(0.3)
	local station, lobby = burning()
	equal(station, 0, "burn for nobody")
	assert(lobby >= 2, lobby)
	player.Character.HumanoidRootPart.CFrame = cf(0, 3.5, 6)
	engine.workspace.CurrentCamera.CFrame = cf(0, 5, 6)
	engine:run(0.3)
	station, lobby = burning()
	assert(station >= 20 and station <= 30, `{station} lamps at once`)
	equal(lobby, 0, "burn for nobody")
	assertClean(engine)
end)

case("shadows: follow the player from place to place, never more than four", function()
	local engine, players = boot({ "Casey" })
	local function withShadows(): { [string]: boolean }
		local count, names = 0, {}
		for _, light in engine.workspace.Map:GetDescendants() do
			if light:IsA("Light") and light.Shadows then
				count += 1
				names[`{math.round(light.Parent.Position.X)},{math.round(light.Parent.Position.Z)}`] = true
			end
		end
		assert(count <= 4, `{count} lamps with shadows`)
		assert(count > 0, "no shadows at all")
		return names
	end
	for lamp, at in
		{
			["28,13"] = { 0, 8 },
			["3,-17"] = { 2, -17 },
			["26,-17"] = { 26, -17 },
			["2,41"] = { 12, 52 },
			["3,-28"] = { 10, -50 },
		}
	do
		Play.place(players[1], at[1], at[2])
		engine:run(0.3)
		assert(withShadows()[lamp], `the lamp at {lamp} has no shadow for someone at {at[1]}, {at[2]}`)
	end
	assertClean(engine)
end)

case("the Attendant: lamps sink near him, slowly and not too far, and he brings his own dark", function()
	local engine, players = boot({ "Casey" })
	command(engine, players[1], "Event:Attendant")
	local body = waitUntil(engine, 15, "him", function()
		return tagged(engine, "Attendant")[1]
	end)
	local lamp
	for _, part in tagged(engine, "PowerLight") do
		if
			part.Name == "LightFixture"
			and math.abs(part.Position.X - 28) < 1
			and math.abs(part.Position.Z - 13) < 1
		then
			lamp = part.PointLight
		end
	end
	local normal, last, lowest = lamp.Brightness, lamp.Brightness, math.huge
	engine.frozen = true
	-- He walks where he wants to, so the lamp comes to him.
	for _ = 1, 20 do
		lamp.Parent.CFrame = body.HumanoidRootPart.CFrame * roblox.CFrame.new(0, 6, 0)
		engine:run(0.1)
		assert(math.abs(lamp.Brightness - last) <= normal * 0.1, "too sudden")
		last, lowest = lamp.Brightness, math.min(lowest, lamp.Brightness)
	end
	assert(lowest < normal * 0.7, `only down to {lowest / normal}`)
	assert(lowest >= normal * (EffectConfig.Dread.Lowest - 0.01), "never dark")
	assert(body.UpperTorso.Dread.Enabled)

	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(3)
	near(lamp.Brightness, normal, 0.02, "steady with reduced motion")
	equal(body.UpperTorso.Dread.Enabled, false)
end)

---------------------------------------------------------------- effects

local function emitters(engine)
	local found = {}
	for _, instance in engine.workspace:GetDescendants() do
		if instance:IsA("ParticleEmitter") then
			table.insert(found, instance)
		end
	end
	return found
end
-- The most particles there can be at once from the emitters that run.
local function particles(engine): number
	local sum = 0
	for _, emitter in emitters(engine) do
		sum += if emitter.Enabled then emitter.Rate * emitter.Lifetime.Max else 0
	end
	for _, puff in engine.puffs do
		sum += if engine.time - puff.at < puff.emitter.Lifetime.Max then puff.count else 0
	end
	return sum
end
local function runsAny(engine, name: string): boolean
	for _, emitter in emitters(engine) do
		if emitter.Name == name and emitter.Enabled then
			return true
		end
	end
	return false
end

case(
	"effects: the most there can be is within the budget, whatever the weather, and a phone gets half",
	function()
		local WeatherConfig = load("src/shared/Config/WeatherConfig")
		local engine, players = boot({ "Casey" }, 200)
		local most, worst = 0, ""
		for name in WeatherConfig.Plans do -- in the thickest fog and the heaviest rain, with cars coming and going
			engine.game:GetService("ReplicatedStorage").GameState:SetAttribute("TestWeather", name)
			for place, at in { Lot = v(12, 0, 40), Road = v(20, 0, 80), Yard = v(10, 0, -40) } do
				Play.place(players[1], at.X, at.Z)
				engine:run(2)
				local count = particles(engine)
				if count > most then
					most, worst = count, `{name}, {place}`
				end
			end
		end
		assert(most > 200, `only {most}: is anything there?`)
		-- What did not happen on this night: two cars leaving, a blackout and the Attendant at once.
		local extra = 0
		extra += 4 * EffectConfig.Breath.Puffs -- the whole crew breathes out
		for name, count in { Exhaust = 2, Smoke = 1, Dread = 1, Steam = 1 } do
			extra += EffectConfig.Emitters[name].Rate * EffectConfig.Emitters[name].Lifetime.Max * count
		end
		print(`        ({math.round(most)} particles in {worst}, {math.round(most + extra)} at worst)`)
		assert(most + extra <= EffectConfig.Budget, `{most + extra} particles`)

		local phone = Engine.new("build/LastStop.rbxl")
		local input = phone.game:GetService("UserInputService")
		input.TouchEnabled, input.KeyboardEnabled = true, false
		phone:startServer()
		phone:join("Robin", 1)
		noWeather(phone)
		phone:run(1)
		for _, emitter in emitters(phone) do
			local spec = EffectConfig.Emitters[emitter.Name]
			if spec.Rate > 0 then
				local isMist = emitter.Name == "Mist" or emitter.Name == "Bank"
				local share = if isMist
					then EffectConfig.MistByHour[1].Share * EffectConfig.MistInClear
					else 1
				near(emitter.Rate, spec.Rate * share * EffectConfig.PhoneShare, 0.01, emitter.Name)
			end
		end
		assertClean(engine)
	end
)

case("effects: only near ones run; Fewer and Reduced Motion stop all that moves, the beams stay", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	Play.place(p, 0, 6)
	engine:run(1)
	assert(runsAny(engine, "Dust") and runsAny(engine, "Mist") and runsAny(engine, "Moths"))
	equal(engine.workspace.Map.AirZones.DustLobby.Dust.Enabled, false, "the lobby is far away")
	local function beams(): number
		local count = 0
		for _, instance in engine.workspace.Map:GetDescendants() do
			count += if instance:IsA("Beam") and instance.Enabled then 1 else 0
		end
		return count
	end
	equal(beams(), 7)
	press(engine, item(p, "Dock", "Options"))
	press(engine, item(p, "Options", "Effects").Choices.Choice2)
	equal(particles(engine), 0)
	equal(beams(), 7)
	press(engine, item(p, "Options", "Effects").Choices.Choice1)
	assert(particles(engine) > 50)
	engine.game:GetService("GuiService").ReducedMotionEnabled = true
	engine:run(1)
	equal(particles(engine), 0)
	engine.game:GetService("GuiService").ReducedMotionEnabled = false

	setPower(engine, false)
	engine:run(PowerSweep.Seconds + 0.2)
	equal(beams(), 2, "only the lamps by the road burn")
	assert(runsAny(engine, "Smoke"), "smoke marks the generator")
	setPower(engine, true)
	engine:run(PowerSweep.Seconds + 0.2)
	equal(beams(), 7)
	equal(runsAny(engine, "Smoke"), false)
	assertClean(engine)
end)

case("effects: a car lights the fog and smokes while it moves; the dark car gives nothing away", function()
	local engine, players = boot({ "Casey" })
	local car = waitUntil(engine, 200, "a car", function()
		return tagged(engine, "Vehicle")[1]
	end)
	engine:run(0.6)
	local headlights = 0
	for _, instance in car:GetDescendants() do
		headlights += if instance:IsA("Beam") then 1 else 0
	end
	equal(headlights, 2)
	assert(car.Chassis.Pipe.Exhaust.Enabled, "it is driving")
	waitUntil(engine, 30, "it to stand still", function()
		return not car.Chassis.Pipe.Exhaust.Enabled
	end)
	assert(car.Parent, "it is still there")

	command(engine, players[1], "Event:DarkCar")
	local dark = waitUntil(engine, 40, "the dark car", function()
		for _, other in tagged(engine, "Vehicle") do
			local lamp = other:FindFirstChild("Headlight")
			if lamp and not lamp:FindFirstChildOfClass("SpotLight") then
				return other
			end
		end
		return nil
	end)
	engine:run(1)
	for _, instance in dark:GetDescendants() do
		assert(not instance:IsA("Beam") and not instance:IsA("ParticleEmitter"), instance.Name)
	end
	assertClean(engine)
end)

---------------------------------------------------------------- options

case("options: brightness counts at once, is saved, and is there on the next visit", function()
	local engine, p = inTheLobby()
	local lighting = engine.game:GetService("Lighting")
	local normal = lighting.ExposureCompensation
	press(engine, item(p, "Dock", "Options"))
	assert(gui(p, "Options").Enabled)
	equal(gui(p, "OptionsShade").Shade.BackgroundTransparency, 1, "the world behind it is not dimmed")
	local choices = item(p, "Options", "Brightness").Choices
	equal(choices.Choice2:GetAttribute("Kind"), "Selected")
	for choice, steps in { [4] = 2, [1] = -1, [3] = 1 } do
		press(engine, choices[`Choice{choice}`])
		near(lighting.ExposureCompensation, normal + steps * LookConfig.BrightnessStep, 0.01)
		equal(choices[`Choice{choice}`]:GetAttribute("Kind"), "Selected")
		equal(choices.Choice2:GetAttribute("Kind"), "Secondary")
		engine:run(1)
	end
	press(engine, choices.Choice3)
	engine:run(1)
	engine:leave(p)
	engine:run(5)

	local again = engine:join("Casey", 1)
	engine:run(2)
	near(lighting.ExposureCompensation, normal + LookConfig.BrightnessStep, 0.01, "as they left it")
	press(engine, item(again, "Dock", "Options"))
	equal(item(again, "Options", "Brightness").Choices.Choice3:GetAttribute("Kind"), "Selected")
	assertClean(engine)
end)

case("options: the server keeps only choices that exist", function()
	local engine, p = inTheLobby()
	engine:run(2)
	local seen = nil
	engine:asClient(p, function()
		Play.remote(engine, "Progress").OnClientEvent:Connect(function(view)
			seen = view.profile.settings
		end)
	end)
	for _, bad in
		{ { "Coins", 1 }, { "Brightness", 9 }, { "Brightness", 1.5 }, { "Brightness", 0 }, { 3, "x" } }
	do
		Play.send(engine, p, "SaveSetting", bad[1], bad[2])
		engine:run(1)
	end
	equal(seen, nil, "nothing was saved")
	Play.send(engine, p, "SaveSetting", "Effects", 2)
	engine:run(1)
	equal(seen.Effects, 2)
	for _, setting in SettingConfig do
		assert(setting.Choices[setting.Default], setting.Id)
	end
	equal(SettingConfig[1].Default, 2, "AtmosphereController counts from here")
	assertClean(engine)
end)

Check.finish()
