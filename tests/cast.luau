--[[
	The eight people of the motel and the coffee counter: who is there on which night, how they sit, talk, walk and
	fall silent, what is wrong with each of them, and that nothing of it touches the game itself.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/cast
	How they look can be seen in assets/props/LastStopPeople.fbx, and in Studio.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local CastManifest = load("src/shared/Config/CastManifest")
local MotionConfig = load("src/shared/Config/MotionConfig")
local Customers = load("src/shared/Config/Customers")
local Products = load("src/shared/Config/Products")
local NightConfig = load("src/shared/Config/NightConfig")
local OutfitConfig = load("src/shared/Config/OutfitConfig")
local PropManifest = load("src/shared/Config/PropManifest")
local ResidentConfig = load("src/shared/Config/ResidentConfig")
local VoiceConfig = load("src/shared/Config/VoiceConfig")
local Figure = load("src/shared/Logic/Figure")
local Residents = load("src/shared/Logic/Residents")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, command, trigger, waitUntil, assertClean =
	Play.boot, Play.tagged, Play.command, Play.trigger, Play.waitUntil, Play.assertClean
local v, cf = roblox.Vector3.new, roblox.CFrame.new

local PEOPLE = ResidentConfig.People
local NAMES = {}
for name in PEOPLE do
	table.insert(NAMES, name)
end
table.sort(NAMES)

local function spots(): { [string]: any }
	local found = {}
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	for _, part in map:GetDescendants() do
		if part:HasTag("ResidentSpot") then
			found[part:GetAttribute("Who")] = part
		end
	end
	return found
end

---------------------------------------------------------------- what is written about them

case("everyone has a place, a body, a voice, a way of moving and something to say", function()
	local at = spots()
	equal(#NAMES, 8)
	for _, name in NAMES do
		local person = PEOPLE[name]
		local style = assert(rawget(MotionConfig.Styles, name), `{name} has no style`)
		assert(at[name], `{name} has no place in the map`)
		assert(VoiceConfig.Characters[name], `{name} has no voice`)
		assert(OutfitConfig.Outfits[name], `{name} would have no face without the import`)
		for _, list in { style.Rests, style.Fidgets, style.Talks } do
			for _, pose in list do
				assert(MotionConfig.Poses[pose], `{name}: no pose called {pose}`)
			end
		end
		local limbs = 0
		for limb in CastManifest[name].Limbs do
			limbs += 1
			assert(PropManifest[name .. limb], `{name}{limb} was not built`)
		end
		equal(limbs, 15, `limbs of {name}`)
		assert(PropManifest[`{name}HeadBlink`] and PropManifest[`{name}HeadTalk`], "a head is missing")
		equal(at[name]:GetAttribute("To") ~= nil, person.Walks ~= nil, `{name} walks`)
	end
	for name in at do
		assert(PEOPLE[name], `there is a place for {name}, whom nobody knows`)
	end
end)

case("what they say fits a bubble, and every voice is their own", function()
	local voices, said = {}, {}
	for _, name in NAMES do
		local voice = VoiceConfig.Characters[name]
		local key = `{voice.Id}|{voice.Pitch}|{voice.Speed}`
		assert(not voices[key], `{name} sounds like {voices[key]}`)
		voices[key] = name
		assert(#PEOPLE[name].Topics >= 3, `{name} has little to say`)
		equal(PEOPLE[name].Topics[1].FromNight, nil, "there has to be something to ask on any night")
		local asks = {}
		for _, topic in PEOPLE[name].Topics do
			assert(#topic.Ask <= 24, `too long for a button: {topic.Ask}`)
			assert(not asks[topic.Ask], topic.Ask)
			asks[topic.Ask] = true
			assert(#topic.Say >= 1 and #topic.Say <= 2, topic.Ask)
			local lines = table.clone(topic.Say)
			table.insert(lines, PEOPLE[name].Greets)
			for _, line in lines do
				assert(#line <= 52, `{#line} letters: {line}`)
				assert(not line:find("[{}]"), "nothing is filled in here")
				assert(said[line] == nil or said[line] == name, line)
				said[line] = name
			end
		end
	end
end)

case("nights: never more than three, nobody on the last one, and everybody is met", function()
	local met = {}
	for night in NightConfig do
		for try = 1, 20 do
			local n = try * 7
			local list = Residents.tonight(ResidentConfig, night, function()
				n = n * 16807 % 2147483647
				return n / 2147483647
			end)
			assert(#list <= ResidentConfig.Most, `{#list} on night {night}`)
			local seen = {}
			for _, name in list do
				assert(PEOPLE[name] and not seen[name], name)
				seen[name] = true
				met[name] = met[name] or night
			end
		end
	end
	for _, name in NAMES do
		assert(met[name] and met[name] < 7, `{name} is not met during the story`)
	end
	equal(#ResidentConfig.Nights[7], 0, "the last night")
	equal(ResidentConfig.Nights[8], nil, "after the story it is chance")
end)

case("topics: some only come on later nights, and always in the same order", function()
	for _, name in NAMES do
		local first, last = Residents.topics(PEOPLE[name], 1), Residents.topics(PEOPLE[name], 8)
		assert(#first >= 3, `{name} on the first night`)
		equal(#last, #PEOPLE[name].Topics, name)
		for i, topic in first do
			equal(topic.FromNight, nil)
			equal(topic, last[i], "in the same order")
		end
	end
end)

case("errands: products that exist, words that fit, and spread over the night", function()
	local seen = {}
	for _, name in NAMES do
		assert(#PEOPLE[name].Errands >= 2, `{name} always wants the same`)
		for _, errand in PEOPLE[name].Errands do
			assert(#errand.Wants >= 1 and #errand.Wants <= 4 and #errand.Say >= 1, name)
			for _, id in errand.Wants do
				assert(Products.ById[id], `{name} wants {id}`)
			end
			for _, text in errand.Say do
				assert(#text <= 48 and not seen[text], text)
				seen[text] = true
			end
		end
		local customer = Customers[name]
		assert(customer.IsRegular and customer.Case.category == "Normal" and not customer.Case.tell, name)
		assert(#customer.Lines.Refused > 0, name)
	end
	math.randomseed(4)
	for _ = 1, 500 do
		local times = Residents.errandTimes(ResidentConfig, 3, math.random)
		for i, at in times do
			assert(at > 0.05 and at < 0.85, at)
			assert(i == 1 or at > times[i - 1] + 0.1, "two at once")
		end
	end
	equal(#Residents.errandTimes(ResidentConfig, 0, math.random), 0)
end)

case("coming back: only from far away, and only once", function()
	local greeting = ResidentConfig.Greeting
	local isGone, times = true, 0
	for _, distance in { 60, 15, 8, 4, 14, 8, 21, 6, 23, 15, 10, 3 } do
		local isBack
		isBack, isGone = Residents.comesBack(greeting, isGone, distance)
		times += if isBack then 1 else 0
	end
	equal(times, 2, "the first time, and after having been gone")
end)

---------------------------------------------------------------- how they move

-- The skeleton of one of them, as client/Motion/Body reads it from the joints.
local function skeletonOf(name: string)
	local joints = CastManifest[name].Joints
	local limbs = CastManifest[name].Limbs
	local bones = { Root = v(0, -1, 0) }
	for joint, before in
		{
			Waist = "Root",
			Neck = "Waist",
			LeftShoulder = "Waist",
			LeftElbow = "LeftShoulder",
			LeftWrist = "LeftElbow",
			RightShoulder = "Waist",
			RightElbow = "RightShoulder",
			RightWrist = "RightElbow",
			LeftHip = "Root",
			LeftKnee = "LeftHip",
			LeftAnkle = "LeftKnee",
			RightHip = "Root",
			RightKnee = "RightHip",
			RightAnkle = "RightKnee",
		}
	do
		bones[joint] = joints[joint] - joints[before]
	end
	return {
		bones = bones,
		ground = -(1 + joints.Root.Y),
		sole = joints.LeftAnkle.Y - limbs.LeftFoot.Middle.Y + limbs.LeftFoot.Size.Y / 2,
		foot = limbs.LeftFoot.Size.Z * 0.35,
		palm = joints.LeftWrist.Y - limbs.LeftHand.Middle.Y + limbs.LeftHand.Size.Y * 0.3,
	}
end
local ORDER = {
	{ "Waist", "Root" },
	{ "Neck", "Waist" },
	{ "LeftShoulder", "Waist" },
	{ "LeftElbow", "LeftShoulder" },
	{ "LeftWrist", "LeftElbow" },
	{ "RightShoulder", "Waist" },
	{ "RightElbow", "RightShoulder" },
	{ "RightWrist", "RightElbow" },
	{ "LeftHip", "Root" },
	{ "LeftKnee", "LeftHip" },
	{ "LeftAnkle", "LeftKnee" },
	{ "RightHip", "Root" },
	{ "RightKnee", "RightHip" },
	{ "RightAnkle", "RightKnee" },
}
local function placed(skeleton, root, pose)
	local at = { Root = root * cf(skeleton.bones.Root) * pose.Root }
	for _, link in ORDER do
		at[link[1]] = at[link[2]] * cf(skeleton.bones[link[1]]) * pose[link[1]]
	end
	return at
end
local function yawOf(frame): number
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

case("sitting: on the seat, feet on the rail, hands over the counter", function()
	for _, name in { "Tomasz", "Briggs" } do
		local spot = spots()[name]
		local seat = spot:GetAttribute("Seat")
		local skeleton = skeletonOf(name)
		local figure = Figure.new(skeleton, MotionConfig.Styles[name], MotionConfig, 5)
		local root = cf(0, -skeleton.ground, 0)
		local at
		for _ = 1, 90 do
			at = placed(skeleton, root, figure:walk(root, { mode = "Stand", seat = seat }, 1 / 30))
		end
		near(at.Root.Position.Y, seat + MotionConfig.Seat.Cushion, 0.03, `{name}'s hips`)
		for _, side in { "Left", "Right" } do
			local sole = at[side .. "Ankle"] * v(0, -skeleton.sole, 0)
			-- The rail of the counter (tools/props/motel.py): 0.69 over the floor, 1.1 in front of the stool.
			near(sole.Y, 0.69, 0.06, `{name}'s {side} foot`)
			assert(sole.Z > -1.15 and sole.Z < -0.6, `{name}'s {side} foot is {-sole.Z} in front`)
			assert(at[side .. "Knee"].Position.Z < -0.6, "the knees are in front")
			assert(at[side .. "Knee"].Position.Y < 2.9, "and under the counter")
			-- The top of the counter is 3.43 over the floor, and begins 1.15 in front of the stool.
			local palm = at[side .. "Wrist"] * v(0, -skeleton.palm, 0)
			assert(palm.Y > 3.43 and palm.Y < 4, `{name}'s {side} hand is {palm.Y} high`)
			assert(palm.Z < -1.15, `{name}'s {side} hand is only {-palm.Z} in front`)
		end
	end
end)

case("Tomasz: the chest follows the head too late. Everybody else's goes with it", function()
	local function lag(name: string): number
		local skeleton = skeletonOf(name)
		local figure = Figure.new(skeleton, MotionConfig.Styles[name], MotionConfig, 5)
		local root = cf(0, -skeleton.ground, 0)
		local head, chest
		local function reach(joint: string, share: number, last: number, list: { number }): number?
			for i, yaw in list do
				if math.abs(yaw) > share * math.abs(last) then
					return i / 30
				end
			end
			return nil
		end
		local heads, chests = {}, {}
		for i = 1, 210 do
			local input: any = { mode = "Stand", mustLook = i > 30, look = v(-6, 4.5, -3) }
			local at = placed(skeleton, root, figure:walk(root, input, 1 / 30))
			if i > 30 then
				table.insert(heads, yawOf(at.Neck))
				table.insert(chests, yawOf(at.Waist))
			end
		end
		head, chest = reach("Neck", 0.6, heads[#heads], heads), reach("Waist", 0.6, chests[#chests], chests)
		return chest - head
	end
	assert(lag("Tomasz") > 0.6, `only {lag("Tomasz")} seconds late`)
	for _, name in { "Arthur", "Maren", "Dale" } do
		assert(lag(name) < 0.3, `{name} is {lag(name)} seconds late`)
	end
end)

case("Tomasz: his breaths are not alike, and never go backwards", function()
	local function breaths(name: string): { number }
		local skeleton = skeletonOf(name)
		local figure = Figure.new(skeleton, MotionConfig.Styles[name], MotionConfig, 5)
		local root = cf(0, -skeleton.ground, 0)
		local list, count, last = {}, 0, 0
		for i = 1, 60 * 30 do
			local before = figure._breath
			figure:walk(root, { mode = "Stand" }, 1 / 30)
			assert(figure._breath > before, "it went back")
			if figure._breath >= count + 1 then
				count += 1
				table.insert(list, i / 30 - last)
				last = i / 30
			end
		end
		table.sort(list)
		return list
	end
	local his, hers = breaths("Tomasz"), breaths("Maren")
	assert(his[#his] > 1.6 * his[1], `from {his[1]} to {his[#his]} seconds`)
	near(hers[1], hers[#hers], 0.1, "hers are")
end)

-- How far the cup in her hand is from level, in degrees, whatever she does. `tips`: a false one.
local function cupOf(input: any, does: ((any, number) -> ())?): (number, number)
	local skeleton = skeletonOf("Maren")
	local figure = Figure.new(skeleton, MotionConfig.Styles.Maren, MotionConfig, 5)
	local least, most = math.huge, 0
	local z = 0
	for i = 1, 40 * 30 do
		z -= if input.mode == "Step" then 5 / 30 else 0
		local root = cf(0, -skeleton.ground, z)
		if does then
			does(figure, i)
		end
		input.look = v(6 * math.sin(i / 40), 4.5, z - 4)
		local at = placed(skeleton, root, figure:walk(root, input, 1 / 30))
		if i > 45 then
			-- The cup lies in the hand from the little finger to the thumb: see mug() in tools/props/people.py.
			local tilt = math.deg(math.acos(math.clamp(-at.RightWrist.ZVector.Y, -1, 1)))
			least, most = math.min(least, tilt), math.max(most, tilt)
		end
	end
	return least, most
end
local ON_THE_WAY: { [string]: { input: any, does: ((any, number) -> ())? } } = {
	["standing"] = { input = { mode = "Stand", mustLook = true } },
	["walking"] = { input = { mode = "Step" } },
	["with goods in her arm"] = {
		input = { mode = "Step", isBusy = true },
		does = function(figure)
			figure.layers:hold("Cradle")
		end,
	},
	["at a shelf"] = {
		input = { mode = "Stand", isBusy = true },
		does = function(figure, i)
			figure.layers:hold("Browse")
			if i % 60 == 0 then
				figure.layers:play("Reach", v(1, 4, -2))
			end
		end,
	},
	["impatient at the counter"] = { input = { mode = "Stand", mustLook = true, patience = 0.1 } },
}

for what, does in ON_THE_WAY do
	case(`Maren: her cup stays level {what}, and a false one's never is`, function()
		local _, most = cupOf(table.clone(does.input), does.does)
		assert(most < 5, `tipped by {most} degrees`)
		local input = table.clone(does.input)
		input.tips = true
		local least, worst = cupOf(input, does.does)
		assert(least > 25 and worst < 60, `between {least} and {worst} degrees`)
	end)
end

---------------------------------------------------------------- in the game

-- `night` has these people, or `who` from the test menu instead.
local function visit(night: number, who: string?, options: { [string]: any }?)
	local o = options or {}
	local engine, players = boot(o.names or { "Casey" }, 1080, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", night)
		if o.props then
			Importer.import(engine, { files = { "LastStopPeople" }, only = o.only })
		end
		if o.sounds then
			Hear.import(engine)
		end
	end)
	engine.draws = o.draws ~= false
	engine.frame = 1 / 20
	if who then
		Play.send(engine, players[1], "DebugRun", `Resident:{who}`)
		engine:run(0.2)
	end
	return engine, players[1], players
end
local function resident(engine, name: string)
	for _, model in tagged(engine, "Resident") do
		if model.Name == name then
			return model
		end
	end
	return nil
end
-- Puts a player `studs` in front of somebody, looking at them.
local function stand(player, model, studs: number)
	local at = model.PrimaryPart.CFrame
	local place = at.Position + at.LookVector * studs
	player.Character.HumanoidRootPart.CFrame =
		roblox.CFrame.lookAt(v(place.X, 3.5, place.Z), v(at.Position.X, 3.5, at.Position.Z))
end
local function setState(engine, name: string, value: any)
	engine.game:GetService("ReplicatedStorage").GameState:SetAttribute(name, value)
end

case("they come with the shift, to their own places, and go with it", function()
	for _, night in { 1, 3, 6 } do
		local engine, player = visit(night, nil, { draws = false })
		local here = {}
		local at = spots()
		for _, model in tagged(engine, "Resident") do
			table.insert(here, model.Name)
			local feet = model.PrimaryPart.Position - v(0, model.Humanoid.HipHeight + 1, 0)
			assert((feet - at[model.Name].CFrame.Position).Magnitude < 0.05, `{model.Name} is somewhere else`)
			assert(model.PrimaryPart.Anchored)
			equal(model:HasTag("Customer"), false, "nobody serves them")
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					assert(not part.CanCollide and not part.CanQuery and not part.CanTouch, part.Name)
				end
			end
		end
		local expected = table.clone(ResidentConfig.Nights[night])
		table.sort(here)
		table.sort(expected)
		equal(table.concat(here, " "), table.concat(expected, " "), `night {night}`)
		command(engine, player, "Dawn")
		waitUntil(engine, 90, "the end", function()
			return Play.state(engine, "State") ~= "Shift"
		end)
		equal(#tagged(engine, "Resident"), 0, "still there after the shift")
		assertClean(engine)
	end
end)

case("whoever stands does so on the ground, not over it", function()
	local engine, player = visit(3, "Everyone")
	local at = spots()
	for _, name in { "Arthur", "Dale", "Maren", "Sienna" } do
		local model = resident(engine, name)
		stand(player, model, 6)
		engine:run(3)
		local floor = at[name].CFrame.Position.Y
		for _, side in { "Left", "Right" } do
			local foot = model:FindFirstChild(side .. "Foot")
			local sole = (foot.CFrame * v(0, -foot.Size.Y / 2, 0)).Y - floor
			near(sole, 0, 0.035, `{name}'s {side} foot over the ground`)
		end
	end
	assertClean(engine)
end)

case("talking: each press asks the next thing, and nobody interrupts an answer", function()
	local engine, player = visit(1)
	local arthur = resident(engine, "Arthur")
	local prompt = arthur.PrimaryPart.ProximityPrompt
	local topics = Residents.topics(PEOPLE.Arthur, 1)
	stand(player, arthur, 5)
	engine:run(0.5)
	table.insert(topics, topics[1]) -- after the last one he starts again
	for _, topic in topics do
		equal(prompt.ActionText, topic.Ask)
		equal(prompt.ObjectText, PEOPLE.Arthur.Called)
		equal(prompt.Enabled, true)
		local serial = arthur:GetAttribute("SpeechSerial") or 0
		trigger(engine, arthur.PrimaryPart, player)
		equal(prompt.Enabled, false, "while he answers")
		trigger(engine, arthur.PrimaryPart, player)
		for i, line in topic.Say do
			waitUntil(engine, 8, line, function()
				return arthur:GetAttribute("SpeechSerial") == serial + i
			end)
			equal(arthur:GetAttribute("Speech"), line)
			equal(arthur.Head.Bubble.Speech.Text, line)
			equal(arthur:GetAttribute("Listens"), true)
		end
		waitUntil(engine, 8, "the next question", function()
			return prompt.Enabled
		end)
		equal(arthur:GetAttribute("SpeechSerial"), serial + #topic.Say, "said something else as well")
		equal(arthur:GetAttribute("Listens"), nil)
	end
	-- Nobody reaches out for a person as if they were a button.
	equal(player:GetAttribute("Act"), nil)
	-- From too far away, whatever a client says.
	stand(player, arthur, 30)
	local serial = arthur:GetAttribute("SpeechSerial")
	trigger(engine, arthur.PrimaryPart, player)
	engine:run(2)
	equal(arthur:GetAttribute("SpeechSerial"), serial, "heard from thirty studs away")
	assertClean(engine)
end)

case("Mr. Briggs: answers five seconds late, and shows nothing until then", function()
	local engine, player = visit(1)
	local briggs = resident(engine, "Briggs")
	stand(player, briggs, -5)
	engine:run(0.5)
	trigger(engine, briggs.PrimaryPart, player)
	equal(briggs.PrimaryPart.ProximityPrompt.Enabled, false, "the question was heard")
	engine:run(PEOPLE.Briggs.Delay - 0.6)
	equal(briggs:GetAttribute("SpeechSerial"), nil, "too early")
	equal(briggs:GetAttribute("Listens"), nil)
	engine:run(0.8)
	equal(briggs:GetAttribute("Speech"), PEOPLE.Briggs.Topics[1].Say[1])
	assertClean(engine)
end)

case("Maren: the same words to whoever comes back, whatever she was saying", function()
	local engine, player = visit(1)
	local maren = resident(engine, "Maren")
	local greeting = ResidentConfig.Greeting
	local function serial(): number
		return maren:GetAttribute("SpeechSerial") or 0
	end
	stand(player, maren, 40)
	engine:run(2)
	local before = serial()
	stand(player, maren, 7)
	engine:run(1)
	equal(serial(), before + 1)
	equal(maren:GetAttribute("Speech"), PEOPLE.Maren.Greets)
	stand(player, maren, 15)
	engine:run(greeting.Seconds)
	stand(player, maren, 7)
	engine:run(1)
	equal(serial(), before + 1, "was never gone")
	-- In the middle of an answer.
	local topic = PEOPLE.Maren.Topics[1]
	trigger(engine, maren.PrimaryPart, player)
	engine:run(0.6)
	equal(maren:GetAttribute("Speech"), topic.Say[1])
	stand(player, maren, 40)
	engine:run(0.5)
	stand(player, maren, 7)
	engine:run(0.5)
	equal(maren:GetAttribute("Speech"), PEOPLE.Maren.Greets)
	waitUntil(engine, 8, "the rest of the answer", function()
		return maren:GetAttribute("Speech") == topic.Say[2]
	end)
	assertClean(engine)
end)

case("Elena: from door to door in half steps, smoothly, and she stops for a question", function()
	local engine, player = visit(3)
	local elena = resident(engine, "Elena")
	local from = spots().Elena.CFrame.Position
	local to = spots().Elena:GetAttribute("To")
	local root = elena.PrimaryPart
	stand(player, elena, 20)
	local stops, lowest, highest, wasMoving, last = {}, math.huge, -math.huge, false, root.Position
	for _ = 1, 20 * 95 do
		engine:run(engine.frame)
		local position = root.Position
		near(position.Z, from.Z, 0.05, "off the walkway")
		local moved = (position - last).Magnitude
		assert(moved < PEOPLE.Elena.Walks.Speed * engine.frame * 1.8 + 0.02, `jumped {moved} studs`)
		last = position
		lowest, highest = math.min(lowest, position.X), math.max(highest, position.X)
		local isMoving = elena:GetAttribute("Moving") == true
		if wasMoving and not isMoving then
			table.insert(stops, position.X)
			assert((root.CFrame.LookVector - v(0, 0, -1)).Magnitude < 0.01, "faces the wall beside the door")
		end
		wasMoving = isMoving
		if not isMoving then
			assert(moved < 0.2, "slid without a step")
		end
	end
	assert(#stops >= 5, `{#stops} stops`)
	assert(lowest > to.X - 0.1 and lowest < to.X + 0.4, `only as far as {lowest}`)
	assert(highest < from.X + 0.1)
	-- A question makes her stand still, and she goes on afterwards.
	waitUntil(engine, 40, "a walk", function()
		return elena:GetAttribute("Moving")
	end)
	stand(player, elena, 4)
	engine:run(0.1)
	trigger(engine, root, player)
	engine:run(0.4)
	equal(elena:GetAttribute("Moving"), nil, "talks while she walks")
	stand(player, elena, 25)
	waitUntil(engine, 60, "a walk", function()
		return elena:GetAttribute("Moving")
	end)
	assertClean(engine)
end)

case("Elena: stays at the door while somebody stands behind her, but not for ever", function()
	local engine, player = visit(3, nil, { draws = false })
	local elena = resident(engine, "Elena")
	stand(player, elena, 5)
	local longest = PEOPLE.Elena.Walks.Seconds[2] + 0.5
	engine:run(longest)
	equal(elena:GetAttribute("Moving"), nil, "walked away from under their eyes")
	waitUntil(engine, ResidentConfig.Passing.MostSeconds - longest + 1, "her to go on", function()
		return elena:GetAttribute("Moving") == true
	end)
	assertClean(engine)
end)

case("hush: silent and looking down while he is about, or without power", function()
	for _, change in { { "Danger", "Watching", nil }, { "Power", false, true } } do
		local name, bad, good = change[1], change[2], change[3]
		local engine, player = visit(1)
		local arthur, maren = resident(engine, "Arthur"), resident(engine, "Maren")
		stand(player, arthur, 5)
		engine:run(1.5)
		local calm = arthur.Head.CFrame.LookVector.Y
		trigger(engine, arthur.PrimaryPart, player)
		engine:run(0.6)
		local serial = arthur:GetAttribute("SpeechSerial")
		setState(engine, name, bad)
		engine:run(4)
		equal(arthur:GetAttribute("SpeechSerial"), serial, "went on talking")
		equal(arthur.PrimaryPart.ProximityPrompt.Enabled, false)
		assert(arthur.Head.CFrame.LookVector.Y < calm - 0.25, "does not look down")
		stand(player, maren, 6)
		engine:run(1)
		equal(maren:GetAttribute("SpeechSerial"), nil, "greeted somebody")
		setState(engine, name, good)
		engine:run(3)
		equal(arthur.PrimaryPart.ProximityPrompt.Enabled, true, "can be asked again")
		equal(maren:GetAttribute("Speech"), PEOPLE.Maren.Greets)
		assertClean(engine)
	end
end)

---------------------------------------------------------------- what players see and hear

local function heads(model): { [string]: number }
	local seen = {}
	for _, mesh in model.Outfit:GetChildren() do
		if mesh.Weld.Part0 == model.Head then
			table.insert(seen, mesh)
		end
	end
	return seen
end

case("bodies: a mesh on each hidden limb, and one head at a time", function()
	local engine, player = visit(1, "Everyone", { props = true })
	for _, name in NAMES do
		local model = resident(engine, name)
		stand(player, model, 6)
		engine:run(0.3)
		local outfit = model.Outfit
		equal(#outfit:GetChildren(), if name == "Maren" then 15 else 17, name) -- her thighs are under a skirt
		for _, mesh in outfit:GetChildren() do
			equal(mesh.ClassName, "MeshPart")
			assert(mesh.Massless and not mesh.Anchored and not mesh.CanCollide and not mesh.CanQuery)
			equal(mesh.Weld.Part0.Parent, model)
		end
		for limb in CastManifest[name].Limbs do
			equal(model[limb].LocalTransparencyModifier, 1, `{name}'s plain {limb} shows`)
		end
		local shut, seconds = 0, 8
		for _ = 1, seconds * 20 do
			engine:run(engine.frame)
			local shown = 0
			for i, head in heads(model) do
				if head.Transparency == 0 then
					shown += 1
					equal(head.CastShadow, true)
				end
			end
			equal(shown, 1, "heads")
			shut += if heads(model)[2].Transparency == 0 then 1 else 0
		end
		assert(shut >= 1 and shut < 20, `{name}'s eyes were shut in {shut} of {seconds * 20} pictures`)
	end
	assertClean(engine)
end)

case("bodies: the mouth moves while they talk", function()
	local engine, player = visit(1, "Dale", { props = true })
	local dale = resident(engine, "Dale")
	stand(player, dale, 5)
	engine:run(0.5)
	trigger(engine, dale.PrimaryPart, player)
	engine:run(0.4)
	local changes, was = 0, nil
	for _ = 1, 25 do
		engine:run(engine.frame)
		local isOpen = heads(dale)[3].Transparency == 0
		changes += if was ~= nil and was ~= isOpen then 1 else 0
		was = isOpen
	end
	assert(changes >= 3, `{changes} times`)
	engine:run(6)
	equal(heads(dale)[3].Transparency, 1, "with an open mouth")
	assertClean(engine)
end)

case("bodies: with a piece missing, the plain one with a face stays", function()
	local only = {}
	for name in PropManifest do
		if name:find("^Dale") and name ~= "DaleLeftHand" then
			table.insert(only, name)
		end
	end
	local engine, player = visit(1, "Dale", { props = true, only = only })
	local dale = resident(engine, "Dale")
	stand(player, dale, 5)
	engine:run(1)
	equal(dale.Head.LocalTransparencyModifier, 0)
	assert(#dale.Outfit:GetChildren() > 10, "no clothes")
	for _, piece in dale.Outfit:GetChildren() do
		equal(piece.ClassName, "Part")
	end
	assertClean(engine)
end)

case("Arthur: does not blink after the question about the payphone, until you look away", function()
	local engine, player = visit(1, "Arthur", { props = true })
	local arthur = resident(engine, "Arthur")
	stand(player, arthur, 5)
	engine:run(0.5)
	while arthur.PrimaryPart.ProximityPrompt.ActionText ~= "Ask about the payphone" do
		trigger(engine, arthur.PrimaryPart, player)
		waitUntil(engine, 14, "the next question", function()
			return arthur.PrimaryPart.ProximityPrompt.Enabled
		end)
	end
	local function blinks(seconds: number): number
		local count, was = 0, false
		for _ = 1, seconds * 20 do
			engine:run(engine.frame)
			local isShut = heads(arthur)[2].Transparency == 0
			count += if isShut and not was then 1 else 0
			was = isShut
		end
		return count
	end
	assert(blinks(20) >= 3, "an ordinary man until then")
	trigger(engine, arthur.PrimaryPart, player)
	engine:run(0.6)
	equal(blinks(25), 0)
	-- Turns round.
	local root = player.Character.HumanoidRootPart
	root.CFrame = root.CFrame * roblox.CFrame.Angles(0, math.pi, 0)
	assert(blinks(1) >= 1, "at once")
	stand(player, arthur, 5)
	assert(blinks(20) >= 3, "and as before")
	assertClean(engine)
end)

case("sounds: Dale's radio answers steps, the payphone hums beside Sienna, and both can be silent", function()
	local engine, player = visit(1, "Everyone", { sounds = true })
	local function play(model, name: string)
		for _, item in model:GetDescendants() do
			if item.ClassName == "Sound" and item.Name == name then
				return item
			end
		end
		return nil
	end
	local sienna, dale = resident(engine, "Sienna"), resident(engine, "Dale")
	stand(player, sienna, 5)
	engine:run(1.5)
	local tone = assert(play(engine.workspace.Map, "DialTone"), "no dial tone")
	assert(tone.IsPlaying and tone.Volume > 0.01, "cannot be heard")
	assert(tone.Volume < 0.3, "far too loud")
	setState(engine, "Danger", "Watching")
	engine:run(2)
	assert(not tone.IsPlaying, "goes on while he is there")
	setState(engine, "Danger", nil)

	-- Standing still beside Dale, and then walking up and down beside him for one whole turn of the radio.
	local seconds = ResidentConfig.RadioSeconds
	local function crackles(isWalking: boolean): number
		local count, wasOn = 0, false
		for i = 1, (seconds.On + seconds.Off) * 20 do
			if isWalking then
				local at = dale.PrimaryPart.Position
				local aside = 3 * math.sin(i / 20 * 2.4)
				player.Character.HumanoidRootPart.CFrame = cf(at.X + 5, 3.5, at.Z + aside)
			end
			engine:run(engine.frame)
			local static = play(dale, "Static")
			local isOn = static ~= nil and static.IsPlaying and static.Volume > 0.004
			count += if isOn and not wasOn then 1 else 0
			wasOn = isOn
		end
		return count
	end
	stand(player, dale, 5)
	engine:run(1)
	equal(crackles(false), 0, "without a step")
	local count = crackles(true)
	assert(count >= 3, `{count} crackles`)
	assertClean(engine)
end)

---------------------------------------------------------------- as customers

local function customer(engine, name: string)
	for _, model in tagged(engine, "Customer") do
		if model:GetAttribute("Style") == name then
			return model
		end
	end
	return nil
end
local function countOf(engine, name: string): number
	return (if resident(engine, name) then 1 else 0) + (if customer(engine, name) then 1 else 0)
end

-- One after another, with nobody else in the store. `each` is called ten times a second until they are back.
local function visitStore(engine, player, name: string, each: ((any) -> ())?)
	local walls = {}
	for _, part in engine.workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Size.Y > 1.5 and not part:HasTag("Boundary") then
			if not part:HasTag("Door") and not part:HasTag("AutoDoor") then
				table.insert(walls, part)
			end
		end
	end
	engine.walls = walls
	table.clear(engine.collisions)
	Play.send(engine, player, "DebugRun", `Guest:{name}`)
	waitUntil(engine, 5, `{name} gets up`, function()
		equal(countOf(engine, name), 1, `{name} is in two places, or nowhere`)
		return customer(engine, name)
	end)
	Bot.run(engine, { Bot.new(engine, player, { jobs = { register = true } }) }, 400, function()
		equal(countOf(engine, name), 1, `{name} is in two places, or nowhere`)
		if each then
			each(customer(engine, name))
		end
		return resident(engine, name) ~= nil
	end)
	assert(resident(engine, name), `{name} never came back`)
	engine.walls = nil
	local met = {}
	for wall, where in engine.collisions do
		-- Whoever works at the desk stands right in front of it.
		local isBeside = false
		for _, part in { "MotelDeskBlock" } do
			isBeside = isBeside or wall:sub(-#part) == part
		end
		if not isBeside then
			table.insert(met, `{wall} at {where}`)
		end
	end
	equal(table.concat(met, ", "), "", `{name} walks through something`)
	engine:run(3)
end

for part = 1, 4 do
	local pair = { NAMES[part], NAMES[part + 4] }
	case(`{table.concat(pair, " and ")}: from their place to the counter and back`, function()
		local engine, player = visit(4, "Everyone", { draws = false })
		local at = spots()
		for _, name in pair do
			local said, items = {}, 0
			visitStore(engine, player, name, function(model)
				if not model then
					return
				end
				local text = model:GetAttribute("Speech")
				if text and said[#said] ~= text then
					table.insert(said, text)
				end
				local goods = model:GetAttribute("Goods")
				items = math.max(items, if goods then #goods:split(",") else 0)
			end)
			local errand = PEOPLE[name].Errands[1]
			equal(items, #errand.Wants, `what {name} buys`)
			for i, text in errand.Say do
				equal(said[i], text, `{name} says`)
			end
			equal(said[#said], Customers[name].Lines.Thanks[1])
			-- Back where they were, sitting if they sat, and ready to talk.
			local model = resident(engine, name)
			if not PEOPLE[name].Walks then
				local feet = model.PrimaryPart.Position - v(0, model.Humanoid.HipHeight + 1, 0)
				assert((feet - at[name].CFrame.Position).Magnitude < 0.05, `{name} is somewhere else`)
				equal(model:GetAttribute("Seat"), at[name]:GetAttribute("Seat"))
				equal(model:GetAttribute("Moving"), nil)
			end
			equal(model.PrimaryPart.ProximityPrompt.Enabled, true)
		end
		assertClean(engine)
	end)
end

case("a night: each of tonight's regulars comes once, and wants something else the next time", function()
	-- A real night, with everything that can happen in it.
	local engine, players = boot({ "Casey", "Robin" }, 600, 5, function(engine)
		engine.workspace:SetAttribute("TestNight", 2)
	end)
	engine.draws, engine.frame = false, 1 / 20
	local came, isIn = {}, {}
	local bots = {}
	for i, player in players do
		bots[i] = Bot.new(engine, player)
	end
	Bot.run(engine, bots, 620, function()
		for _, name in ResidentConfig.Nights[2] do
			local is = customer(engine, name) ~= nil
			if is and not isIn[name] then
				came[name] = (came[name] or 0) + 1
			end
			isIn[name] = is
			assert(countOf(engine, name) <= 1, `{name} is in two places`)
		end
		return Play.state(engine, "State") ~= "Shift"
	end)
	for _, name in ResidentConfig.Nights[2] do
		equal(came[name], 1, `how often {name} came`)
	end
	equal(#tagged(engine, "Resident"), 0, "still there after the shift")
	assertClean(engine)
end)

case("Mr. Briggs and Sienna: another errand the second time", function()
	local engine, player = visit(4, "Everyone", { draws = false })
	for turn = 1, 3 do
		local errand = PEOPLE.Sienna.Errands[(turn - 1) % 2 + 1]
		local hasSaid = false
		visitStore(engine, player, "Sienna", function(model)
			hasSaid = hasSaid or (model and model:GetAttribute("Speech") == errand.Say[1])
		end)
		assert(hasSaid, `turn {turn}`)
	end
	-- Mr. Briggs is as slow at the counter as anywhere else.
	local frontSince, spokeAfter = nil, nil
	local slot
	for _, part in tagged(engine, "QueueSlot") do
		slot = if part:GetAttribute("Slot") == 1 then part.Position else slot
	end
	visitStore(engine, player, "Briggs", function(model)
		if not model or spokeAfter then
			return
		end
		local isFront = ((model.HumanoidRootPart.Position - slot) * v(1, 0, 1)).Magnitude < 1.7
		if isFront and not frontSince then
			frontSince = engine.time
		end
		if frontSince and model:GetAttribute("Speech") == PEOPLE.Briggs.Errands[1].Say[1] then
			spokeAfter = engine.time - frontSince
		end
	end)
	near(
		spokeAfter,
		PEOPLE.Briggs.Delay,
		0.8, -- the last step is a slow one
		"seconds before he says anything"
	)
	assertClean(engine)
end)

case("refused: they say so, leave by the road, and are not seen again that night", function()
	local engine, player = visit(4, "Dale", { draws = false })
	Play.send(engine, player, "DebugRun", "Guest:Dale")
	local dale = waitUntil(engine, 5, "him", function()
		return customer(engine, "Dale")
	end)
	equal(dale.HumanoidRootPart:FindFirstChild("ProximityPrompt"), nil, "reported before he is on his way")
	local prompt = waitUntil(engine, 30, "his prompt", function()
		return dale.HumanoidRootPart:FindFirstChild("ProximityPrompt")
	end)
	equal(prompt.ObjectText, PEOPLE.Dale.Called)
	Play.place(player, 26, 8)
	trigger(engine, tagged(engine, "Register")[1], player)
	local decide = Play.item(player, "Register", "Decide")
	waitUntil(engine, 200, "him at the counter", function()
		local at = dale.HumanoidRootPart.Position
		if not Play.isShowing(decide) then
			return false
		elseif (at - v(18, at.Y, 8)).Magnitude > 1.7 then
			Play.press(engine, decide.Refuse) -- somebody else is before him
			return false
		end
		return true
	end)
	Play.press(engine, decide.Refuse)
	equal(dale:GetAttribute("Speech"), Customers.Dale.Lines.Refused[1])
	waitUntil(engine, 90, "him gone", function()
		return customer(engine, "Dale") == nil
	end)
	engine:run(20)
	equal(countOf(engine, "Dale"), 0)
	assertClean(engine)
end)

case("nobody gets up while they are hushed, and the end of the night is the end of it everywhere", function()
	local engine, player = visit(4, "Everyone", { draws = false })
	-- In the middle of getting up, on the way, in the store, and on the way back.
	for i, seconds in { 0.4, 6, 30, 55 } do
		if i > 1 then
			engine, player = visit(4, "Everyone", { draws = false })
		end
		for _, name in { "Tomasz", "Ray", "Elena" } do
			Play.send(engine, player, "DebugRun", `Guest:{name}`)
		end
		engine:run(seconds)
		command(engine, player, "Dawn")
		waitUntil(engine, 90, "the end", function()
			return Play.state(engine, "State") ~= "Shift"
		end)
		engine:run(5)
		equal(#tagged(engine, "Resident"), 0, "a regular after the night")
		equal(#tagged(engine, "Customer"), 0, "a customer after the night")
		assertClean(engine)
	end
	local quiet = boot({ "Casey" }, 600, 5, function(other)
		other.workspace:SetAttribute("TestNight", 2)
	end)
	quiet.draws, quiet.frame = false, 1 / 20
	-- The first of them is due after about 130 seconds. A night without power is lost after a while.
	quiet:run(80)
	setState(quiet, "Power", false)
	quiet:run(90)
	equal(Play.state(quiet, "State"), "Shift")
	for _, name in ResidentConfig.Nights[2] do
		assert(resident(quiet, name), `{name} went out in the dark`)
	end
	setState(quiet, "Power", true)
	-- The store may be full first: nobody has served anyone.
	waitUntil(quiet, 150, "somebody who gets up now", function()
		for _, name in ResidentConfig.Nights[2] do
			if customer(quiet, name) then
				return true
			end
		end
		return false
	end)
	assertClean(quiet)
end)

case("in the store they have the same detailed body, and only its root is held", function()
	local engine, player = visit(1, nil, { props = true })
	stand(player, resident(engine, "Briggs"), -7)
	engine:run(1)
	Play.send(engine, player, "DebugRun", "Guest:Briggs")
	local model = waitUntil(engine, 5, "him", function()
		return customer(engine, "Briggs")
	end)
	stand(player, model, 6)
	engine:run(1)
	local meshes, hidden = 0, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			meshes += if part.Name == "Skin" then 1 else 0
			equal(part.Anchored, part.Name == "HumanoidRootPart", part.Name)
			equal(part.CollisionGroup == "Customers" or part.Name == "Skin", true, part.Name)
		end
	end
	for limb in CastManifest.Briggs.Limbs do
		hidden += if model:FindFirstChild(limb).LocalTransparencyModifier == 1 then 1 else 0
	end
	equal(meshes, 17)
	equal(hidden, 15, "plain limbs under the detailed ones")
	assertClean(engine)
end)

case("getting up and sitting down is one movement, not a jump", function()
	local engine, player = visit(1)
	local briggs = resident(engine, "Briggs")
	stand(player, briggs, -7)
	engine:run(1)
	engine.frame = 1 / 60
	Play.send(engine, player, "DebugRun", "Guest:Briggs")
	local last, most = briggs.Head.CFrame.Position, 0
	for _ = 1, 150 do
		engine:run(1 / 60)
		local model = resident(engine, "Briggs") or customer(engine, "Briggs")
		local at = model.Head.CFrame.Position
		most = math.max(most, (at - last).Magnitude)
		last = at
	end
	print(string.format("        (his head moves %.2f studs in one frame at most)", most))
	assert(most < 0.3, `{most} studs in one frame`)
	-- And back again. He pays nobody this time: it is only about the last steps.
	engine.draws, engine.frame = false, 1 / 20
	Bot.run(engine, { Bot.new(engine, player, { jobs = { register = true } }) }, 300, function()
		local model = customer(engine, "Briggs")
		return model
			and model:GetAttribute("Speech") == Customers.Briggs.Lines.Thanks[1]
			and (model.HumanoidRootPart.Position * v(1, 0, 1) - v(16.8, 0, 0.6)).Magnitude < 14
	end)
	stand(player, customer(engine, "Briggs"), -6)
	engine.draws, engine.frame = true, 1 / 60
	engine:run(1) -- until he is drawn where he is
	last, most = customer(engine, "Briggs").Head.CFrame.Position, 0
	for _ = 1, 660 do
		engine:run(1 / 60)
		local model = resident(engine, "Briggs") or customer(engine, "Briggs")
		local at = model.Head.CFrame.Position
		most = math.max(most, (at - last).Magnitude)
		last = at
	end
	print(string.format("        (%.2f studs on the way back)", most))
	assert(resident(engine, "Briggs"):GetAttribute("Seat"), "he sits")
	assert(most < 0.35, `{most} studs in one frame`)
	assertClean(engine)
end)

case("talking to them does not touch the game", function()
	local engine, player = visit(4, "Everyone", { draws = false })
	local threat, earnings = Play.state(engine, "Danger"), Play.state(engine, "Earnings")
	for _, name in NAMES do
		local model = resident(engine, name)
		stand(player, model, 4)
		engine:run(0.3)
		if model.PrimaryPart.ProximityPrompt.Enabled then
			trigger(engine, model.PrimaryPart, player)
		end
		engine:run(1)
		equal(table.find(Play.walkers(engine), model), nil, "counts as a customer")
	end
	equal(Play.state(engine, "Danger"), threat)
	equal(Play.state(engine, "Earnings"), earnings)
	engine:leave(player)
	engine:run(2)
	equal(#tagged(engine, "Resident"), 0, "nobody is left to see them")
	assertClean(engine)
end)

Check.finish()
