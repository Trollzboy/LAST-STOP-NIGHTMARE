--[[
	The three creatures: what each of them notices and what it does not, how a player gets away, that nobody is caught
	without a warning, and that everything is as before when they have gone.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/creatures
	How they look can be seen in assets/props/LastStopCreatures.fbx, and in Studio.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local CastManifest = load("src/shared/Config/CastManifest")
local CreatureConfig = load("src/shared/Config/CreatureConfig")
local EventConfig = load("src/shared/Config/EventConfig")
local HandbookText = load("src/shared/Config/HandbookText")
local MotionConfig = load("src/shared/Config/MotionConfig")
local MoveConfig = load("src/shared/Config/MoveConfig")
local NightConfig = load("src/shared/Config/NightConfig")
local PropManifest = load("src/shared/Config/PropManifest")
local SoundConfig = load("src/shared/Config/SoundConfig")
local HunterBrain = load("src/shared/Logic/HunterBrain")
local RunTrail = load("src/shared/Logic/RunTrail")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, state, waitUntil, assertClean, root =
	Play.boot, Play.tagged, Play.state, Play.waitUntil, Play.assertClean, Play.root
local v, cf = roblox.Vector3.new, roblox.CFrame.new

local FLAT = v(1, 0, 1)
local NAMES = { "Keykeeper", "MeterWatcher", "PayphoneCarrier" }
local KINDS = CreatureConfig.Kinds

---------------------------------------------------------------- what is written about them

case("each has a body, a way of moving, an event and words for everything it does", function()
	local count = 0
	for name in KINDS do
		count += 1
		assert(table.find(NAMES, name), name)
	end
	equal(count, 3)
	local made = serde.decode("json", fs.readFile("assets/props/LastStopCreatures.json"))
	for name, kind in KINDS do
		local style = assert(rawget(MotionConfig.Styles, name), `{name} has no style`)
		for _, pose in { "TryKey", "ReadMeter", "Grab", table.unpack(style.Rests) } do
			assert(MotionConfig.Poses[pose], `{name}: no pose called {pose}`)
		end
		local limbs, triangles = 0, 0
		for limb in CastManifest[name].Limbs do
			limbs += 1
			assert(PropManifest[name .. limb], `{name}{limb} was not built`)
			triangles += made[name .. limb].triangles
		end
		equal(limbs, 15, name)
		assert(triangles >= 6500 and triangles <= 9500, `{name} has {triangles} triangles`)
		equal(PropManifest[`{name}HeadBlink`], nil, "they do not blink")

		-- Two promises: a chase never begins without a warning, and walking is always enough to get away.
		assert(kind.NoticeSeconds >= 1.4, `{name} gives no time to react`)
		assert(kind.ChaseSpeed < MoveConfig.Speeds.Walk - 1.5, `{name} is as fast as somebody who walks`)
		for _, words in { "Notice", "Chase", "Seen", "Do", "Hint" } do
			assert(#kind[words] > 8, `{name} has no words for {words}`)
		end
		local event = assert(EventConfig.Events[name], `{name} has no event`)
		equal(event.MostTimes, 1)
		for _, other in { "Attendant", "Blackout", table.unpack(NAMES) } do
			if other ~= name then
				assert(table.find(event.Conflicts, other), `{name} can come together with {other}`)
				local back = EventConfig.Events[other].Conflicts
				assert(table.find(back, name), `{other} can come together with {name}`)
			end
		end
	end
end)

case(
	"each is met in the story for the first time on a night of its own, and the Handbook knows it by then",
	function()
		local first: { [string]: number }, titles = {}, {}
		for night, config in NightConfig do
			for _, name in NAMES do
				local change = config.Events and config.Events[name]
				if change and not first[name] then
					first[name] = night
					assert(change.MustHappenBy, `{name} may not come on night {night}, where it is new`)
				end
			end
		end
		equal(first.PayphoneCarrier, 4)
		equal(first.Keykeeper, 5)
		equal(first.MeterWatcher, 6)
		for _, section in HandbookText.Sections do
			titles[section.Title] = section.FromNight
		end
		equal(titles["If the payphone rings"], 4)
		equal(titles["If you hear keys"], 5)
		equal(titles["If the wires hum"], 6)
	end
)

case("their sounds have words, and are loud only near by", function()
	for _, name in
		{
			"KeysJingle",
			"LegDrag",
			"LockTry",
			"CopperHum",
			"GlassTick",
			"MeterTick",
			"PhoneLine",
			"PhoneStatic",
			"KnuckleDrag",
		}
	do
		local spec = assert(SoundConfig.Sounds[name], name)
		assert(spec.Caption, `{name} has no caption`)
		assert(spec.Far <= 90, `{name} carries too far`)
	end
	for _, name in { "KeyRing", "PhoneRings" } do
		equal(SoundConfig.Sounds[name].Group, "Alerts")
	end
end)

local function map()
	return roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
end
local function isIn(part, point, by: number): boolean
	local at = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(at.X) < half.X + by and math.abs(at.Y) < half.Y + by and math.abs(at.Z) < half.Z + by
end

case("their places: nobody stands in a wall, and the Keykeeper stands before a door", function()
	local world = map()
	local solid, spots, doors = {}, {}, {}
	for _, part in world:GetDescendants() do
		if part:HasTag("CreatureSpot") then
			table.insert(spots, part)
		elseif part:HasTag("Door") or part.Name:match("^MotelRoom1%dDoor$") then
			table.insert(doors, part)
		elseif part:IsA("BasePart") and part.CanCollide and not part:HasTag("Boundary") then
			table.insert(solid, part)
		end
	end
	local count, last = {}, 0
	for _, spot in spots do
		local who, at = spot:GetAttribute("Who"), spot.CFrame.Position * FLAT
		assert(KINDS[who], `{spot.Name} is for nobody`)
		count[who] = (count[who] or 0) + 1
		assert(
			not spot.CanCollide and not spot.CanQuery and spot.Transparency == 1,
			`{spot.Name} is in the way`
		)
		for _, height in { 1.5, 3, 4.5 } do
			for _, part in solid do
				assert(not isIn(part, at + v(0, height, 0), 0.6), `{spot.Name} stands in {part.Name}`)
			end
		end
		if who == "Keykeeper" then
			last += if spot:GetAttribute("Last") then 1 else 0
			local before = false
			for _, door in doors do
				local gap = (door.CFrame.Position - spot.CFrame.Position) * FLAT
				if gap.Magnitude < 3 then
					before = gap.Unit:Dot(spot.CFrame.LookVector) > 0.95
				end
			end
			assert(before, `{spot.Name} does not look at a door`)
		end
	end
	equal(count.Keykeeper, 7, "three rooms and four doors of the store")
	equal(last, 1, "Room 14")
	equal(count.MeterWatcher, 1)
	assert(count.PayphoneCarrier >= 6)
	for _, clue in { "MasterKeys", "BlindMeters", "PhonePost" } do
		equal(assert(world.Creatures:FindFirstChild(clue), clue):GetAttribute("Prop"), clue)
	end
	local phone = world.Creatures.MotelPayphone
	assert(phone:HasTag("Payphone"))
	assert((phone.CFrame.Position - world.Motel.MotelPhone.CFrame.Position).Magnitude < 2)
end)

---------------------------------------------------------------- rules

case("rules: a trail ends where somebody stopped running", function()
	local trail = RunTrail.new({ Step = 3, Seconds = 10, Most = 5 })
	equal(trail:nearest(v(0, 0, 0)), nil)
	for i = 0, 8 do
		trail:hear(v(i, 0, 0), i * 0.1)
	end
	equal(#trail.points, 3, "a point every three studs")
	equal(trail.points[3].at, v(6, 0, 0))
	equal(trail.heardAt, 0.8)
	equal((trail:nearest(v(4, 5, 0))).at, v(3, 0, 0), "flat, whatever the height")
	equal(#trail:from(1), 2)
	equal(#trail:from(3), 0)
	for i = 3, 9 do
		trail:hear(v(i * 3, 0, 0), i)
	end
	equal(#trail.points, 5, "no more than Most")
	trail:forget(17.5)
	equal(#trail.points, 2, "and nothing old")
	-- Somebody who ran in a circle: of two places as near, the later one.
	trail:clear()
	trail:hear(v(0, 0, 0), 20)
	trail:hear(v(4, 0, 0), 20.2)
	trail:hear(v(0, 0, 0), 20.4)
	equal((trail:nearest(v(0, 0, 0))).n, trail.points[3].n)
end)

case("rules: whoever sends it away ends everything it was doing", function()
	for _, seconds in { 2, 7, 8.5 } do -- watching, hunting, chasing
		local brain = HunterBrain.new(KINDS.PayphoneCarrier, 0, 1)
		for i = 0, seconds * 10 do
			brain:update(i / 10, if i > 65 then "Casey" else nil, false)
		end
		brain:leave(seconds)
		equal(brain.state, "Leaving")
		equal(brain.target, nil)
		equal(brain:update(seconds + 1, "Casey", true), nil, "nobody is caught any more")
		equal(brain.state, "Leaving")
	end
end)

---------------------------------------------------------------- in the game

local function visit(options: { [string]: any }?)
	local o = options or {}
	local engine, players = boot(o.names or { "Casey" }, o.length or 1080, nil, function(engine)
		if o.props then
			Importer.import(engine, { files = { "LastStopCreatures" } })
		end
		if o.sounds then
			Hear.import(engine)
		end
		if o.prepare then
			o.prepare(engine)
		end
	end)
	engine.draws = o.draws == true
	engine.frame = if o.draws then 1 / 30 else 1 / 20
	return engine, players[1], players
end
local function creature(engine)
	return tagged(engine, "Creature")[1]
end
local function feet(model)
	return model.HumanoidRootPart.CFrame.Position * FLAT
end
local function at(player)
	return root(player).CFrame.Position * FLAT
end
local function gap(player, model): number
	return (feet(model) - at(player)).Magnitude
end
local function does(engine): string?
	return state(engine, "CreatureState")
end
-- Starts a visit from the test menu, and waits until it has begun.
local function summon(engine, player, name: string)
	Play.send(engine, player, "DebugRun", `Event:{name}`)
	return waitUntil(engine, 8, name, function()
		return creature(engine)
	end)
end
local function untilHunting(engine)
	waitUntil(engine, 9, "it to set out", function()
		return does(engine) == "Hunting"
	end)
end
-- One step on the way to a place, as a player with this speed.
local function walk(player, x: number, z: number, speed: number, seconds: number)
	local part = root(player)
	local rest = (v(x, 0, z) - part.CFrame.Position) * FLAT
	local step = math.min(rest.Magnitude, speed * seconds)
	if rest.Magnitude > 0.05 then
		part.CFrame = part.CFrame + rest.Unit * step
		part.AssemblyLinearVelocity = rest.Unit * speed
	else
		part.AssemblyLinearVelocity = v(0, 0, 0)
	end
end
local function go(engine, player, x: number, z: number, speed: number, seconds: number, each: (() -> ())?)
	for _ = 1, math.round(seconds * 10) do
		walk(player, x, z, speed, 0.1)
		engine:run(0.1)
		if each then
			each()
		end
	end
	root(player).AssemblyLinearVelocity = v(0, 0, 0)
end
local function door(engine, name: string)
	for _, part in tagged(engine, "Door") do
		if part.Name == name then
			return part
		end
	end
	error(name)
end
local function putState(engine, name: string, value: any)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute(name, value)
end
-- Nothing of it is left, for anybody.
local function assertGone(engine, players)
	equal(#tagged(engine, "Creature"), 0, "bodies")
	equal(state(engine, "Creature"), nil)
	equal(does(engine), nil)
	for _, player in players do
		equal(player:GetAttribute("Hunted"), nil, player.Name)
		equal(player:GetAttribute("HuntedBy"), nil, player.Name)
	end
	for _, phone in tagged(engine, "Payphone") do
		equal(phone:GetAttribute("Rings"), nil)
		equal(phone.ProximityPrompt.Enabled, false, "the payphone can be answered")
	end
end

-- Follows one through its visit. Returns the places it stood at, and how long, and what it did there.
local function watch(engine, model, seconds: number, each: ((any) -> ())?): { any }
	local stays, last = {}, nil
	for _ = 1, seconds * 10 do
		if not model.Parent then
			break
		end
		local now = { at = feet(model), doing = model:GetAttribute("Doing"), state = does(engine) }
		if last and last.doing == now.doing and (last.at - now.at).Magnitude < 0.1 then
			last.seconds += 0.1
		else
			now.seconds = 0
			table.insert(stays, now)
			last = now
		end
		if each then
			each(model)
		end
		engine:run(0.1)
	end
	return stays
end

local function solidParts(engine)
	local solid = {}
	for _, part in engine.workspace.Map:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.CanCollide
			and not part:HasTag("Boundary")
			and not part:HasTag("Door")
			and part.Size.Y > 3
		then
			table.insert(solid, part)
		end
	end
	return solid
end

case("the Keykeeper: Room 14 is the last of the motel's doors, then every door of the store", function()
	local engine, player = visit()
	Play.place(player, 60, -40) -- nobody is where he goes
	local model = summon(engine, player, "Keykeeper")
	assert(feet(model).X < -40, `he does not come from the motel, but from {feet(model)}`)
	assert(gap(player, model) >= CreatureConfig.SpawnAway)
	local solid, residents = solidParts(engine), tagged(engine, "Resident")
	local stays = watch(engine, model, 130, function()
		local here = feet(model) + v(0, 3, 0)
		for _, part in solid do
			assert(not isIn(part, here, 0.3), `he walks through {part.Name} at {here}`)
		end
		for _, resident in residents do
			local between = (resident.HumanoidRootPart.CFrame.Position * FLAT - feet(model)).Magnitude
			assert(between > 1.6, `he walks through {resident.Name}`)
		end
	end)
	local tried = {}
	for _, stay in stays do
		if stay.doing == "TryKey" and stay.state == "Busy" then
			near(stay.seconds, KINDS.Keykeeper.TrySeconds, 0.6, "seconds at a door")
			table.insert(tried, stay.at)
		end
	end
	assert(#tried >= 5, `he tried {#tried} doors`)
	assert(tried[1].X < -60 and tried[1].Z > 12, "the first is a room of the motel")
	near(tried[2].X, -85.9, 0.5, "Room 14")
	local open = 0
	for _, name in { "RearDoor", "SecurityDoor", "BackroomDoor", "StorageDoor" } do
		open += if door(engine, name):GetAttribute("IsOpen") then 1 else 0
	end
	assert(open >= 3, `{open} doors were opened`)
	waitUntil(engine, 60, "him to go", function()
		return creature(engine) == nil
	end)
	assertGone(engine, { player })
	assertClean(engine)
end)

-- Has him at a door of the store, trying the lock, with somebody a few studs behind him.
local function atLock(engine, player)
	Play.place(player, 60, -40)
	local model = summon(engine, player, "Keykeeper")
	waitUntil(engine, 90, "him at a door of the store", function()
		return model:GetAttribute("Doing") == "TryKey" and feet(model).X > -30
	end)
	return model
end

case("the Keykeeper: blind while he tries a lock, and not a moment longer", function()
	local engine, player = visit()
	local model = atLock(engine, player)
	equal(does(engine), "Busy")
	local here, look = feet(model), model.HumanoidRootPart.CFrame.LookVector
	-- Behind his back and then beside him, near enough to touch.
	for _, place in { here - look * 5, here - look * 3 + v(3, 0, 0) } do
		Play.place(player, place.X, place.Z)
		engine:run(1.5)
		equal(model:GetAttribute("Doing"), "TryKey")
		equal(player:GetAttribute("Hunted"), nil, "he has seen somebody behind him")
	end
	-- Whoever is still there when he turns round is another matter.
	waitUntil(engine, 5, "him to notice", function()
		return player:GetAttribute("Hunted")
	end)
	equal(player:GetAttribute("HuntedBy"), "Keykeeper")
	assertClean(engine)
end)

case("the Keykeeper: a stare before the chase, one catch, a hint, and he goes", function()
	local engine, player, players = visit({ names = { "Casey", "Robin" } })
	local robin = players[2]
	Play.place(robin, 60, -40)
	Play.place(player, -30, 40)
	local model = summon(engine, player, "Keykeeper")
	local start = feet(model)
	root(player).CFrame = cf(start.X + 24, 3.5, start.Z)
	untilHunting(engine)
	-- He sets out towards the motel; the player steps in front of him.
	local noticed = waitUntil(engine, 6, "him to notice", function()
		local ahead = feet(model) + model.HumanoidRootPart.CFrame.LookVector * 14
		if not player:GetAttribute("Hunted") then
			root(player).CFrame = cf(ahead.X, 3.5, ahead.Z)
		end
		return player:GetAttribute("Hunted") and engine.time
	end)
	equal(does(engine), "Chasing")
	equal(robin:GetAttribute("Hunted"), nil)
	local from = feet(model)
	engine:run(KINDS.Keykeeper.NoticeSeconds - 0.2)
	near((feet(model) - from).Magnitude, 0, 0.01, "he moves during his stare")
	equal(Play.item(player, "Danger", "Title").Text, KINDS.Keykeeper.Seen)
	equal(Play.item(player, "Danger", "Detail").Text, KINDS.Keykeeper.Do)
	equal(Play.gui(robin, "Danger").Enabled, false)
	Play.assertFitsPhone(engine, player, "Danger")
	waitUntil(engine, 10, "the catch", function()
		return player:GetAttribute("Downed")
	end)
	assert(engine.time - noticed >= KINDS.Keykeeper.NoticeSeconds, "caught without a warning")
	equal(model:GetAttribute("Act"), "Grab")
	equal(player:GetAttribute("CaughtBy"), "Keykeeper", "for the jumpscare")
	equal(robin:GetAttribute("CaughtBy"), nil)
	equal(state(engine, "Creature"), nil, "he goes after one")
	-- He goes past Robin and does nothing.
	Play.place(robin, feet(model).X + 3, feet(model).Z)
	engine:run(3)
	equal(robin:GetAttribute("Hunted"), nil)
	waitUntil(engine, 40, "Casey to come to", function()
		return not player:GetAttribute("Downed")
	end)
	equal(player:GetAttribute("CaughtBy"), nil)
	engine:run(0.5)
	assert(Play.notices(player):find(KINDS.Keykeeper.Hint, 1, true), Play.notices(player))
	assert(
		not Play.notices(robin):find(KINDS.Keykeeper.Hint, 1, true),
		"the hint is only for whoever was caught"
	)
	waitUntil(engine, 40, "him to go", function()
		return creature(engine) == nil
	end)
	assertGone(engine, players)
	assertClean(engine)
end)

case("the Keykeeper: a shut door holds him, and nobody hides before his eyes", function()
	local engine, player = visit()
	local model = atLock(engine, player)
	local shut = nil
	for _, name in { "StorageDoor", "BackroomDoor", "SecurityDoor", "RearDoor" } do
		local part = door(engine, name)
		if (part.CFrame.Position * FLAT - feet(model)).Magnitude < 4 then
			shut = part
		end
	end
	assert(shut, `at no door: {feet(model)}`)
	local inside = feet(model) + model.HumanoidRootPart.CFrame.LookVector * 8
	waitUntil(engine, 7, "the door", function()
		return shut:GetAttribute("IsOpen")
	end)
	-- In the room behind it, in full view. Then somebody shuts the door again.
	Play.place(player, inside.X, inside.Z)
	waitUntil(engine, 3, "him to notice", function()
		return player:GetAttribute("Hunted")
	end)
	local Creature = engine:require(engine.game:GetService("ServerScriptService").Server.Entities.Creature)
	equal(Creature.isWatching(player), true, "he does not know where they are")
	local spot = nil
	for _, part in tagged(engine, "HidingSpot") do
		local gap = ((part.CFrame.Position - root(player).CFrame.Position) * FLAT).Magnitude
		spot = if gap < 30 and (not spot or gap < spot.gap) then { part = part, gap = gap } else spot
	end
	-- As if the hiding place was in reach: only what he sees may stand in the way of it.
	local place = spot.part.CFrame
	spot.part.CFrame = root(player).CFrame * cf(0, 0, -3)
	Play.trigger(engine, spot.part, player)
	equal(player:GetAttribute("Hiding"), nil, "they hid before his eyes")
	spot.part.CFrame = place
	engine:run(0.7) -- the door does not listen to a second hand so soon. See DoorService
	Play.trigger(engine, shut, player)
	assert(not shut:GetAttribute("IsOpen"), "the door is not shut")
	equal(Creature.isWatching(player), false, "he sees through a door")
	local from = engine.time
	local opened = waitUntil(engine, 8, "him to open it again or to give up", function()
		return (shut:GetAttribute("IsOpen") or does(engine) ~= "Chasing") and engine.time
	end)
	assert(opened - from >= 1.4, `the door held him for {opened - from} s`)
	equal(player:GetAttribute("Downed"), nil)
	assertClean(engine)
end)

case("the Meter-Watcher: sees nobody without a light, however near", function()
	local engine, player = visit()
	Play.place(player, 6, -20)
	local model = summon(engine, player, "MeterWatcher")
	local closest = math.huge
	waitUntil(engine, 60, "it at the meter", function()
		closest = math.min(closest, gap(player, model))
		return model:GetAttribute("Doing") == "ReadMeter"
	end)
	equal(does(engine), "Busy")
	Play.place(player, feet(model).X - 1, feet(model).Z + 1)
	engine:run(4)
	equal(player:GetAttribute("Hunted"), nil)
	equal(player:GetAttribute("Downed"), nil)
	-- Running and pushing against it do nothing either.
	root(player).AssemblyLinearVelocity = v(18, 0, 0)
	engine:run(2)
	equal(player:GetAttribute("Hunted"), nil)
	equal(model:GetAttribute("Doing"), "ReadMeter")
	assertClean(engine)
end)

case("the Meter-Watcher: a light lures it away from the meter, and without the light it is lost", function()
	local engine, player = visit()
	Play.place(player, 3, -13)
	local model = summon(engine, player, "MeterWatcher")
	waitUntil(engine, 60, "it at the meter", function()
		return model:GetAttribute("Doing") == "ReadMeter"
	end)
	engine:run(10)
	player:SetAttribute("Flashlight", true)
	waitUntil(engine, 1, "it to notice", function()
		return player:GetAttribute("HuntedBy") == "MeterWatcher"
	end)
	equal(model:GetAttribute("Doing"), nil, "it goes on reading")
	equal(Play.item(player, "Danger", "Detail").Text, "Turn off your flashlight")
	local from = feet(model)
	-- Nobody hides with a light on: it goes out by itself, and then the place is as good as any other.
	engine:run(KINDS.MeterWatcher.NoticeSeconds + 0.5)
	assert((feet(model) - from).Magnitude > 2, "it does not come")
	player:SetAttribute("Flashlight", nil)
	engine:run(KINDS.MeterWatcher.LoseSeconds + 0.3)
	equal(player:GetAttribute("Hunted"), nil, "it still knows where they are")
	-- It looks where the light was, finds nothing and begins with the meter from the start.
	Play.place(player, 3, 5)
	waitUntil(engine, 30, "it at the meter again", function()
		return model:GetAttribute("Doing") == "ReadMeter"
	end)
	local again = engine.time
	engine:run(8)
	equal(state(engine, "Power"), true, "it went on where it had stopped")
	waitUntil(engine, 12, "the power to go out", function()
		return state(engine, "Power") == false
	end)
	assert(engine.time - again >= KINDS.MeterWatcher.ReadSeconds - 0.3)
	assertClean(engine)
end)

case("the Meter-Watcher: at the end of the meter the power stops, until somebody resets it", function()
	local engine, player = visit()
	Play.place(player, 26, 8)
	local model = summon(engine, player, "MeterWatcher")
	waitUntil(engine, 80, "the power to go out", function()
		return state(engine, "Power") == false
	end)
	assert(Play.notices(player):find("meter has stopped"), Play.notices(player))
	engine:run(0.3)
	equal(state(engine, "Creature"), nil, "it is still after somebody")
	local generator = tagged(engine, "Generator")[1]
	equal(generator.ProximityPrompt.Enabled, true)
	player:SetAttribute("Flashlight", true) -- needed in the dark, and harmless now
	Play.place(player, 9, -18)
	engine:run(2)
	equal(player:GetAttribute("Hunted"), nil)
	Play.trigger(engine, generator, player)
	equal(state(engine, "Power"), true)
	waitUntil(engine, 40, "it to go", function()
		return model.Parent == nil
	end)
	-- The event is over: the next can begin.
	engine:run(1)
	Play.send(engine, player, "DebugRun", "Event:Blackout")
	waitUntil(engine, 8, "a blackout", function()
		return state(engine, "Power") == false
	end)
	assertGone(engine, { player })
	assertClean(engine)
end)

-- He hears somebody by their speed, whatever their device says about it.
case("the Payphone Carrier: never hears anybody who walks, even beside him", function()
	local engine, player = visit()
	Play.place(player, 0, 30)
	local model = summon(engine, player, "PayphoneCarrier")
	untilHunting(engine)
	for i = 1, 200 do
		-- Round and round him, at the speed of a walk.
		local goal = feet(model) + v(5 * math.cos(i / 6), 0, 5 * math.sin(i / 6))
		walk(player, goal.X, goal.Z, 14, 0.1)
		engine:run(0.1)
		equal(player:GetAttribute("Hunted"), nil, `after {i / 10} s`)
	end
	assert(gap(player, model) < 9, "not beside him at all")
	equal(player:GetAttribute("Downed"), nil)
	assertClean(engine)
end)

case("the Payphone Carrier: follows the way somebody ran, and has lost whoever walked on", function()
	local engine, player = visit()
	Play.place(player, 28, 40)
	local model = summon(engine, player, "PayphoneCarrier")
	untilHunting(engine)
	local ran = {}
	go(engine, player, -10, 40, 18, 2.2, function()
		table.insert(ran, at(player))
	end)
	equal(player:GetAttribute("HuntedBy"), "PayphoneCarrier")
	equal(Play.item(player, "Danger", "Title").Text, KINDS.PayphoneCarrier.Seen)
	local stopped = at(player)
	local nearest = math.huge
	go(engine, player, -4, 24, 14, 14, function()
		nearest = math.min(nearest, (feet(model) - stopped).Magnitude)
	end)
	assert(nearest < 4, `he did not come to where the running stopped: {nearest}`)
	equal(player:GetAttribute("Downed"), nil, "he caught somebody who had walked away")
	waitUntil(engine, 8, "him to give up", function()
		return player:GetAttribute("Hunted") == nil
	end)
	equal(state(engine, "Creature"), "PayphoneCarrier", "he is still here")
	assertClean(engine)
end)

case("the Payphone Carrier: whoever stays where they stopped is caught", function()
	local engine, player = visit()
	Play.place(player, 28, 40)
	summon(engine, player, "PayphoneCarrier")
	untilHunting(engine)
	go(engine, player, 0, 40, 18, 1.6)
	local noticed = engine.time
	waitUntil(engine, 25, "the catch", function()
		return player:GetAttribute("Downed")
	end)
	assert(engine.time - noticed > 1, "without a warning")
	assertClean(engine)
end)

case("the Payphone Carrier: does not hear anybody indoors, and never comes in", function()
	local engine, player = visit()
	Play.place(player, 0, 6)
	local model = summon(engine, player, "PayphoneCarrier")
	untilHunting(engine)
	for i = 1, 100 do
		walk(player, if i // 20 % 2 == 0 then -20 else 10, 10, 18, 0.1)
		engine:run(0.1)
		equal(player:GetAttribute("Hunted"), nil, "he heard somebody in the store")
	end
	-- Out of the door and in again, still running: he comes to the door and no further.
	go(engine, player, 0, 12, 18, 2.5)
	go(engine, player, 0, 40, 18, 1.5)
	go(engine, player, 0, 10, 18, 1.8)
	equal(player:GetAttribute("HuntedBy"), "PayphoneCarrier")
	Play.place(player, 26, 8)
	while model.Parent do
		local here = feet(model)
		local isInStore = math.abs(here.X) < 35 and here.Z < 17 and here.Z > -25
		assert(not isInStore, `he is in the store at {here}`)
		engine:run(0.1)
	end
	assertGone(engine, { player })
	assertClean(engine)
end)

case("the payphone: rings only for him, and whoever answers sends him away", function()
	local engine, player, players = visit({ names = { "Casey", "Robin" } })
	local phone = tagged(engine, "Payphone")[1]
	local prompt = phone.ProximityPrompt
	Play.place(player, -45, 17)
	Play.place(players[2], 26, 8)
	engine:run(1)
	equal(prompt.Enabled, false, "it can be answered without him")
	Play.trigger(engine, phone, player) -- as a hostile client would
	local model = summon(engine, player, "PayphoneCarrier")
	engine:run(0.5)
	equal(phone:GetAttribute("Rings"), true)
	equal(prompt.Enabled, true)
	assert(prompt.HoldDuration >= 2, "too quick to be a risk")
	-- It stops now and then, and nobody can answer a silent telephone.
	waitUntil(engine, KINDS.PayphoneCarrier.Rings.For + 1, "a pause", function()
		return not phone:GetAttribute("Rings")
	end)
	equal(prompt.Enabled, false)
	Play.trigger(engine, phone, player)
	assert(state(engine, "Creature"), "answered although it did not ring")
	waitUntil(engine, KINDS.PayphoneCarrier.Rings.Again + 1, "it to ring again", function()
		return phone:GetAttribute("Rings")
	end)
	-- Too far away counts for nothing.
	Play.trigger(engine, phone, players[2])
	equal(phone:GetAttribute("Rings"), true)
	Play.trigger(engine, phone, player)
	local rangAgain = false
	phone:GetAttributeChangedSignal("Rings"):Connect(function()
		rangAgain = rangAgain or phone:GetAttribute("Rings") == true
	end)
	engine:run(0.3)
	equal(state(engine, "Creature"), nil)
	assert(Play.notices(players[2]):find("Casey answered"), Play.notices(players[2]))
	waitUntil(engine, 40, "him to go", function()
		return model.Parent == nil
	end)
	equal(rangAgain, false, "it rang again after it was answered")
	equal(phone:GetAttribute("Rings"), nil)
	assertGone(engine, players)
	assertClean(engine)
end)

---------------------------------------------------------------- with everything else

case("one at a time: not with each other, not with the Attendant and not in a blackout", function()
	local engine, player = visit()
	Play.place(player, 60, -40)
	for _, name in NAMES do
		local model = summon(engine, player, name)
		for _, other in { "Attendant", "Blackout", table.unpack(NAMES) } do
			Play.send(engine, player, "DebugRun", `Event:{other}`)
		end
		engine:run(8)
		equal(#tagged(engine, "Creature"), 1)
		equal(state(engine, "Creature"), name)
		equal(#tagged(engine, "Attendant"), 0)
		equal(state(engine, "Power"), true)
		local Creature =
			engine:require(engine.game:GetService("ServerScriptService").Server.Entities.Creature)
		Creature.current():finish()
		waitUntil(engine, 60, "it to go", function()
			return model.Parent == nil
		end)
		engine:run(1)
	end
	assertGone(engine, { player })
	assertClean(engine)
end)

case("the Keykeeper: walks round a regular who stands in his way", function()
	-- The first time shows which way he goes. The second time somebody stands in the middle of it.
	local where = nil
	for run = 1, 2 do
		local engine, player = visit()
		Play.place(player, 60, -40)
		local resident = tagged(engine, "Resident")[1]
		if where then
			resident:PivotTo(cf(where.X, resident:GetPivot().Position.Y, where.Z))
		end
		math.randomseed(7)
		local model = summon(engine, player, "Keykeeper")
		local nearest, way = math.huge, {}
		watch(engine, model, 25, function()
			table.insert(way, feet(model))
			if where then
				nearest = math.min(nearest, (feet(model) - where).Magnitude)
			end
		end)
		if where then
			assert(nearest > 1.8, `he came as close as {nearest} studs to {resident.Name}`)
			assert(nearest < 8, `he never came that way: {nearest}`)
		else
			-- In the open, on the way to the first door.
			for _, here in way do
				if (here - way[1]).Magnitude > 9 then
					where = here
					break
				end
			end
			assert(where, "he does not go anywhere")
		end
	end
end)

case("the end of the shift takes each of them away, in the middle of whatever it does", function()
	for i, name in NAMES do
		local engine, player = visit()
		Play.place(player, -30, 40)
		summon(engine, player, name)
		untilHunting(engine)
		engine:run(if i == 2 then 25 else 8)
		if i == 2 then
			-- In the middle of a chase.
			Play.place(player, 3, -13)
			player:SetAttribute("Flashlight", true)
			waitUntil(engine, 10, "it to notice", function()
				return player:GetAttribute("Hunted")
			end)
		end
		local phones = tagged(engine, "Payphone")
		equal(phones[1]:GetAttribute("Rings") == true, name == "PayphoneCarrier")
		Play.send(engine, player, "DebugRun", "Dawn")
		waitUntil(engine, 90, "the end", function()
			return state(engine, "State") ~= "Shift"
		end)
		engine:run(0.3)
		assertGone(engine, { player })
		equal(state(engine, "Power"), true, name)
		assertClean(engine)
	end
end)

case("whoever leaves the game or resets while it is after them: it looks for somebody else", function()
	local engine, player, players = visit({ names = { "Casey", "Robin" } })
	Play.place(players[2], 60, -40)
	Play.place(player, 3, -13)
	local model = summon(engine, player, "MeterWatcher")
	waitUntil(engine, 60, "it in the store", function()
		return model:GetAttribute("Doing") == "ReadMeter"
	end)
	player:SetAttribute("Flashlight", true)
	waitUntil(engine, 2, "it to notice", function()
		return player:GetAttribute("Hunted")
	end)
	engine:leave(player)
	engine:run(4)
	assert(does(engine) == "Hunting" or does(engine) == "Busy", tostring(does(engine)))
	equal(state(engine, "Creature"), "MeterWatcher")
	Play.place(players[2], 3, -13)
	players[2]:SetAttribute("Flashlight", true)
	waitUntil(engine, 25, "it to notice Robin", function()
		return players[2]:GetAttribute("HuntedBy") == "MeterWatcher"
	end)
	assertClean(engine)
end)

case("ghosts go and the regulars fall silent while one of them is about", function()
	local engine, player = visit()
	Play.place(player, 28, 40)
	Play.send(engine, player, "DebugRun", "Ghost:LateCheckout")
	waitUntil(engine, 60, "a ghost", function()
		return tagged(engine, "Ghost")[1]
	end)
	summon(engine, player, "Keykeeper")
	engine:run(6)
	equal(#tagged(engine, "Ghost"), 0)
	for _, model in tagged(engine, "Resident") do
		equal(model:GetAttribute("Hushed"), true, model.Name)
		equal(model:GetAttribute("Moving"), nil, `{model.Name} walks on`)
	end
	assertClean(engine)
end)

---------------------------------------------------------------- what players see and hear

case("on screen: what it does is said in words, with a color for how bad it is, and fits a phone", function()
	local engine, player = visit()
	Play.place(player, 60, -40)
	local hud = Play.gui(player, "HUD")
	local function says(text: string): boolean
		for _, label in hud:GetDescendants() do
			if label:IsA("TextLabel") and label.Text == text and Play.isShowing(label) then
				return true
			end
		end
		return false
	end
	for name, kind in KINDS do
		putState(engine, "Creature", name)
		for doing, words in
			{
				Watching = kind.Notice,
				Hunting = kind.Notice,
				Busy = kind.Busy or kind.Notice,
				Chasing = kind.Chase,
			}
		do
			putState(engine, "CreatureState", doing)
			engine:run(0.2)
			assert(says(words), `{name}, {doing}: "{words}" is nowhere`)
			Play.assertFitsPhone(engine, player, "HUD")
		end
		putState(engine, "CreatureState", nil)
		putState(engine, "Creature", nil)
		engine:run(0.2)
		assert(not says(kind.Notice))
	end
	for name in KINDS do
		player:SetAttribute("Hunted", true)
		player:SetAttribute("HuntedBy", name)
		engine:run(0.3)
		equal(Play.item(player, "Danger", "Title").Text, KINDS[name].Seen)
		Play.assertFitsPhone(engine, player, "Danger")
	end
	assertClean(engine)
end)

case(
	"on screen: it walks smoothly, on the ground, and never stands still between two pieces of its way",
	function()
		for _, name in NAMES do
			local engine, player = visit({ draws = true, props = name == "Keykeeper" })
			Play.place(player, 26, 8)
			local model = summon(engine, player, name)
			local part = model.HumanoidRootPart
			local lift = model.Humanoid.HipHeight + 1
			-- What this screen shows. The server's own place is written over it ten times a second.
			local last, lastMoved, stops, frames, before = nil, 0, 0, 0, engine.time
			local fastest = KINDS[name].HuntSpeed
			for _ = 1, 30 * 30 do
				engine:run(engine.frame)
				local dt = engine.time - before
				before = engine.time
				local here = part.CFrame.Position
				if last and model:GetAttribute("Moving") and lastMoved > 0 then
					local moved = ((here - last) * FLAT).Magnitude / dt
					frames += 1
					assert(moved < fastest * 2.2, `{name} jumps: {moved} studs a second`)
					stops += if moved < fastest * 0.35 then 1 else 0
					assert(math.abs(here.Y - last.Y) < 0.6, `{name} jumps up or down`)
				end
				lastMoved = if model:GetAttribute("Moving") then lastMoved + 1 else 0
				assert(here.Y - lift > -0.2 and here.Y - lift < 1.4, `{name}: feet at {here.Y - lift}`)
				last = here
			end
			assert(frames > 150, `{name}: only {frames} frames`)
			assert(stops <= frames * 0.02, `{name} stood still in {stops} of {frames} frames`)
			assertClean(engine)
		end
	end
)

case("on screen: a slow connection makes nothing jump, and it stands on this device's own floor", function()
	local engine, player = visit()
	local Way = nil
	engine:asClient(player, function()
		Way = engine:require(engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client.Motion.Way)
	end)
	local model = engine.create("Model")
	local function tell(from, to, at: number)
		model:SetAttribute("WalkFrom", from)
		model:SetAttribute("WalkTo", to)
		model:SetAttribute("WalkSeconds", (to - from).Magnitude / 6)
		model:SetAttribute("WalkAt", at)
	end
	local start = engine.workspace:GetServerTimeNow()
	tell(v(0, 0, 40), v(30, 0, 40), start)
	local way, last = nil, nil
	engine:asClient(player, function()
		way = Way.new(model)
	end)
	local farthest = 0
	local function draw(seconds: number)
		for _ = 1, seconds * 30 do
			engine:run(1 / 30)
			local now = way:update(1 / 30).Position
			farthest = math.max(farthest, if last then (now - last).Magnitude else 0)
			last = now
		end
	end
	draw(2)
	near(last.X, 13.8, 0.3) -- 0.3 s have passed before the first picture
	assert(math.abs(last.Y) < 0.6 and last.Y ~= 0, `its feet are at {last.Y}`)
	-- It turned round 0.5 s ago, and this device hears about it only now.
	tell(v(9, 0, 40), v(9, 0, 60), engine.workspace:GetServerTimeNow() - 0.5)
	draw(1.5)
	near(last.X, 9, 0.1, "it is where the server has it")
	near(last.Z, 52, 0.4)
	assert(farthest < 1.5, `it jumped {farthest} studs from one picture to the next`)
	-- Really somewhere else: there is nothing to be gained by sliding there.
	model:SetAttribute("WalkAt", nil)
	model:SetAttribute("At", cf(60, 0, 40))
	last = nil
	draw(0.1)
	near(last.X, 60, 0.1)
end)

case("on screen: with the import nothing of the plain body shows", function()
	for _, hasProps in { false, true } do
		local engine, player = visit({ draws = true, props = hasProps })
		Play.place(player, 3, -13)
		local model = summon(engine, player, "MeterWatcher")
		engine:run(1)
		local outfit = model:FindFirstChild("Outfit")
		equal(outfit ~= nil, hasProps)
		local count = 0
		for _, part in (outfit or model):GetChildren() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				count += 1
			end
		end
		equal(count, 15, "limbs to be seen")
		if hasProps then
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					assert(
						part.LocalTransparencyModifier == 1 or part.Transparency == 1,
						`{part.Name} of the plain body`
					)
				end
			end
		end
		assertClean(engine)
	end
end)

case("on screen: lamps sink slowly near the Meter-Watcher, with Reduced Motion too, and come back", function()
	for _, isCalm in { false, true } do
		local engine, player = visit({ draws = true })
		engine.game:GetService("GuiService").ReducedMotionEnabled = isCalm
		Play.place(player, 3, -13)
		local function lamps(): { [any]: number }
			local all = {}
			for _, part in tagged(engine, "PowerLight") do
				local light = part:FindFirstChildWhichIsA("Light")
				-- The broken lamp dips by itself, on every night.
				if
					light
					and not part:HasTag("FlickerLight")
					and (part.CFrame.Position - v(9, 9, -20)).Magnitude < 14
				then
					all[light] = light.Brightness
				end
			end
			return all
		end
		engine:run(1)
		local full = lamps()
		assert(next(full), "no lamps in the backroom")
		local model = summon(engine, player, "MeterWatcher")
		local before, quickest = lamps(), 0
		waitUntil(engine, 60, "it at the meter", function()
			local now = lamps()
			for light, level in now do
				quickest = math.max(quickest, math.abs(level - before[light]) / full[light])
			end
			before = now
			return model:GetAttribute("Doing") == "ReadMeter"
		end)
		engine:run(2)
		for light, level in lamps() do
			assert(level < 0.5 * full[light], `{light:GetFullName()} is at {level / full[light]}`)
			assert(level > 0, "it went out: that is what a blackout does")
		end
		local glow = model.Head:FindFirstChild("Glow"):FindFirstChildWhichIsA("Light")
		near(glow.Brightness, KINDS.MeterWatcher.Glow.Brightness, 0.01, "its own light")
		assert(quickest < 0.16, `a lamp changed by {quickest} in a tenth of a second`)
		local Creature =
			engine:require(engine.game:GetService("ServerScriptService").Server.Entities.Creature)
		-- To a device that hears of it late it is there from one moment to the next, and gone the same way.
		-- The lamps take their time even then.
		local tags = engine.game:GetService("CollectionService")
		tags:RemoveTag(model, "Creature")
		before, quickest = lamps(), 0
		for i = 1, 50 do
			engine:run(0.1)
			local now = lamps()
			for light, level in now do
				quickest = math.max(quickest, math.abs(level - before[light]) / full[light])
			end
			before = now
			if i == 25 then
				for light, level in now do
					-- The power of the station may sag by itself, but never as much.
					assert(level > 0.55 * full[light], `{light:GetFullName()} stays at {level / full[light]}`)
				end
				tags:AddTag(model, "Creature")
			end
		end
		assert(quickest < 0.16, `a lamp came back by {quickest} in a tenth of a second`)
		assertClean(engine)
	end
end)

case("heard: each of them by its own sounds, and the meter ticks faster towards the end", function()
	local function listen(engine, player, seconds: number): { [string]: number }
		local from = engine.time
		engine:run(seconds)
		return Hear.since(engine, from, player)
	end
	do
		local engine, player = visit({ draws = true, sounds = true })
		Play.place(player, 3, -14)
		local model = summon(engine, player, "MeterWatcher")
		waitUntil(engine, 60, "it at the meter", function()
			return model:GetAttribute("Doing") == "ReadMeter"
		end)
		local hum
		for _, thing in model:GetDescendants() do
			hum = if thing.ClassName == "Sound" and thing.Name == "CopperHum" then thing else hum
		end
		assert(hum and hum.IsPlaying and hum.Volume > 0, "it does not hum")
		local first = listen(engine, player, 5).MeterTick or 0
		engine:run(5)
		local last = listen(engine, player, 5).MeterTick or 0
		assert(first >= 3 and last >= first * 1.8, `{first} ticks at first, {last} in the end`)
		assertClean(engine)
	end
	do
		local engine, player = visit({ draws = true, sounds = true })
		Play.place(player, -45, 40)
		local model = summon(engine, player, "PayphoneCarrier")
		local ring = listen(engine, player, 6)
		assert((ring.PhoneRing or 0) >= 1, "the payphone does not ring")
		untilHunting(engine)
		local heard = {}
		for _ = 1, 40 do
			Play.place(player, feet(model).X + 8, feet(model).Z)
			for name, count in listen(engine, player, 0.5) do
				heard[name] = (heard[name] or 0) + count
			end
		end
		assert((heard.KnuckleDrag or 0) >= 4, `{heard.KnuckleDrag or 0} drags`)
		assert((heard.PhoneStatic or 0) >= 1, "no static")
		assertClean(engine)
	end
	do
		local engine, player = visit({ draws = true, sounds = true })
		Play.place(player, 60, -40)
		local model = summon(engine, player, "Keykeeper")
		untilHunting(engine)
		local heard, count = {}, 0
		for _ = 1, 40 do
			local behind = feet(model) - model.HumanoidRootPart.CFrame.LookVector * 9
			Play.place(player, behind.X, behind.Z)
			for name, times in listen(engine, player, 0.5) do
				heard[name] = (heard[name] or 0) + times
			end
			count += 1
		end
		assert((heard.KeysJingle or 0) >= 6, `{heard.KeysJingle or 0} jingles`)
		assert((heard.LegDrag or 0) >= 3 and (heard.StepHeavy or 0) >= 3, "his steps")
		assert((heard.LockTry or 0) >= 1, "nobody hears him at the lock")
		assertClean(engine)
	end
end)

Check.finish()
