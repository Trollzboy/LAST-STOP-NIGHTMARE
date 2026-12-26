--[[
	Tests what is heard: that it fits the place and the moment, gives nothing away, does not repeat itself, and
	never tells anything that the screen does not.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/sound

	Nothing can listen here. How loud the mix is: tools/audio/listen and tools/audio/mix.py.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local AnomalyConfig = require("../src/shared/Config/AnomalyConfig")
local EventConfig = require("../src/shared/Config/EventConfig")
local SoundConfig = require("../src/shared/Config/SoundConfig")
local SoundIds = require("../src/shared/Config/SoundIds")
local SettingConfig = require("../src/shared/Config/SettingConfig")
local Ambience = require("../src/shared/Logic/Ambience")
local Pulse = require("../src/shared/Logic/Pulse")
local Rooms = require("../src/shared/Logic/Rooms")
local SoundBag = require("../src/shared/Logic/SoundBag")
local StepBeat = require("../src/shared/Logic/StepBeat")
local Check = require("./check")
local Engine = require("./engine")
local Hear = require("./hear")
local Play = require("./play")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, state, tagged, command, place = Play.boot, Play.state, Play.tagged, Play.command, Play.place
local item, gui, trigger, waitUntil, assertClean =
	Play.item, Play.gui, Play.trigger, Play.waitUntil, Play.assertClean
local v = roblox.Vector3.new

local function dice(seed: number): () -> number
	local x = seed
	return function()
		x = (x * 16807) % 2147483647
		return x / 2147483647
	end
end

local function bootHearing(names: { string }, night: number?, prepare: ((any) -> ())?)
	return boot(names, 1080, night, function(engine)
		Hear.import(engine)
		engine.draws = true -- the steps follow the legs
		if prepare then
			prepare(engine)
		end
	end)
end

-- The sounds that a player hears going on right now: { [file] = { volume, sound } }, the loudest of each.
local function goingOn(engine, player): { [string]: number }
	local found = {}
	for _, start in engine.heard do
		local sound = start.sound
		if start.owner == player and sound.Parent and sound.Looped and sound.IsPlaying then
			found[start.file] = math.max(found[start.file] or 0, sound.Volume)
		end
	end
	return found
end

local CALM = { Rain = 0, Wind = 0.2, Wet = 0 }
-- Files the user still has to upload (docs/SOUND.md). Until then what is in them stays silent.
local NOT_YET = { NightSounds = true }

local function heardSince(engine, from: number, player, file: string): { any }
	local found = {}
	for _, start in engine.heard do
		if start.at >= from and start.owner == player and start.file:gsub("%d$", "") == file then
			table.insert(found, start)
		end
	end
	return found
end

local function choose(engine, player, id: string, choice: number)
	engine:asClient(player, function()
		local client = engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		engine:require(client.Settings).choose(id, choice)
	end)
end

---------------------------------------------------------------- files and settings

case("every sound has its files, and every file has a use", function()
	local used = {}
	for name, spec in SoundConfig.Sounds do
		assert(SoundConfig.Groups[spec.Group], name)
		assert((spec.Near == nil) == (spec.Far == nil), name)
		assert(not spec.Near or spec.Far > spec.Near, name)
		assert(spec.Level <= 1, `{name} is louder than its file`)
		assert(not spec.Loop or not spec.Near, `{name}: Loop is for what is heard everywhere`)
		if spec.Until then
			assert(
				Hear.Levels[spec.Until] and Hear.Levels[spec.Until].loop == Hear.Levels[spec.Files[1]].loop,
				name
			)
			used[spec.Until] = true
		end
		for _, file in spec.Files do
			assert(Hear.Levels[file], `{name}: assets/audio has no {file}`)
			used[file] = true
			local isEndless = spec.Loop or Hear.Levels[file].loop
			equal(Hear.Levels[file].loop, isEndless == true, file)
			-- A sound with a place must be mono: Roblox does not turn stereo to where it comes from.
			assert(not spec.Near or not Hear.Levels[file].stereo, `{file} is stereo`)
		end
	end
	local count = 0
	for file, level in Hear.Levels do
		if level.file then
			used[level.file] = true
			local region, whole = SoundConfig.Regions[file], Hear.Levels[level.file]
			equal(region.File, level.file, file)
			near(region.From, level.from, 0.001, file)
			near(region.To - region.From, level.seconds, 0.001, file)
			assert(region.To < whole.seconds, `{file} ends after its file`)
			assert(not whole.stereo, "most of its parts have a place")
			for other, one in SoundConfig.Regions do
				local isApart = one.From > region.To + 0.2 or one.To < region.From - 0.2
				assert(other == file or one.File ~= region.File or isApart, `{file} runs into {other}`)
			end
		end
	end
	for file, level in Hear.Levels do
		assert(used[file], `{file} is never heard`)
		if not level.file then
			assert(fs.isFile(`assets/audio/{file}.ogg`), file)
			count += 1
		end
	end
	for file in SoundConfig.Regions do
		assert(Hear.Levels[file], file)
	end
	for _, entry in fs.readDir("assets/audio") do
		local file = entry:match("^(.*)%.ogg$")
		assert(not file or Hear.Levels[file], entry)
	end
	assert(count <= 100, "an account without ID can upload 100 in 30 days")
end)

case("every warning has a sound, and what changes the mix is within limits", function()
	for name, event in EventConfig.Events do
		if event.Warning then
			local spec = SoundConfig.Sounds[event.Warning.Sound]
			assert(spec and spec.Group == "Alerts", name)
		end
	end
	for name, spec in SoundConfig.Sounds do
		assert(not spec.Ducks or (spec.Ducks < 0 and spec.Ducks >= -16), name)
		assert(not spec.Pitch or spec.Pitch <= 0.15, name)
		-- Whatever is heard often has several versions, or at least a changing pitch.
		if spec.Group == "Steps" then
			assert(#spec.Files >= 3, name)
		end
	end
	for _, material in SoundConfig.Floors do
		equal(SoundConfig.Sounds[material].Group, "Steps", material)
	end
end)

---------------------------------------------------------------- logic

case("silence: for a quarter of a minute, not often, the same for everybody, and it comes softly", function()
	local quiet, last, starts = 0, 0, {}
	for second = 0, 7200 do
		local now = Ambience.lull(1.7e9 + second)
		assert(now >= 0 and now <= 1 and math.abs(now - last) < 0.5)
		if now > 0 and last == 0 then
			table.insert(starts, second)
		end
		quiet += if now > 0.9 then 1 else 0
		last = now
	end
	assert(#starts >= 25 and #starts <= 35, `{#starts} in two hours`)
	assert(quiet / #starts > 6 and quiet / #starts < 14, `{quiet / #starts} seconds`)
end)

case("a bag never gives the same version twice in a row, and uses all of them", function()
	for count = 2, 5 do
		local bag, last, seen = SoundBag.new(count, dice(count)), 0, {}
		for i = 1, 200 * count do
			local this = bag:next()
			assert(this ~= last, `{count} versions: {this} twice`)
			last = this
			seen[this] = (seen[this] or 0) + 1
		end
		for i = 1, count do
			near(seen[i], 200, 1, `version {i} of {count}`)
		end
	end
	equal(SoundBag.new(1, dice(1)):next(), 1)
end)

case("sound goes through open doors, and walls keep the rest", function()
	local walls = SoundConfig.Walls
	local function doors(front: boolean, back: boolean)
		return { { a = "Outside", b = "Store", isOpen = front }, { a = "Back", b = "Store", isOpen = back } }
	end
	equal((Rooms.between("Store", "Store", doors(false, false), walls)), 0)
	equal((Rooms.between("Outside", "Store", doors(true, false), walls)), walls.OpenDoor.Loss)
	equal((Rooms.between("Store", "Outside", doors(false, false), walls)), walls.ShutDoor.Loss)
	equal((Rooms.between("Outside", "Back", doors(true, true), walls)), 2 * walls.OpenDoor.Loss)
	local loss, dull = Rooms.between("Outside", "Back", doors(false, false), walls)
	equal(loss, walls.Wall.Loss, "never more than a wall")
	equal(dull, walls.Wall.Dull)
	equal((Rooms.between("Lobby", "Store", doors(true, true), walls)), walls.Wall.Loss, "no way there")
	equal(Rooms.of("Canopy"), "Outside")
	equal(Rooms.of("Store"), "Store")
end)

case("the background follows the place, the power and the danger", function()
	local function beds(place_: string, more)
		local now = {
			weights = { [place_] = 1 },
			hasPower = true,
			danger = nil,
			isHunted = false,
			isHushed = false,
			isTitle = false,
			weather = CALM,
			lull = 0,
		}
		for key, value in more or {} do
			now[key] = value
		end
		return Ambience.beds(now)
	end
	local rain = { Rain = 0.8, Wind = 0.6, Wet = 1 }
	assert(beds("Outside", { weather = rain }).Rain > 0.8 and beds("Outside").Rain == 0)
	equal(beds("Outside", { weather = rain }).RainRoof, 0, "no roof")
	assert(beds("Store", { weather = rain }).RainRoof > 0.8)
	equal(beds("Lobby", { weather = rain }).Rain, 0, "no weather in the lobby")
	equal(beds("Outside", { weather = rain }).Drips, 0, "not while it pours")
	assert(beds("Outside", { weather = { Rain = 0, Wind = 0, Wet = 0.9 } }).Drips > 0.5, "but after it")
	assert(beds("Outside", { weather = rain }).Crickets > 0.4, "they are never silent without a reason")
	assert(beds("Store", { lull = 1 }).BedStore < 0.4 and beds("Outside", { lull = 1 }).Crickets == 1)
	equal(beds("Store").BedStore, 1)
	equal(beds("Store").BedDread, 0)
	equal(beds("Store", { hasPower = false }).BedStore, 0, "its machines stand still")
	assert(beds("Store", { hasPower = false }).BedDread > 0)
	equal(beds("Lobby").BedNight, 0)
	equal(beds("Lobby").BedLobby, 1)
	equal(beds("Lobby", { danger = "Chasing", isHunted = true }).BedHunt, 0, "nothing hunts in the lobby")
	equal(beds("Outside").Crickets, 1)
	equal(beds("Outside", { isHushed = true }).Crickets, 0, "the warning says that it is quiet")
	equal(beds("Outside", { danger = "Watching" }).Crickets, 0)
	equal(beds("Store", { danger = "Chasing", isHunted = true }).BedHunt, 1)
	local other = beds("Store", { danger = "Chasing" }).BedHunt
	assert(other > 0 and other < 0.5, "it runs after someone else")
end)

case("small sounds come now and then, never close together, and never near an alert", function()
	local rare = Ambience.rare(SoundConfig.Rare :: any, dice(7))
	local last, count, sounds = -math.huge, 0, {}
	for second = 0, 3600 do
		local isCalm = second % 600 > 60 -- something happens every ten minutes
		local found = rare:update(1, "Store", true, isCalm, { Rain = 0, Wind = 0.4 })
		if found then
			assert(isCalm, "heard during an alert")
			assert(second % 600 > 60 + 10, "heard right after an alert")
			assert(second - last >= 9, "two at once")
			assert(table.find(found.Places, "Store"), found.Sound)
			last = second
			count += 1
			sounds[found.Sound] = (sounds[found.Sound] or 0) + 1
		end
	end
	assert(count > 60 and count < 220, `{count} in an hour`)
	assert(sounds.Owl and sounds.Tick and sounds.Compressor and not sounds.Gust)
	assert(sounds.Groan and not sounds.Thunder, "no thunder without rain")
	local storm = Ambience.rare(SoundConfig.Rare :: any, dice(8))
	local thunders = 0
	for _ = 1, 1800 do
		local found = storm:update(1, "Outside", true, true, { Rain = 1, Wind = 1 })
		assert(not (found and found.Sound == "Owl"), "an owl in the pouring rain")
		thunders += if found and found.Sound == "Thunder" then 1 else 0
	end
	assert(thunders > 8 and thunders < 45, `{thunders} in half an hour`)
	for _ = 1, 600 do
		local found = rare:update(1, "Store", false, true, CALM)
		assert(not (found and found.HasPlug), "a machine without power")
	end
end)

case("feet are heard when they come down, and only of those who walk", function()
	local dt = 1 / 60
	-- By the phase of a walk that is drawn: two in each round.
	local beat, steps = StepBeat.new(), 0
	for i = 0, 60 * 10 - 1 do
		steps += if beat:update(dt, 8 * dt, 8, (i * dt) % 1) then 1 else 0
	end
	near(steps, 20, 1, "by the phase")
	-- By the legs of an avatar: once for each side, at the widest.
	beat, steps = StepBeat.new(), 0
	for i = 0, 60 * 10 - 1 do
		local swing = 0.6 * math.sin(2 * math.pi * 1.5 * i * dt)
		if beat:update(dt, 14 * dt, 9, nil, swing) then
			steps += 1
			assert(math.abs(swing) > 0.5, `landed with the legs at {swing}`)
		end
	end
	near(steps, 30, 1, "by the legs")
	-- By the distance, if nobody sees the legs.
	beat, steps = StepBeat.new(), 0
	for _ = 1, 60 * 10 do
		steps += if beat:update(dt, 9 * dt, 9) then 1 else 0
	end
	near(steps, 20, 1, "by the distance")
	-- An avatar whose legs do not move, such as an old one, is still heard.
	beat, steps = StepBeat.new(), 0
	for _ = 1, 60 * 10 do
		steps += if beat:update(dt, 14 * dt, 9, nil, 0) then 1 else 0
	end
	assert(steps > 10, `{steps} without legs`)
	-- Standing, being put somewhere else, and frames of any length.
	beat, steps = StepBeat.new(), 0
	for i = 1, 600 do
		local moved = if i % 100 == 0 then 80 else 0
		steps += if beat:update(dt, moved, 9, nil, 0) then 1 else 0
	end
	equal(steps, 0, "standing")
	for _, frame in { 1 / 240, 1 / 20 } do
		beat, steps = StepBeat.new(), 0
		for _ = 1, 10 / frame do
			steps += if beat:update(frame, 9 * frame, 9) then 1 else 0
		end
		near(steps, 20, 2, `frames of {frame}`)
	end
end)

case("the heart races when hunted, and calms down slowly", function()
	local pulse = Pulse.new()
	local function run(seconds: number, danger: string?, isHunted: boolean): (number, number)
		local beats, loudest = 0, -math.huge
		for _ = 1, seconds * 60 do
			local level = pulse:update(1 / 60, danger, isHunted)
			if level then
				beats += 1
				loudest = math.max(loudest, level)
			end
		end
		return beats, loudest
	end
	equal(run(20, nil, false), 0, "a calm heart is not heard")
	local watched, soft = run(20, "Watching", false)
	assert(watched > 18 and watched < 28 and soft < -8, `{watched} beats at {soft} dB`)
	local hunted, loud = run(10, "Chasing", true)
	assert(hunted > 18 and hunted < 25 and loud > -1, `{hunted} beats at {loud} dB`)
	local after = run(6, nil, false)
	assert(after > 4, "it does not stop at once")
	run(20, nil, false)
	equal(run(20, nil, false), 0)
end)

---------------------------------------------------------------- in the game

case("without the files the game is silent and everything works", function()
	local engine, players = boot({ "Ana" }, 1080)
	engine:run(20)
	command(engine, players[1], "Event:Blackout")
	engine:run(12)
	equal(#engine.heard, 0)
	equal(state(engine, "Power"), false)
	assertClean(engine)
end)

case("every sound was uploaded, each has its own number, and the game uses them", function()
	local files, seen = {}, {}
	for file, level in Hear.Levels do
		local id = SoundIds[file]
		if level.file or (NOT_YET[file] and not id) then
			continue
		end
		assert(id, `{file} was not uploaded: see docs/SOUND.md`)
		assert(id:match("^rbxassetid://%d+$"), `{file}: {id}`)
		assert(not seen[id], `{file} and {seen[id]} have the same number`)
		seen[id] = file
		table.insert(files, file)
	end
	for file in SoundIds do
		assert(Hear.Levels[file], `{file} is not one of the files`)
	end
	local engine, players = boot({ "Ana" }, 1080, nil, function(engine)
		engine.hasUploads = true
	end)
	local folder = engine.game:GetService("ReplicatedStorage").Sounds
	for _, file in files do
		equal(folder:GetAttribute(file), SoundIds[file], file)
	end
	engine:run(20)
	command(engine, players[1], "Event:Blackout")
	engine:run(6)
	assert(#engine.heard > 10, `{#engine.heard} sounds`)
	for _, start in engine.heard do
		assert(seen[start.sound.SoundId], `{start.sound.SoundId} is not ours`)
	end
	assertClean(engine)
end)

case("the sounds are found by the names of their files, wherever they were put", function()
	for _, where in { "Workspace", "SoundService", "ReplicatedStorage", "ServerStorage" } do
		local engine = Engine.new("build/LastStop.rbxl")
		local folder = Hear.import(engine)
		local put = engine.game:GetService(where)
		for i, sound in folder:GetChildren() do
			if i % 3 == 1 then
				sound.Name = `audio/{sound.Name}.ogg`
			elseif i % 3 == 2 then
				sound.Name = `{sound.Name} (1)`
			end
			sound.Parent = put
		end
		-- Someone's own sound with one of our names, somewhere else.
		local own = engine.create("Sound")
		own.Name, own.SoundId = "Start", "rbxassetid://5"
		local other = engine.create("Folder")
		own.Parent, other.Parent = other, engine.workspace
		engine:startServer()
		local ids = engine.game:GetService("ReplicatedStorage").Sounds:GetAttributes()
		local count = 0
		for file, id in ids do
			assert(Hear.Levels[file], file)
			assert(id ~= own.SoundId)
			count += 1
		end
		local all = 0
		for _, level in Hear.Levels do
			all += if level.file then 0 else 1
		end
		equal(count, all, where)
		assertClean(engine)
	end
end)

case("missing files only take their own sound away", function()
	local engine, players = boot({ "Ana" }, 1080, nil, function(engine)
		Hear.import(engine, function(name)
			return not name:match("^Step")
				and name ~= "Warning"
				and name ~= "DoorOpen1"
				and name ~= "BedStore"
		end)
	end)
	local p = players[1]
	place(p, 0, 6)
	engine:run(3)
	command(engine, p, "Event:Blackout")
	engine:run(12)
	assert(#heardSince(engine, 0, p, "PowerOff") == 1)
	equal(#heardSince(engine, 0, p, "StepTile"), 0)
	assertClean(engine)
end)

case("every place has its own background, and a door lets the next one in", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	local function at(x: number, z: number)
		place(p, x, z)
		engine:run(4)
		while Ambience.lull(engine.time + 1.7e9) > 0 or Ambience.lull(engine.time + 1.7e9 - 3) > 0 do
			engine:run(1) -- not in one of the quiet moments
		end
		return goingOn(engine, p)
	end
	local store = at(0, 6)
	assert(store.BedStore > 0.3 and store.BedNight < 0.25, `the store: {store.BedStore}, {store.BedNight}`)
	assert(not store.BedLobby)
	local outside = at(10, 34)
	assert(
		outside.BedNight > 0.28 and outside.Crickets > 0.1, -- a calm night is a quiet one
		`outside: {outside.BedNight}, {outside.Crickets}`
	)
	assert(not outside.BedStore, "outside")
	local back = at(-20, -20)
	assert(
		back.BedBack > 0.3 and not back.BedStore and back.BedNight < 0.4 * outside.BedNight,
		"the backroom"
	)
	-- The rear exit is open: the night comes in.
	local rear = tagged(engine, "RearDoor")[1]
	rear:SetAttribute("IsOpen", true)
	engine:run(2)
	local open = goingOn(engine, p)
	assert(open.BedNight > 2 * back.BedNight, `{back.BedNight} shut, {open.BedNight} open`)
	assertClean(engine)
end)

case("doors work the same when the map arrives after the player", function()
	local zones = {}
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		zones = tagged(engine, "LightZone")
		for _, zone in zones do
			engine.game:GetService("CollectionService"):RemoveTag(zone, "LightZone")
		end
	end)
	local p = players[1]
	for _, zone in zones do
		engine.game:GetService("CollectionService"):AddTag(zone, "LightZone")
	end
	place(p, -20, -20)
	engine:run(4)
	local shut = goingOn(engine, p).BedNight
	tagged(engine, "RearDoor")[1]:SetAttribute("IsOpen", true)
	engine:run(2)
	assert(goingOn(engine, p).BedNight > 2 * shut, "the door is not between two rooms")
	assertClean(engine)
end)

case("machines hum near the player, stop with the power and come back", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 12, -18)
	engine:run(4)
	assert(goingOn(engine, p).Generator > 0.2)
	command(engine, p, "Event:Blackout")
	waitUntil(engine, 20, "the outage", function()
		return state(engine, "Power") == false
	end)
	equal(#heardSince(engine, 0, p, "PowerOff"), 1)
	engine:run(5)
	for _, name in { "Generator", "Cooler", "Neon", "Monitors", "BedStore" } do
		equal(goingOn(engine, p)[name], nil, `{name} without power`)
	end
	assert(goingOn(engine, p).BedDread)
	local lamps = heardSince(engine, 0, p, "LampOff")
	assert(#lamps >= 3 and #lamps <= 5, `{#lamps} lamps went out`)
	trigger(engine, tagged(engine, "Generator")[1], p)
	engine:run(5)
	equal(#heardSince(engine, 0, p, "PowerOn"), 1)
	assert(goingOn(engine, p).Generator > 0.2)
	assertClean(engine)
end)

case("only a few machines and voices sound at once", function()
	local engine, players = bootHearing({ "Ana", "Ben", "Cal" })
	place(players[1], 0, 6)
	local most, counts = 0, {}
	for _ = 1, 200 do
		engine:run(0.2)
		local count = 0
		table.clear(counts)
		for _, start in engine.heard do
			local sound = start.sound
			if start.owner == players[1] and sound.IsPlaying and not counts[sound] then
				counts[sound] = true
				count += 1
			end
		end
		most = math.max(most, count)
		assert(count <= 32, `{count} at once`)
	end
	assert(most > 8, "this measures nothing")
	assertClean(engine)
end)

case("steps are heard on the right floor, and one who slides makes none", function()
	local engine, players = bootHearing({ "Ana" }, Play.ENDLESS)
	local p = players[1]
	place(p, 0, 6)
	engine:run(2)
	local function walk(x: number, z: number): string
		local from = engine.time
		local root = Play.root(p)
		p.Character.Humanoid.WalkSpeed = 14
		p.Character.Humanoid:MoveTo(v(x, root.Position.Y, z))
		engine:run(2.2)
		local best, most = "none", 0
		for name, count in Hear.since(engine, from, p) do
			if name:match("^Step") and count > most then
				best, most = name, count
			end
		end
		assert(most >= 2, `{most} steps`) -- few, because the legs of a player hang still in these tests
		return best
	end
	for _, model in Play.walkers(engine) do
		model:Destroy()
	end
	place(p, -14, 6)
	equal(walk(14, 6), "StepTile", "in the store")
	place(p, -4, 34)
	engine:run(0.5)
	equal(walk(24, 34), "StepStone", "on the forecourt")

	-- The same customer twice, once as the anomaly that slides.
	local function stepsOf(tell: string?): number
		local other, crew = bootHearing({ "Ana" }, Play.ENDLESS)
		local clerk = crew[1]
		place(clerk, 4, 14)
		if tell then
			command(other, clerk, `Tell:{tell}`)
		end
		local model = waitUntil(other, 60, "a customer", function()
			return Play.walkers(other)[1]
		end)
		local count = 0
		for _ = 1, 160 do
			other:run(0.1)
			local alone = #Play.walkers(other) == 1
			if not alone or not model:FindFirstChild("HumanoidRootPart") then
				break
			end
		end
		for _, start in other.heard do
			if start.owner == clerk and start.file:match("^Step") then
				count += 1
			end
		end
		return count
	end
	assert(stepsOf(nil) > 8, "a customer who walks is heard")
	equal(stepsOf("NoSteps"), 0, "one who slides")
end)

case("no sound gives an anomaly away", function()
	-- Whatever is played for a customer comes from the same places in the code for all of them. Here: the same
	-- sounds, at the same loudness and pitch range, for an anomaly of every kind that walks.
	local function soundsOf(tell: string?): { [string]: boolean }
		local engine, players = bootHearing({ "Ana" }, Play.ENDLESS)
		local p = players[1]
		Play.customerAtCounter(engine, p, tell)
		engine:run(3)
		local found = {}
		for _, start in engine.heard do
			local spec = SoundConfig.Sounds[(start.file:gsub("%d$", ""))]
			-- Cars come to the pumps on their own, whoever is in the store.
			local isCar = start.file:find("^Car%u") and not start.file:find("^Card")
			if
				start.owner == p
				and spec
				and spec.Group ~= "Ambience"
				and spec.Group ~= "Alerts"
				and not isCar
			then
				found[start.file:gsub("%d$", "")] = true
			end
		end
		return found
	end
	local human = soundsOf(nil)
	for _, rule in AnomalyConfig.Rules do
		if rule.Id == "NoSteps" or rule.Regulars then
			continue
		end
		for name in soundsOf(rule.Id) do
			assert(human[name] or name == "Take", `{rule.Id} comes with {name}`)
		end
	end
end)

case("the birds and the crickets fall silent with the warning, not before and not after", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 10, 34)
	engine:run(4)
	assert(goingOn(engine, p).Crickets > 0.1)
	command(engine, p, "Event:Attendant")
	waitUntil(engine, 10, "the warning", function()
		return Play.notices(p):find("gone quiet")
	end)
	local from = engine.time
	equal(#heardSince(engine, from - 0.5, p, "Warning"), 1)
	engine:run(2)
	equal(goingOn(engine, p).Crickets, nil)
	while state(engine, "Danger") or engine.time - from < 8 do
		engine:run(0.5)
		if engine.time - from >= 8 and not state(engine, "Danger") then
			break -- he has just left
		end
		equal(goingOn(engine, p).Crickets, nil, "while he is there")
		for _, name in { "Owl", "Gust", "Creak", "Tick", "Pipe", "Compressor" } do
			equal(#heardSince(engine, from, p, name), 0, name)
		end
		if engine.time - from > 60 then
			break
		end
	end
	waitUntil(engine, 200, "him to leave", function()
		return not state(engine, "Danger")
	end)
	engine:run(12)
	place(p, 10, 34)
	engine:run(3)
	assert(goingOn(engine, p).Crickets, "they sing again")
	assertClean(engine)
end)

case("a warning pushes the background down for as long as it sounds, and then lets it back", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(3)
	local function ambience(): number
		for _, start in engine.heard do
			if start.owner == p and start.sound.SoundGroup.Name == "Ambience" then
				return start.sound.SoundGroup.Volume
			end
		end
		error("no background")
	end
	local before = ambience()
	command(engine, p, "Event:Blackout")
	engine:run(1)
	assert(#heardSince(engine, 0, p, "Warning") == 1)
	local low = ambience()
	assert(low < 0.6 * before, `{before}, then {low}`)
	engine:run(12)
	assert(#heardSince(engine, 0, p, "PowerOff") == 1)
	engine:run(10)
	assert(ambience() > 0.95 * before, `{ambience()} after it`)
	assertClean(engine)
end)

case("he is heard before he is seen, and louder when he is near", function()
	local engine, players = bootHearing({ "Ana", "Ben" })
	local p = players[1]
	place(p, 0, 6)
	place(players[2], -30, -20)
	command(engine, p, "Event:Attendant")
	waitUntil(engine, 30, "him", function()
		return #tagged(engine, "Attendant") > 0
	end)
	local first = waitUntil(engine, 60, "his steps", function()
		return heardSince(engine, 0, p, "StepHeavy")[1]
	end)
	local him = tagged(engine, "Attendant")[1].HumanoidRootPart
	assert((him.Position - Play.root(p).Position).Magnitude > 20, "that is too late")
	assert(first.spot, "his steps come from him")
	engine:run(1)
	for _, start in heardSince(engine, 0, p, "StepHeavy") do
		assert(start.sound.RollOffMaxDistance > 100)
	end
	assertClean(engine)
end)

case("being caught is loud for the one it happens to, and softer for the others", function()
	local engine, players = bootHearing({ "Ana", "Ben" })
	local a, b = players[1], players[2]
	place(a, 0, 6)
	place(b, 60, 60)
	command(engine, a, "Event:Attendant")
	waitUntil(engine, 200, "someone caught", function()
		return a:GetAttribute("Downed")
	end)
	engine:run(1)
	local own, others = heardSince(engine, 0, a, "Caught")[1], heardSince(engine, 0, b, "Caught")[1]
	assert(own and others)
	assert(own.volume > 2 * others.volume, `{own.volume} and {others.volume}`)
	-- No heart while down, and no two hearts.
	local from = engine.time
	engine:run(5)
	equal(#heardSince(engine, from + 0.5, a, "Heartbeat"), 0)
	assertClean(engine)
end)

case("work at the register is heard by everyone near, and once", function()
	local engine, players = bootHearing({ "Ana", "Ben" }, Play.ENDLESS)
	local a, b = players[1], players[2]
	place(b, 16, 12)
	Play.customerAtCounter(engine, a)
	engine:run(1.5)
	assert(#heardSince(engine, 0, a, "PutDown") > 0, "the goods on the counter")
	local from = engine.time
	Play.send(engine, a, "RegisterScan", 1)
	engine:run(1)
	equal(#heardSince(engine, from, a, "Scan"), 1)
	equal(#heardSince(engine, from, b, "Scan"), 1)
	Play.send(engine, a, "RegisterScan", 1) -- it is scanned already
	engine:run(1)
	equal(#heardSince(engine, from, a, "Scan"), 1, "nothing happened, so nothing is heard")
	for i = 2, 8 do
		Play.send(engine, a, "RegisterScan", i)
		engine:run(0.4)
	end
	for i = 1, 3 do
		Play.send(engine, a, "RegisterPay", i)
		engine:run(0.6)
	end
	engine:run(1)
	local paid = #heardSince(engine, from, b, "Till") + #heardSince(engine, from, b, "CardOk")
	equal(paid, 1, "the sale")
	assertClean(engine)
end)

case("doors are heard when someone uses them, and not when a shift is set up or ends", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	engine:run(3)
	equal(#heardSince(engine, 0, p, "DoorOpen") + #heardSince(engine, 0, p, "DoorShut"), 0)
	local door = nil
	for _, part in tagged(engine, "Door") do
		if part.Name == "BackroomDoor" then
			door = part
		end
	end
	place(p, 3, -4)
	trigger(engine, door, p)
	engine:run(0.5)
	equal(#heardSince(engine, 0, p, "DoorOpen"), 1)
	local from = engine.time
	command(engine, p, "Dawn")
	waitUntil(engine, 60, "the results", function()
		return state(engine, "State") ~= "Shift"
	end)
	engine:run(3)
	equal(#heardSince(engine, from, p, "DoorShut"), 0, "the server shuts it")
	equal(#heardSince(engine, from, p, "Survived") + #heardSince(engine, from, p, "Failed"), 1)
	-- The door that opens by itself has one sound, its own.
	local other, crew = bootHearing({ "Ana" })
	place(crew[1], 0, 6)
	engine = other
	engine:run(4)
	command(engine, crew[1], "Event:UnlockedDoor")
	engine:run(6)
	equal(#heardSince(engine, 0, crew[1], "Lock"), 1)
	equal(#heardSince(engine, 0, crew[1], "RearDoor"), 1)
	equal(#heardSince(engine, 0, crew[1], "DoorOpen"), 0)
	assertClean(engine)
end)

case("a car: a bell rings twice, it is heard at the register, and it honks once", function()
	for _, isUploaded in { true, false } do
		local engine, players = bootHearing({ "Ana" }, nil, function(engine)
			if not isUploaded then
				for _, sound in engine.workspace.LastStopSounds:GetChildren() do
					if sound.Name == "NightSounds" then
						sound:Destroy()
					end
				end
			end
		end)
		local p = players[1]
		local motor = if isUploaded then "Engine" else "CarIdle"
		place(p, 26, 8)
		waitUntil(engine, 200, "a car", function()
			return #tagged(engine, "Vehicle") > 0
		end)
		local car, from, loudest = tagged(engine, "Vehicle")[1], engine.time, 0
		waitUntil(engine, 30, "it to stop", function()
			loudest = math.max(loudest, goingOn(engine, p)[motor] or 0)
			return car:GetAttribute("Patience") ~= nil
		end)
		assert(loudest > 0.3, `{motor} through the wall: {loudest}`)
		local rings = heardSince(engine, from, p, "DoorChime")
		local bells = 0
		for _, ring in rings do
			bells += if ring.sound.PlaybackSpeed > 2 then 1 else 0
		end
		equal(bells, 2, "the bell")
		equal(#heardSince(engine, from, p, "Horn"), 0, "too soon")
		local pump = car.PrimaryPart.Position
		waitUntil(engine, 150, "it to go", function()
			return car.Parent == nil
		end)
		local honks = 0 -- of this one. Another may wait at the next pump by now
		for _, horn in heardSince(engine, from, p, "Horn") do
			honks += if (horn.spot - pump).Magnitude < 3 then 1 else 0
		end
		equal(honks, if isUploaded then 1 else 0)
		assertClean(engine)
	end
end)

case("the dark car: no bell and no horn", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 26, 8)
	local from, car = engine.time, nil
	command(engine, p, "Event:DarkCar")
	waitUntil(engine, 40, "the dark car", function()
		car = tagged(engine, "Vehicle")[1]
		return car ~= nil
	end)
	equal(car.Headlight:FindFirstChildOfClass("SpotLight"), nil)
	waitUntil(engine, 30, "it to stop", function()
		return car:GetAttribute("Patience") ~= nil
	end)
	for _, ring in heardSince(engine, from, p, "DoorChime") do
		assert(ring.speed < 2, "the bell knows it")
	end
	engine:run(25)
	equal(#heardSince(engine, from, p, "Horn"), 0)
	assert(#heardSince(engine, from, p, "Engine") > 0, "it can be heard")
	assertClean(engine)
end)

case("nothing goes on sounding after a shift, for a leaver, or for what is gone", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 6, 44)
	engine:run(120)
	assert(#heardSince(engine, 0, p, "Engine") > 0, "no car came")
	-- Every car stands still for as long as this takes: the way in is much shorter.
	local lastMove, last = engine.time, {}
	waitUntil(engine, 240, "all cars to stand still", function()
		for _, car in tagged(engine, "Vehicle") do
			local at = car.PrimaryPart.Position
			if last[car] ~= at then
				last[car], lastMove = at, engine.time
			end
		end
		return #tagged(engine, "Vehicle") > 0 and engine.time - lastMove > 3
	end)
	equal(goingOn(engine, p).Engine, nil, "the engine is off at the pump")
	command(engine, p, "Event:Attendant")
	engine:run(15)
	command(engine, p, "Dawn")
	waitUntil(engine, 60, "the end", function()
		return state(engine, "State") == "Intermission" or state(engine, "State") == "Lobby"
	end)
	engine:run(20)
	local left = goingOn(engine, p)
	for _, name in { "Engine", "CarRoll", "PumpFlow", "Breath", "Crank", "BedHunt", "BedDread" } do
		equal(left[name], nil, name)
	end
	-- The copies are used again, not made anew.
	local count = 0
	for _, instance in engine.workspace:GetDescendants() do
		if instance.ClassName == "Sound" then
			count += 1
		end
	end
	assert(count < 260, `{count} Sound objects`)
	assertClean(engine)
end)

---------------------------------------------------------------- choices and screens

case("players choose the background, sudden sounds and captions", function()
	for _, id in { "Background", "Sudden", "Captions" } do
		local found = false
		for _, setting in SettingConfig do
			found = found or setting.Id == id
		end
		assert(found, id)
	end
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(3)
	local service = engine.game:GetService("SoundService")
	choose(engine, p, "Background", 1)
	engine:run(2)
	for _, group in service:GetChildren() do
		if group.ClassName == "SoundGroup" and SoundConfig.Groups[group.Name].IsBackground then
			equal(group.Volume, 0, group.Name)
		end
	end
	assert(service.Alerts.Volume > 0.9, "warnings stay")
	assert(service.Steps.Volume > 0.9, "steps stay")

	equal(Play.notices(p):find("lock turns, "), nil, "captions are off at first")
	choose(engine, p, "Captions", 2)
	choose(engine, p, "Sudden", 2)
	engine:run(1)
	command(engine, p, "Event:UnlockedDoor")
	engine:run(1.5)
	assert(Play.notices(p):find("A lock turns, "), `no caption in: {Play.notices(p)}`)
	engine:run(3)
	local creak = heardSince(engine, 0, p, "RearDoor")[1]
	local spec = SoundConfig.Sounds.DoorOpens
	assert(creak.volume < 10 ^ ((spec.Level + SoundConfig.SofterSudden + 0.5) / 20), "softer")
	assertClean(engine)
end)

case("buttons, windows and pages answer, each with one sound", function()
	local engine, players = bootHearing({ "Ana", "Ben" })
	local p = players[1]
	engine:run(4)
	local function sounds(act: () -> ()): string
		local from = engine.time
		act()
		engine:run(0.4)
		local list = {}
		for name in Hear.since(engine, from, p) do
			if SoundConfig.Sounds[name] and SoundConfig.Sounds[name].Group == "Interface" then
				table.insert(list, name)
			end
		end
		table.sort(list)
		return table.concat(list, " ")
	end
	local function tap(screen: string, name: string)
		return sounds(function()
			Play.press(engine, item(p, screen, name))
		end)
	end
	equal(tap("Dock", "Handbook"), "Page", "the handbook is made of paper")
	equal(tap("Handbook", "Close"), "Open", "the same sound, lower")
	equal(tap("Dock", "Options"), "Open")
	equal(tap("Options", "Close"), "Open")
	equal(tap("Dock", "CallOuts"), "Press")
	assertClean(engine)
end)

case("a message does not sound twice, and an alert comes first", function()
	local engine, players = bootHearing({ "Ana", "Ben" })
	local a, b = players[1], players[2]
	place(a, 0, 6)
	engine:run(4)
	local from = engine.time
	engine.signal(item(b, "CallOuts", "Call1"), "Activated"):fire()
	engine:run(1)
	equal(#heardSince(engine, from, a, "Call"), 1)
	from = engine.time
	command(engine, a, "Event:Blackout")
	engine:run(2)
	equal(#heardSince(engine, from, a, "Warning"), 1)
	equal(#heardSince(engine, from, a, "Bad"), 0)
	assertClean(engine)
end)

case("the ears are on the player, also while the eyes are on a camera", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 26, -20)
	engine:run(1)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	engine:run(2)
	equal(p:GetAttribute("Job"), "Cameras")
	local head = p.Character.Head.Position
	assert((engine.listener.Position - head).Magnitude < 1, "the ears moved to the camera")
	assert(#heardSince(engine, 0, p, "CameraCut") >= 1)
	assert(goingOn(engine, p).Static, "the picture hisses")
	assertClean(engine)
end)

Check.finish()
