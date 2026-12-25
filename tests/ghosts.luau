--[[
	The three ghosts: when each of them comes, that nobody ever sees one move, how a player gets rid of them, and that
	they change nothing about the work.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/ghosts
	How they look can be seen in assets/props/LastStopGhosts.fbx, and in Studio.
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
local GhostConfig = load("src/shared/Config/GhostConfig")
local HandbookText = load("src/shared/Config/HandbookText")
local MotionConfig = load("src/shared/Config/MotionConfig")
local NightConfig = load("src/shared/Config/NightConfig")
local PropManifest = load("src/shared/Config/PropManifest")
local SoundConfig = load("src/shared/Config/SoundConfig")
local Figure = load("src/shared/Logic/Figure")
local GhostBrain = load("src/shared/Logic/GhostBrain")
local Rooms = load("src/shared/Logic/Rooms")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, state, waitUntil, assertClean, root =
	Play.boot, Play.tagged, Play.state, Play.waitUntil, Play.assertClean, Play.root
local v, cf = roblox.Vector3.new, roblox.CFrame.new

local NAMES = { "BayThree", "LateCheckout", "Vacancy" }

---------------------------------------------------------------- what is written about them

case("each has a body, a way of moving, and places to stand", function()
	local count = 0
	for name in GhostConfig.Kinds do
		count += 1
		assert(table.find(NAMES, name), name)
	end
	equal(count, 3)
	local made = serde.decode("json", fs.readFile("assets/props/LastStopGhosts.json"))
	for _, name in NAMES do
		local style = assert(rawget(MotionConfig.Styles, name), `{name} has no style`)
		for _, pose in { style.Lit or style.Rests[1], table.unpack(style.Rests) } do
			assert(MotionConfig.Poses[pose], `{name}: no pose called {pose}`)
		end
		equal(#style.Fidgets, 0, "they do not fidget")
		local limbs, triangles = 0, 0
		for limb in CastManifest[name].Limbs do
			limbs += 1
			assert(PropManifest[name .. limb], `{name}{limb} was not built`)
			triangles += made[name .. limb].triangles
		end
		equal(limbs, 15, name)
		assert(triangles >= 3200 and triangles <= 5200, `{name} has {triangles} triangles`)
		equal(PropManifest[`{name}HeadBlink`], nil, "they do not blink")
	end
	equal(#GhostConfig.Nights[1], 0, "the first night is for learning the work")
	local met = {}
	for night, names in GhostConfig.Nights do
		assert(#names <= 2, `night {night}`)
		assert(night < #NightConfig)
		for _, name in names do
			assert(GhostConfig.Kinds[name], name)
			met[name] = met[name] or night
		end
	end
	assert(met.LateCheckout and met.Vacancy and met.BayThree, "each is met in the story")
	assert(#GhostBrain.tonight(GhostConfig, 7) == 3 and #GhostBrain.tonight(GhostConfig, 20) == 3)
	-- The Handbook says how to deal with them, on the night before anybody can meet one.
	local said
	for _, section in HandbookText.Sections do
		if section.Title == "If nobody else sees them" then
			said = section
		end
	end
	assert(said and said.FromNight <= 2, "the Handbook says nothing")
end)

case("their sounds have words, and are loud only near by", function()
	for _, name in
		{
			"CoatDrag",
			"CaseLatch",
			"CoatHiss",
			"BareStep",
			"NearBreath",
			"Bedspring",
			"WrenchTap",
			"Wheeze",
			"Hydraulic",
			"GhostGone",
		}
	do
		assert(SoundConfig.Sounds[name].Caption, `{name} has no caption`)
	end
	for _, name in
		{
			"GhostHum",
			"CoatDrag",
			"CaseLatch",
			"CoatHiss",
			"BareStep",
			"Bedspring",
			"WrenchTap",
			"Wheeze",
			"Hydraulic",
			"GhostGone",
		}
	do
		assert(SoundConfig.Sounds[name].Far <= 72, `{name} carries too far`)
	end
end)

local function map()
	return roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
end
-- Whether a point is in a part, or as near to it as `by`.
local function isIn(part, point, by: number): boolean
	local at = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(at.X) < half.X + by and math.abs(at.Y) < half.Y + by and math.abs(at.Z) < half.Z + by
end

case("their places: outside, on the ground, and nobody stands in a wall", function()
	local world = map()
	local solid, zones, spots = {}, {}, {}
	for _, part in world:GetDescendants() do
		if part:HasTag("GhostSpot") then
			table.insert(spots, part)
		elseif part:HasTag("LightZone") then
			table.insert(zones, part)
		elseif part:IsA("BasePart") and part.CanCollide and not part:HasTag("Boundary") then
			table.insert(solid, part)
		end
	end
	local count = {}
	for _, spot in spots do
		local who, at = spot:GetAttribute("Who"), spot.CFrame.Position
		assert(GhostConfig.Kinds[who], `{spot.Name} is for nobody`)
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
		local floor = -math.huge
		for _, part in solid do
			if isIn(part, v(at.X, part.CFrame.Position.Y, at.Z), 0) then
				local top = part.CFrame.Position.Y + part.Size.Y / 2
				floor = if top < at.Y + 1.5 then math.max(floor, top) else floor
			end
		end
		assert(math.abs(floor - at.Y) < 0.7, `{spot.Name} is {at.Y - floor} over the ground`)
		for _, zone in zones do
			if Rooms.of(zone:GetAttribute("Place")) ~= "Outside" then
				assert(not isIn(zone, at + v(0, 4, 0), 0), `{spot.Name} is indoors`)
			end
		end
	end
	for _, name in NAMES do
		assert(count[name] >= 10, `{name} has only {count[name]} places`)
	end
	for _, who in { "GuestBook", "Room14" } do
		local part = assert(world.Ghosts:FindFirstChild(who), who)
		equal(part:GetAttribute("Kind"), who)
		assert(part:HasTag("Interactable"))
	end
end)

---------------------------------------------------------------- what they do next

local function middle()
	return 0.5
end
local function brain(name: string)
	local new = GhostBrain.new(GhostConfig, name, middle)
	return new,
		function(seconds: number, sense: any): (string, string?, number)
			local what, how = "Stand", nil
			local full = { near = 40, isSeen = false, isLit = false }
			for key, value in sense do
				full[key] = value
			end
			for i = 1, math.round(seconds * 10) do
				what, how = new:step(full, 0.1)
				if what == "Leave" then
					return what, how, i / 10
				end
			end
			return what, how, seconds
		end
end

case("rules: they stand while anybody looks, and a little longer", function()
	for _, name in NAMES do
		local new, live = brain(name)
		new.stays = 1e9
		new.bears = 1e9
		equal(live(2, {}), "Walk", name)
		for _ = 1, 30 do
			equal(live(0.3, { isSeen = true }), "Stand", name)
			equal(live(0.6, {}), "Stand", `{name} moves too soon after a look`)
		end
		equal(live(0.5, {}), "Walk", name)
		equal(live(1, { near = GhostConfig.Kinds[name].StopsAt - 0.1 }), "Stand", `{name} comes too near`)
	end
end)

case("rules: what sends each of them away, and how", function()
	local function goes(name: string, seconds: number, sense: any): (string?, number)
		local _, live = brain(name)
		live(2, {})
		local what, how, after = live(seconds, sense)
		return if what == "Leave" then how else nil, after
	end
	local function check(name: string, sense: any, how: string?, least: number?, most: number?)
		local got, after = goes(name, 30, sense)
		equal(got, how, name)
		if how then
			assert(
				after >= (least or 0) - 1e-6 and after <= (most or 0.1) + 1e-6,
				`{name}: {how} after {after} s`
			)
		end
	end
	-- Too near: nobody has to be hurt to learn it.
	check("LateCheckout", { near = 13.9, isSeen = true }, "Mist")
	check("BayThree", { near = 13.9, isSeen = true }, "Hiss")
	check("Vacancy", { near = 18, isSeen = true }, "Mist")
	-- Light. The mechanic stays under it with his head down, and goes when nobody looks any more.
	check("LateCheckout", { isLit = true, isSeen = true }, "Back", 2.2, 2.3)
	check("Vacancy", { isLit = true, isSeen = true }, "Back", 0.7, 0.8)
	check("BayThree", { isLit = true, isSeen = true }, nil)
	local _, live = brain("BayThree")
	live(6, { isLit = true, isSeen = true })
	local what, how, after = live(3, {})
	equal(what .. how, "LeaveUnseen")
	near(after, GhostConfig.HoldsStill, 0.11)
	-- The one who is shy minds being looked at alone.
	check("Vacancy", { isSeen = true }, "Back", 2.5, 4)
	check("LateCheckout", { isSeen = true }, nil)
	-- Something real comes through, or there is no reason to be here any more.
	for _, name in NAMES do
		check(name, { mustGo = true, isSeen = true }, "Mist")
		check(name, { mustGo = true }, "Unseen")
		check(name, { isOver = true }, "Unseen")
		if name ~= "Vacancy" then
			check(name, { isOver = true, isSeen = true }, nil)
		end
	end
end)

case("rules: the mechanic waits behind each pillar, unless somebody plays with a flashlight", function()
	local new, live = brain("BayThree")
	live(1, {})
	new:arrived()
	equal(live(4, {}), "Stand", "between 3 and 6 seconds")
	equal(live(1, {}), "Walk")
	new:arrived()
	equal(live(0.1, { isRestless = true }), "Walk")
	local rule = GhostConfig.Kinds.BayThree.Restless
	equal(GhostBrain.isRestless(rule, { 1, 2, 3 }, 3.5), true)
	equal(GhostBrain.isRestless(rule, { 1, 2, 3 }, 5.5), false)
	equal(GhostBrain.isRestless(rule, { 3, 3.2 }, 3.5), false)
end)

case("rules: she follows the way somebody went, not the straight line", function()
	local trail = {}
	for i = 0, 10 do
		table.insert(trail, { at = v(0, 0, i * 2), n = i + 1 }) -- south
	end
	for i = 1, 10 do
		table.insert(trail, { at = v(i * 2, 0, 20), n = 11 + i }) -- then east
	end
	local point = GhostBrain.behind(trail, v(20, 3, 20), 25)
	assert(point.at.X == 0 and point.at.Z >= 14 and point.at.Z <= 17, tostring(point.at))
	equal(GhostBrain.behind({ trail[1] }, v(0, 0, 4), 25), nil, "not yet far enough")
end)

---------------------------------------------------------------- how they move

local function skeletonOf(name: string)
	local joints, limbs = CastManifest[name].Joints, CastManifest[name].Limbs
	local bones = { Root = v(0, -1, 0) }
	local before = {
		Waist = "Root",
		Neck = "Waist",
	}
	for _, side in { "Left", "Right" } do
		before[side .. "Shoulder"], before[side .. "Elbow"], before[side .. "Wrist"] =
			"Waist", side .. "Shoulder", side .. "Elbow"
		before[side .. "Hip"], before[side .. "Knee"], before[side .. "Ankle"] =
			"Root", side .. "Hip", side .. "Knee"
	end
	for joint, other in before do
		bones[joint] = joints[joint] - joints[other]
	end
	return {
		bones = bones,
		ground = -(1 + joints.Root.Y),
		sole = joints.LeftAnkle.Y - limbs.LeftFoot.Middle.Y + limbs.LeftFoot.Size.Y / 2,
		foot = limbs.LeftFoot.Size.Z * 0.35,
		palm = joints.LeftWrist.Y - limbs.LeftHand.Middle.Y + limbs.LeftHand.Size.Y * 0.3,
	},
		before
end
local ORDER = {}
for _, side in { "Left", "Right" } do
	for _, joint in { "Shoulder", "Elbow", "Wrist", "Hip", "Knee", "Ankle" } do
		table.insert(ORDER, side .. joint)
	end
end
-- Moves one for a while, and calls `each` with where its joints are.
local function move(name: string, seconds: number, input: (number) -> any, each: (any, number, any) -> ())
	local skeleton, before = skeletonOf(name)
	local figure = Figure.new(skeleton, MotionConfig.Styles[name], MotionConfig, 5)
	local feet = cf(0, -skeleton.ground, 0)
	for i = 1, math.round(seconds * 30) do
		local given = input(i / 30)
		if given.lit ~= nil then
			figure.layers:set(figure.style.Lit, given.lit)
		end
		local pose = figure:walk(feet, given, 1 / 30)
		local at = { Root = feet * cf(skeleton.bones.Root) * pose.Root }
		for _, joint in { "Waist", "Neck", table.unpack(ORDER) } do
			at[joint] = at[before[joint]] * cf(skeleton.bones[joint]) * pose[joint]
		end
		each(at, i / 30, skeleton)
	end
end
local function lookOf(frame): (number, number)
	local look = frame.LookVector
	return math.deg(math.atan2(-look.X, -look.Z)), math.deg(math.asin(look.Y))
end

case("the mechanic: low on his heels, feet flat, hands off the ground, head up when he looks", function()
	local down, up
	move("BayThree", 8, function(t)
		return { mode = "Stand", mustLook = t > 3, look = v(0, 5, -18), lit = t > 6 }
	end, function(at, t, skeleton)
		if t < 2 then
			return
		end
		assert(at.Neck.Position.Y < 3.6, `his neck is {at.Neck.Position.Y} studs high`)
		assert(at.Root.Position.Y < 2, `his hips are {at.Root.Position.Y} studs high`)
		for _, side in { "Left", "Right" } do
			near((at[side .. "Ankle"] * v(0, -skeleton.sole, 0)).Y, 0, 0.09, side .. " foot")
			local hand = at[side .. "Wrist"] * v(0, -skeleton.palm, 0)
			assert(hand.Y > 0.15, `his {side} hand is {hand.Y} studs high`)
			assert(hand.Z < -0.4 and hand.Z > -1.5, `his {side} hand is {-hand.Z} in front`)
			assert(at[side .. "Knee"].Position.Z < -0.4, "knees forward")
		end
		local _, pitch = lookOf(at.Neck)
		if t < 3 or t > 5.5 and t < 6 then
			up = pitch
		elseif t > 7.8 then
			down = pitch
		end
	end)
	assert(up > -12, `he looks up at {up} degrees`)
	assert(down < -45, `in the light he looks at the ground: {down} degrees`)
end)

case("the guest: her head hangs, and snaps 18 degrees aside in the light", function()
	local still, snapped
	move("Vacancy", 4, function(t)
		return { mode = "Stand", lit = t > 3 }
	end, function(at, t)
		local yaw, pitch = lookOf(at.Neck)
		assert(pitch < -25 and pitch > -60, `her head hangs {pitch} degrees`)
		if t <= 3 then
			still = yaw
		elseif t < 3.2 then
			snapped = yaw
		end
	end)
	near(math.abs(snapped - still), 18, 5, "all of it within a fifth of a second")
end)

case("their legs stay under skirt and coat, whichever way they turned", function()
	for name, room in { Vacancy = 0.27, LateCheckout = 0.3 } do
		local worst = 0
		local skeleton = skeletonOf(name)
		local figure = Figure.new(skeleton, MotionConfig.Styles[name], MotionConfig, 5)
		for i = 1, 20 * 30 do
			local feet = cf(0, -skeleton.ground, 0) * roblox.CFrame.Angles(0, math.floor(i / 90) * 1.1, 0)
			local pose = figure:walk(feet, { mode = "Stand" }, 1 / 30)
			local hips = feet * cf(skeleton.bones.Root) * pose.Root
			for _, side in { "Left", "Right" } do
				local hip = hips * cf(skeleton.bones[side .. "Hip"]) * pose[side .. "Hip"]
				local knee = hip * cf(skeleton.bones[side .. "Knee"])
				if i % 90 > 60 then
					worst = math.max(worst, -hips:PointToObjectSpace(knee.Position).Z)
				end
			end
		end
		assert(worst < room, `{name}'s knee is {worst} studs in front`)
	end
end)

case("the salesman: stands straight, and tilts his head as slowly as a clock", function()
	local least, most, fastest, last = 0, 0, 0, nil
	move("LateCheckout", 40, function(t)
		return { mode = "Stand", mustLook = true, look = v(3, 5, -20), isFrozen = t > 30 }
	end, function(at, t)
		local tilt = math.deg(math.asin(math.clamp(at.Neck.RightVector.Y, -1, 1)))
		if t > 4 and t < 30 then
			least, most = math.min(least, tilt), math.max(most, tilt)
			fastest = math.max(fastest, math.abs(tilt - last) * 30)
		elseif t > 31 then
			near(tilt, last, 0.02, "in the light even that stops")
		end
		last = tilt
	end)
	assert(least < -9 and most > 9, `from {least} to {most} degrees`)
	assert(fastest < 12, `as fast as {fastest} degrees a second`)
end)

case("they hold their breath, two or three seconds at a time", function()
	for _, name in NAMES do
		local figure = Figure.new(skeletonOf(name), MotionConfig.Styles[name], MotionConfig, 5)
		local held, longest, holds = 0, 0, 0
		for _ = 1, 90 * 30 do
			local before = figure._breath
			figure:walk(cf(0, 3, 0), { mode = "Stand" }, 1 / 30)
			if figure._breath == before then
				held += 1 / 30
				longest = math.max(longest, held)
			elseif held > 0 then
				assert(held > 1.7, `{name} only stops for {held} seconds`)
				holds, held = holds + 1, 0
			end
		end
		assert(holds >= 3 and longest < 3.3, `{name}: {holds} times, up to {longest} seconds`)
	end
end)

---------------------------------------------------------------- in the game

local function visit(night: number, options: { [string]: any }?)
	local o = options or {}
	local engine, players = boot(o.names or { "Casey" }, o.length or 1080, o.seed, function(engine)
		engine.workspace:SetAttribute("TestNight", night)
		if o.props then
			Importer.import(engine, { files = { "LastStopGhosts" } })
		end
		if o.sounds then
			Hear.import(engine)
		end
	end)
	engine.draws = o.draws ~= false
	engine.frame = 1 / 20
	return engine, players[1], players
end
local function face(player, x: number, z: number, toX: number, toZ: number)
	root(player).CFrame = roblox.CFrame.lookAt(v(x, 3.5, z), v(toX, 3.5, toZ))
end
local function ghost(engine, name: string?)
	for _, model in tagged(engine, "Ghost") do
		if not model:GetAttribute("Leaves") and (not name or model:GetAttribute("Style") == name) then
			return model
		end
	end
	return nil
end
local function placeOf(model)
	return model:GetAttribute("At").Position
end
local function gap(player, model): number
	local between = placeOf(model) - root(player).CFrame.Position
	return math.sqrt(between.X ^ 2 + between.Z ^ 2)
end
-- Turns a player to a ghost, or away from it, where they stand.
local function turn(player, model, isAway: boolean?)
	local at, own = placeOf(model), root(player).CFrame.Position
	local x, z = at.X - own.X, at.Z - own.Z
	if isAway then
		x, z = -x, -z
	end
	face(player, own.X, own.Z, own.X + x, own.Z + z)
end
-- Has one come from the test menu, somewhere the player does not look.
local function summon(engine, player, name: string)
	Play.send(engine, player, "DebugRun", `Ghost:{name}`)
	return waitUntil(engine, 30, name, function()
		return ghost(engine, name)
	end)
end
local function setState(engine, name: string, value: any)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute(name, value)
end

case(
	"the salesman comes with the rain, only closer while nobody looks, and never nearer than sixteen",
	function()
		local engine, player = visit(2, { seed = 5, draws = false })
		face(player, -50, 40, -50, 100)
		engine:run(50)
		equal(ghost(engine), nil, "he is there without rain")
		setState(engine, "TestWeather", "Storm")
		local came = waitUntil(engine, 90, "him", function()
			return ghost(engine)
		end)
		equal(came:GetAttribute("Style"), "LateCheckout")
		assert(gap(player, came) >= GhostConfig.Kinds.LateCheckout.From[1] - 1, "too near when he came")
		turn(player, came)
		engine:run(0.5)
		local at = placeOf(came)
		engine:run(8)
		equal(placeOf(came), at, "he moved while he was looked at")
		turn(player, came, true)
		engine:run(6)
		assert((placeOf(came) - at).Magnitude > 4, "he did not come closer")
		engine:run(40)
		if came.Parent and not came:GetAttribute("Leaves") then
			assert(gap(player, came) >= 16, `he is {gap(player, came)} studs away`)
		end
		assertClean(engine)
	end
)

case("walking up to him: nobody there, and nothing lost by it", function()
	local engine, player = visit(2)
	face(player, -50, 40, -50, 100)
	local came = summon(engine, player, "LateCheckout")
	local health, money = player.Character.Humanoid.Health, state(engine, "Earnings")
	turn(player, came)
	engine:run(0.3)
	local at = placeOf(came)
	face(player, at.X + 10, at.Z, at.X, at.Z)
	waitUntil(engine, 2, "him to go", function()
		return came:GetAttribute("Leaves") == "Mist"
	end)
	engine:run(GhostConfig.LeaveSeconds + 0.5)
	equal(came.Parent, nil, "his body is still there")
	equal(player.Character.Humanoid.Health, health)
	equal(state(engine, "Earnings"), money)
	equal(player:GetAttribute("Downed"), nil)
	assertClean(engine)
end)

case("light: his coat hisses, and he backs away from it", function()
	local engine, player = visit(2)
	face(player, -50, 40, -50, 100)
	local came = summon(engine, player, "LateCheckout")
	waitUntil(engine, 40, "him near by", function()
		return gap(player, came) < 40
	end)
	turn(player, came)
	engine:run(0.4)
	equal(came:GetAttribute("Lit"), nil, "without a light")
	player:SetAttribute("Flashlight", true)
	engine:run(0.4)
	equal(came:GetAttribute("Lit"), true)
	engine:run(1.4)
	equal(came:GetAttribute("Leaves"), nil, "too soon")
	engine:run(0.8)
	equal(came:GetAttribute("Leaves"), "Back")
	local before = gap(player, came)
	local drawn = came.PrimaryPart.Position
	engine:run(1)
	local own = root(player).CFrame.Position
	assert((came.PrimaryPart.Position - own).Magnitude > (drawn - own).Magnitude + 1, "he does not back away")
	equal(gap(player, came), before)
	assertClean(engine)
end)

case("a post in front of him does not hide him", function()
	local engine, player = visit(2)
	face(player, -50, 40, -50, 100)
	local came = summon(engine, player, "LateCheckout")
	-- The posts of the motel's porch are 1 stud wide, less than he is.
	local post
	for _, part in engine.workspace.Map.Motel:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.CanCollide
			and part.Size.X < 1.6
			and part.Size.Z < 1.6
			and part.Size.Y > 7
		then
			post = part.CFrame.Position
			break
		end
	end
	assert(post, "no post")
	came:SetAttribute("At", cf(post.X, 0.3, post.Z - 3))
	came:SetAttribute("Leaves", nil)
	face(player, post.X, post.Z + 22, post.X, post.Z)
	engine:run(0.4)
	local before = came.PrimaryPart.Position
	near(before.X, post.X, 0.01, "the way he stands")
	came:SetAttribute("At", cf(post.X + 2, 0.3, post.Z - 3))
	engine:run(0.4)
	equal(came.PrimaryPart.Position, before, "he moved behind a post")
	assertClean(engine)
end)

case("a post in front of him, for the server: he stands behind it as if there was none", function()
	-- He can only come to the end of the motel's walk, and there he has the first post of the porch before him.
	local engine, player = boot({ "Casey" }, 1080, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", 2)
		for _, spot in tagged(engine, "GhostSpot") do
			if spot.Name ~= "LateCheckout1" then
				spot:SetAttribute("Who", nil)
			end
		end
	end)
	player = player[1]
	engine.draws, engine.frame = false, 1 / 20
	face(player, -40, 40, 40, 100)
	local came = summon(engine, player, "LateCheckout")
	local at = placeOf(came)
	local post, best = nil, math.huge
	for _, part in engine.workspace.Map.Motel:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.CanCollide
			and part.Size.Y > 7
			and math.max(part.Size.X, part.Size.Z) < 1.6
		then
			local far = (part.CFrame.Position - at) * v(1, 0, 1)
			if far.Magnitude < best then
				post, best = part.CFrame.Position, far.Magnitude
			end
		end
	end
	local way = ((post - at) * v(1, 0, 1)).Unit
	local from = at + way * 30
	face(player, from.X, from.Z, at.X, at.Z)
	engine:run(6)
	equal(placeOf(came), at, "he moves behind a post")
	assertClean(engine)
end)

case("coming back: she never walks up to whoever turns round without a look at her", function()
	local engine, player = visit(3, { draws = false })
	face(player, -80, 24, 100, 24)
	Play.trigger(engine, engine.workspace.Map.Ghosts.Room14, player)
	Play.send(engine, player, "DebugRun", "Ghost:Vacancy")
	local least, met = math.huge, 0
	for i = 1, 10 * 60 do
		-- Forty studs along the motel and backwards again, always with the back to where she is
		local along = 45 - math.abs(i / 10 * 6 % 90 - 45)
		face(player, -80 + along, 24, 100, 24)
		engine:run(0.1)
		local here = ghost(engine, "Vacancy")
		if here and here:GetAttribute("Moving") then
			met += 1
			least = math.min(least, gap(player, here))
		end
	end
	assert(met > 10, "she never walked")
	assert(least > 21, `she walked up to {least} studs`)
	assertClean(engine)
end)

case("Room 14: she only comes to whoever asked, and follows the way they went", function()
	for _, what in { "GuestBook", "Room14" } do
		local engine, player = visit(3, { seed = 5, draws = false })
		face(player, -80, 24, -80, 60)
		engine:run(40)
		equal(ghost(engine, "Vacancy"), nil, "nobody asked yet")
		local part = engine.workspace.Map.Ghosts[what]
		local at = part.CFrame.Position
		face(player, at.X, at.Z + (if what == "Room14" then 2.5 else 4), at.X, at.Z)
		Play.trigger(engine, part, player)
		engine:run(2.5)
		assert(
			string.find(Play.notices(player), if what == "GuestBook" then "14: Hale" else "Bedsprings"),
			"no answer"
		)
		equal(part:GetAttribute("KnockedAt") ~= nil, what == "Room14")
		-- Along the motel, then across the lot
		local came, seconds, inBand = nil, 0, 0
		face(player, -85.9, 20, -80, 20)
		for i = 1, 900 do
			local walked = i / 10 * 5
			local lap = walked % 160
			local x, z, toX, toZ
			if lap < 40 then
				x, z, toX, toZ = -86 + lap, 21, 100, 21
			elseif lap < 80 then
				x, z, toX, toZ = -46, 21 + lap - 40, -46, 200
			elseif lap < 120 then
				x, z, toX, toZ = -46 - (lap - 80), 61, -200, 61
			else
				x, z, toX, toZ = -86, 61 - (lap - 120), -86, -200
			end
			face(player, x, z, toX, toZ)
			engine:run(0.1)
			local here = ghost(engine, "Vacancy")
			if here then
				came = here
				seconds += 0.1
				local far = gap(player, here)
				assert(far > 18, `she is {far} studs away`)
				inBand += if far >= 20 and far <= 34 then 0.1 else 0
				equal(here:GetAttribute("Follows"), player.UserId)
			end
		end
		assert(came, `she never came after {what}`)
		assert(seconds > 15, `she was only there for {seconds} s`)
		assert(inBand / seconds > 0.7, `only {inBand} of {seconds} s at the distance she keeps`)
		assertClean(engine)
	end
end)

case("Room 14: not on a night she is not there, and she does not come indoors", function()
	local engine, player = visit(2, { draws = false, seed = 5 })
	local part = engine.workspace.Map.Ghosts.Room14
	face(player, -85.9, 15, -85.9, 12)
	Play.trigger(engine, part, player)
	engine:run(60)
	equal(ghost(engine, "Vacancy"), nil)
	engine, player = visit(3, { draws = false, seed = 5 })
	part = engine.workspace.Map.Ghosts.Room14
	face(player, -85.9, 15, -85.9, 12)
	Play.trigger(engine, part, player)
	-- Into the store, and up and down in it
	for i = 1, 60 * 10 do
		local along = math.abs(i / 10 * 5 % 40 - 20)
		face(player, -8 + along, 14, 100, 14)
		engine:run(0.1)
		equal(ghost(engine, "Vacancy"), nil, "she came although nobody is outside")
	end
	assertClean(engine)
end)

case("the mechanic: only while the power is out, and from pillar to pillar", function()
	local engine, player = visit(4, { draws = false, seed = 5 })
	face(player, 40, 60, 100, 60)
	engine:run(30)
	equal(ghost(engine, "BayThree"), nil, "the light is on")
	setState(engine, "Power", false)
	local came = waitUntil(engine, 30, "him", function()
		return ghost(engine, "BayThree")
	end)
	local spots = {}
	for _, part in tagged(engine, "GhostSpot") do
		if part:GetAttribute("Who") == "BayThree" then
			table.insert(spots, part.CFrame.Position)
		end
	end
	-- A car or a customer can send him off. Then he comes again.
	local waits, last, moves = 0, nil, 0
	for _ = 1, 120 * 5 do
		engine:run(0.2)
		local here = ghost(engine, "BayThree")
		if here ~= came then
			came, last = here, nil
		end
		if here and not here:GetAttribute("Moving") then
			local at = placeOf(here)
			local best = math.huge
			for _, spot in spots do
				best = math.min(best, v(at.X - spot.X, 0, at.Z - spot.Z).Magnitude)
			end
			if best < 1 then
				waits += 1
				moves += if last and (last - at).Magnitude > 3 then 1 else 0
				last = at
			end
		end
	end
	assert(waits > 20 and moves >= 2, `he waited {waits} times and went on {moves} times`)
	local again = ghost(engine, "BayThree")
	if again then
		setState(engine, "Power", nil)
		turn(player, again, true)
		waitUntil(engine, 10, "him to go", function()
			return ghost(engine, "BayThree") == nil
		end)
	end
	assertClean(engine)
end)

case(
	"the Attendant comes: every one of them is gone at once, and none comes back until it is over",
	function()
		local engine, player = visit(7, { draws = false })
		face(player, -50, 40, -50, 100)
		local came = summon(engine, player, "LateCheckout")
		setState(engine, "Danger", "Warning")
		engine:run(0.3)
		equal(came:GetAttribute("Leaves"), "Fade")
		Play.send(engine, player, "DebugRun", "Ghost:BayThree")
		engine:run(20)
		equal(#tagged(engine, "Ghost"), 0)
		assertClean(engine)
	end
)

case("the end of the shift takes them with it", function()
	local engine, player = visit(4, { draws = false })
	face(player, -50, 40, -50, 100)
	summon(engine, player, "LateCheckout")
	Play.command(engine, player, "Dawn")
	waitUntil(engine, 90, "the end", function()
		return state(engine, "State") ~= "Shift"
	end)
	equal(#tagged(engine, "Ghost"), 0)
	assertClean(engine)
end)

case("the ways they walk go round things, and so does the Attendant's", function()
	local engine = visit(1, { draws = false })
	local HuntMap = engine:require(engine.game:GetService("ServerScriptService").Server.Entities.HuntMap)
	-- To the front of the store and back. Whoever can do that can get from anywhere to anywhere.
	local front = engine.workspace.Map.HuntNodes.Front
	local function check(from, to)
		local at = from.CFrame.Position
		for _, point in HuntMap.route(at, to.CFrame.Position) do
			assert(HuntMap.canWalk(at, point), `from {from.Name} to {to.Name}: through something at {at}`)
			at = point
		end
		assert((at - to.CFrame.Position).Magnitude < 1, `no way from {from.Name} to {to.Name}`)
	end
	local count = 0
	for _, tag in { "HuntNode", "GhostSpot" } do
		for _, part in tagged(engine, tag) do
			if part ~= front then
				check(part, front)
				check(front, part)
				count += 1
			end
		end
	end
	assert(count > 80, count)
end)

case("two players: he stands while one of them looks, and nobody who is down can hold him", function()
	local engine, p, players = visit(2, { names = { "Casey", "Robin" }, draws = false })
	local q = players[2]
	face(p, -50, 40, -50, 100)
	face(q, -44, 40, -44, 100)
	local came = summon(engine, p, "LateCheckout")
	turn(p, came)
	turn(q, came, true)
	engine:run(1)
	local at = placeOf(came)
	engine:run(6)
	equal(placeOf(came), at, "he moved while Casey looked")
	p:SetAttribute("Downed", engine.time + 60)
	engine:run(5)
	assert((placeOf(came) - at).Magnitude > 3, "he stands although nobody looks")
	assertClean(engine)
end)

case("cameras: whoever watches one holds everybody who is on it", function()
	local engine, p, players = visit(7, { names = { "Casey", "Robin" }, draws = false })
	local q = players[2]
	face(p, -50, 62, -50, 200) -- outside, and looks away from everything
	Play.place(q, 26, -18)
	local camera
	for _, part in tagged(engine, "CCTVCamera") do
		camera = if part:GetAttribute("Label") == "Fuel Pumps" then part.CFrame else camera
	end
	Play.send(engine, p, "DebugRun", "Ghost:BayThree")
	-- On his way from one pump to the next. Then somebody sits down at the screens.
	local came = waitUntil(engine, 100, "him between the pumps", function()
		local here = ghost(engine, "BayThree")
		local seen = here and camera:PointToObjectSpace(placeOf(here) + v(0, 3, 0))
		local isOn = here and seen.Z < -8 and seen.Z > -60 and math.abs(seen.X / seen.Z) < 0.6
		return isOn and here:GetAttribute("Moving") and here
	end)
	Play.trigger(engine, tagged(engine, "SecurityConsole")[1], q)
	Play.press(engine, Play.item(q, "Cameras", "Next"))
	engine:run(0.3)
	local at = placeOf(came)
	engine:run(12)
	equal(placeOf(came), at, "he walks on a screen that somebody watches")
	equal(came:GetAttribute("Moving"), nil)
	Play.press(engine, Play.item(q, "Cameras", "Next"))
	waitUntil(engine, 20, "him to go on", function()
		return (placeOf(came) - at).Magnitude > 2
	end)
	assertClean(engine)
end)

case("any night: two at most, always outside, never near, and nobody pays for it", function()
	local hasMetHer = false
	for seed = 1, 3 do
		local engine, _, players = visit(7, { names = { "Casey", "Robin" }, draws = false, seed = seed })
		setState(engine, "TestWeather", "Storm")
		local met, tooNear = {}, {}
		local at, goal = {}, {}
		for i, player in players do
			at[i] = v(-50 + 8 * i, 3.5, 40)
			goal[i] = at[i]
			root(player).CFrame = cf(at[i])
		end
		Play.place(players[1], -54.8, 7.5)
		Play.trigger(engine, engine.workspace.Map.Ghosts.GuestBook, players[1])
		local health = players[1].Character.Humanoid.Health
		for tick = 1, 10 * 240 do
			if tick % 900 == 600 then
				setState(engine, "Power", false)
			elseif tick % 900 == 0 then
				setState(engine, "Power", nil)
			end
			for i, player in players do
				local rest = goal[i] - at[i]
				if rest.Magnitude < 1 then
					-- Over the lot, and along the motel. Nothing to bump into there.
					goal[i] = if math.random() < 0.4
						then v(math.random(-90, -50), 3.5, 21)
						else v(math.random(-85, -30), 3.5, math.random(24, 62))
				else
					at[i] += rest.Unit * 0.9
					root(player).CFrame = roblox.CFrame.lookAt(at[i], at[i] + rest)
				end
			end
			engine:run(0.1)
			local count = 0
			for _, model in tagged(engine, "Ghost") do
				local name = model:GetAttribute("Style")
				if model:GetAttribute("Leaves") then
					continue
				end
				met[name] = true
				count += 1
				local feet = placeOf(model)
				assert(math.abs(feet.X) > 36 or feet.Z > 20 or feet.Z < -29, `{name} is in the store: {feet}`)
				assert(feet.Y > -0.5 and feet.Y < 1.5, `{name} is not on the ground: {feet}`)
				for _, player in players do
					tooNear[model] = if gap(player, model) < 13
						then (tooNear[model] or 0) + 1
						else tooNear[model]
				end
				assert((tooNear[model] or 0) <= 4, `{name} stays although somebody is with it`)
			end
			assert(count <= GhostConfig.Most, `{count} at once`)
		end
		equal(players[1].Character.Humanoid.Health, health)
		equal(players[1]:GetAttribute("Downed"), nil)
		hasMetHer = hasMetHer or met.Vacancy == true
		assert(met.LateCheckout and met.BayThree, "too few came to say anything")
		assertClean(engine)
	end
	assert(hasMetHer, "she never came")
end)

---------------------------------------------------------------- what players see and hear

-- How much of a ghost can be seen on this screen, 0 to 1, and how many of its parts there are.
local function shown(model): (number, number)
	local most, count = 0, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			if part.Transparency < 1 then
				most = math.max(most, 1 - part.LocalTransparencyModifier)
			end
		end
	end
	return most, count
end

case("on screen: they fade in and out, and with the import nothing of the plain body shows", function()
	for _, hasProps in { false, true } do
		local engine, player = visit(2, { props = hasProps })
		face(player, -50, 40, -50, 100)
		local came = summon(engine, player, "LateCheckout")
		assert(shown(came) < 0.35, "all there at once")
		engine:run(GhostConfig.Appears + 0.3)
		near((shown(came)), 1, 0.01, "all there")
		turn(player, came)
		engine:run(0.5)
		local outfit = came:FindFirstChild("Outfit")
		equal(outfit ~= nil, hasProps)
		local visible = 0
		for _, part in (outfit or came):GetChildren() do
			if part:IsA("BasePart") and part.Transparency < 1 and part.LocalTransparencyModifier == 0 then
				visible += 1
			end
		end
		equal(visible, 15, "limbs to be seen")
		if hasProps then
			for _, part in came:GetChildren() do
				if part:IsA("BasePart") then
					equal(part.LocalTransparencyModifier, 1, `{part.Name} of the plain body`)
				end
			end
		end
		local at = placeOf(came)
		face(player, at.X + 10, at.Z, at.X, at.Z)
		waitUntil(engine, 2, "him to go", function()
			return came:GetAttribute("Leaves")
		end)
		engine:run(GhostConfig.Fades.Mist + 0.2)
		equal((shown(came)), 0, "still to be seen")
		assertClean(engine)
	end
end)

-- Whether a point is on the screen, and not behind the player.
local function isOnScreen(camera, point): boolean
	local at = camera.CFrame:PointToObjectSpace(point)
	local up = math.tan(math.rad(camera.FieldOfView / 2))
	local aside = up * camera.ViewportSize.X / camera.ViewportSize.Y
	return at.Z < 0 and math.abs(at.X / at.Z) < aside and math.abs(at.Y / at.Z) < up
end

case("on screen: they stand on the ground, not over it", function()
	for _, name in NAMES do
		local engine, player = visit(7, { props = true })
		face(player, -30, 36, -30, 100)
		local came = summon(engine, player, name)
		turn(player, came)
		engine:run(2.2)
		local floor = placeOf(came).Y
		for _, side in { "Left", "Right" } do
			local foot = came:FindFirstChild(side .. "Foot")
			local sole = (foot.CFrame * v(0, -foot.Size.Y / 2, 0)).Y - floor
			near(sole, 0, 0.035, `{name}'s {side} foot over the ground`)
		end
		assertClean(engine)
	end
end)

case("on screen: nobody ever sees one move, however they look around", function()
	local walked, looks = 0, 0
	for _, name in NAMES do
		local engine, player = visit(7, { props = true })
		math.randomseed(11)
		face(player, -30, 36, -30, 100)
		local came = summon(engine, player, name)
		local heading, turnFor, was, wasSeen = 0, 0, nil, false
		local camera = engine.workspace.CurrentCamera
		for _ = 1, 20 * 60 do
			turnFor -= 1
			if turnFor <= 0 then
				turnFor = math.random(8, 50)
				heading = math.random() * 360
			end
			local own = root(player).CFrame.Position
			root(player).CFrame = cf(own) * roblox.CFrame.Angles(0, math.rad(heading), 0)
			engine:run(1 / 20)
			came = ghost(engine, name)
			if not came or not came.PrimaryPart then
				was = nil
				continue
			end
			local at = came.PrimaryPart.Position
			local isSeen = isOnScreen(camera, at) and shown(came) > 0.05
			if was then
				local step = (at - was).Magnitude
				if isSeen and wasSeen then
					looks += 1
					assert(step < 0.01, `{name} moved {step} studs in plain sight`)
				else
					walked += step
				end
			end
			was, wasSeen = at, isSeen
		end
		assertClean(engine)
	end
	assert(walked > 20, `they only went {walked} studs in all`)
	assert(looks > 200, `only {looks} looks`)
end)

case("on screen: finding one near by narrows the view and lets the heart be heard, once", function()
	for _, isCalm in { false, true } do
		local engine, player = visit(2, { sounds = true })
		if isCalm then
			player:SetAttribute("Setting_ReducedMotion", true)
			player:SetAttribute("ReducedMotion", true)
		end
		face(player, -50, 40, -50, 100)
		local came = summon(engine, player, "LateCheckout")
		waitUntil(engine, 40, "him near by", function()
			return gap(player, came) < 26
		end)
		engine:run(3)
		turn(player, came)
		local view, least = engine.workspace.CurrentCamera.FieldOfView, math.huge
		for _ = 1, 40 do
			engine:run(0.05)
			least = math.min(least, engine.workspace.CurrentCamera.FieldOfView)
		end
		if not isCalm then
			assert(view - least > 3 and view - least < 8, `the view narrows by {view - least}`)
		end
		engine:run(3)
		near(engine.workspace.CurrentCamera.FieldOfView, view, 0.6, "and opens again")
		assertClean(engine)
	end
end)

case("heard: the mechanic stops tapping when he is seen, and the coat hisses in the light", function()
	local engine, player = visit(7, { sounds = true })
	face(player, -30, 36, -30, 100)
	local came = summon(engine, player, "BayThree")
	local function heard(seconds: number, look: () -> ()): { [string]: number }
		local from = engine.time
		for _ = 1, seconds * 5 do
			look()
			engine:run(0.2)
		end
		return Hear.since(engine, from, player)
	end
	-- Wherever he went, go and stand twenty studs from him.
	local function beside(isAway: boolean)
		local at = placeOf(came)
		face(player, at.X, at.Z + 20, at.X, at.Z + (if isAway then 60 else 0))
	end
	local tapping = heard(12, function()
		beside(true)
	end)
	assert((tapping.WrenchTap or 0) >= 6, `{tapping.WrenchTap or 0} taps in 12 s`)
	beside(false)
	engine:run(1)
	local silence = heard(6, function()
		beside(false)
	end)
	equal(silence.WrenchTap, nil, "he taps while he is seen")
	equal(silence.Hydraulic, nil)

	face(player, -30, 36, -30, 100)
	came = summon(engine, player, "LateCheckout")
	turn(player, came)
	engine:run(2)
	local hum
	for _, item in came:GetDescendants() do
		hum = if item.ClassName == "Sound" and item.Name == "GhostHum" then item else hum
	end
	assert(hum and hum.IsPlaying and hum.Volume > 0, "he does not hum")
	local at = placeOf(came)
	face(player, at.X + 25, at.Z, at.X, at.Z)
	engine:run(0.5)
	player:SetAttribute("Flashlight", true)
	local lit = heard(1.4, function() end)
	equal(lit.CoatHiss, 1)
	assertClean(engine)
end)

case("heard: bare feet a moment after your own, for whoever asked about Room 14 and nobody else", function()
	local engine, p, players = visit(3, { sounds = true, names = { "Casey", "Robin" } })
	local q = players[2]
	face(p, -80, 24, 100, 24)
	face(q, -80, 32, 100, 32)
	Play.trigger(engine, engine.workspace.Map.Ghosts.Room14, p)
	Play.send(engine, p, "DebugRun", "Ghost:Vacancy")
	local from
	for i = 1, 20 * 34 do
		-- Along the motel, past the store and back over the lot, without a look back
		local along = i / 20 * 5
		face(
			p,
			-80 + math.min(along, 60),
			24 + math.max(along - 60, 0),
			if along < 60 then 200 else -20,
			if along < 60 then 24 else 300
		)
		face(
			q,
			-80 + math.min(along, 60),
			32 + math.max(along - 60, 0),
			if along < 60 then 200 else -20,
			if along < 60 then 32 else 300
		)
		engine:run(1 / 20)
		if ghost(engine, "Vacancy") and not from then
			from = engine.time
		end
	end
	assert(from, "she never came")
	local steps, asked, other = {}, {}, 0
	for _, start in engine.heard do
		if start.owner == p then
			if start.file:find("^BareStep") then
				table.insert(asked, start.at)
			elseif start.file:find("^Step") then
				table.insert(steps, start.at)
			end
		elseif start.file:find("^BareStep") or start.file:find("^NearBreath") then
			other += 1
		end
	end
	assert(#asked > 8, `{#asked} bare steps`)
	equal(other, 0, "the other player heard her too")
	for _, at in asked do
		local best = math.huge
		for _, own in steps do
			best = math.min(best, math.abs(at - own - GhostConfig.StepDelay))
		end
		assert(best < 0.11, `a bare step {best} s from where it should be`)
	end
	assertClean(engine)
end)

Check.finish()
