--[[
	The false regulars: who comes when, that exactly one thing about each is wrong and the Handbook says what is right,
	and what serving, reporting and sending the wrong one away leads to.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/impostors
]]
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Importer = require("./importer")
local Play = require("./play")
local load = require("./load")
local AnomalyConfig = load("src/shared/Config/AnomalyConfig")
local Customers = load("src/shared/Config/Customers")
local ImpostorConfig = load("src/shared/Config/ImpostorConfig")
local MotionConfig = load("src/shared/Config/MotionConfig")
local NightConfig = load("src/shared/Config/NightConfig")
local Products = load("src/shared/Config/Products")
local ResidentConfig = load("src/shared/Config/ResidentConfig")
local VoiceConfig = load("src/shared/Config/VoiceConfig")
local StoryConfig = load("src/shared/Config/StoryConfig")
local Impostors = load("src/shared/Logic/Impostors")
local Residents = load("src/shared/Logic/Residents")
local VoiceCast = load("src/shared/Logic/VoiceCast")
local case, equal, near = Check.case, Check.equal, Check.near
local boot, tagged, command, waitUntil, assertClean =
	Play.boot, Play.tagged, Play.command, Play.waitUntil, Play.assertClean
local v = roblox.Vector3.new

local PEOPLE, FAKES = ResidentConfig.People, ImpostorConfig.Fakes
local NAMES = {}
for name in PEOPLE do
	table.insert(NAMES, name)
end
table.sort(NAMES)
local RULE
for i, rule in AnomalyConfig.Rules do
	RULE = if rule.Id == ImpostorConfig.Rule then i else RULE
end

---------------------------------------------------------------- what is written about them

local function productsOf(name: string): { [string]: boolean }
	local bought = {}
	for _, errand in PEOPLE[name].Errands do
		for _, id in errand.Wants do
			bought[id] = true
		end
	end
	return bought
end

case("fakes: two for everybody, with words that fit and things that can be bought", function()
	for _, name in NAMES do
		local fakes = FAKES[name]
		equal(#fakes, 2, name)
		for _, fake in fakes do
			assert(#fake.Wants >= 1 and #fake.Wants <= 2 and #fake.Say >= 2, name)
			for _, id in fake.Wants do
				assert(Products.ById[id], id)
			end
			for _, text in fake.Say do
				assert(#text <= 52, `too long: {text}`)
			end
			assert(#fake.Wrong <= 40, fake.Wrong)
		end
	end
	for _, list in { ImpostorConfig.Caught, ImpostorConfig.Served, ImpostorConfig.Watched } do
		for _, text in list do
			assert(#text <= 52, `too long: {text}`)
		end
	end
end)

case("fakes: whoever says the right things buys the right things, and the other way round", function()
	for _, name in NAMES do
		local bought = productsOf(name)
		for _, fake in FAKES[name] do
			local strange = 0
			for _, id in fake.Wants do
				strange += if bought[id] then 0 else 1
			end
			if fake.Wrong:find("^bought") then
				assert(strange > 0, `{name} buys {table.concat(fake.Wants, " and ")} on other nights too`)
			else
				equal(strange, 0, `{name}: a second thing is wrong, what they buy`)
			end
		end
	end
end)

case("the Handbook: what it says about each is true", function()
	for _, name in NAMES do
		local known = ImpostorConfig.Known[name]
		assert(known and #known <= 90, name)
		local first = known:lower():match("^buys ([^.]+)%.")
		assert(first, `{name}: {known}`)
		local words = {
			MotorOil = "oil",
			Coffee = "coffee",
			Noodles = "noodles",
			Batteries = "batteries",
		}
		local bought = productsOf(name)
		for id in Products.ById do
			local word = words[id] or id:lower()
			equal(first:find(word, 1, true) ~= nil, bought[id] == true, `{name} and {id}`)
		end
	end
	local count = 0
	for _ in ImpostorConfig.Known do
		count += 1
	end
	equal(count, #NAMES)
end)

---------------------------------------------------------------- when they come

case("nights: none before the rule is known, none when nobody real is there", function()
	for night = 1, #NightConfig do
		for _ = 1, 200 do
			local visits = Impostors.tonight(ImpostorConfig, night, NAMES, math.random)
			if #visits > 0 then
				assert(NightConfig[night].Rules >= RULE, `Night {night} has no rule {RULE} yet`)
			end
			local seen, last = {}, 0
			for _, visit in visits do
				assert(PEOPLE[visit.Name] and not seen[visit.Name], visit.Name)
				seen[visit.Name] = true
				assert(visit.At >= last and visit.At > 0.1 and visit.At <= 0.8, visit.At)
				last = visit.At
			end
			if night < ImpostorConfig.FromNight or night == 7 then
				equal(#visits, 0)
			elseif ImpostorConfig.Nights[night] then
				equal(#visits, #ImpostorConfig.Nights[night])
			else
				assert(#visits >= 1 and #visits <= 2, #visits)
			end
		end
	end
	-- Mr. Briggs, the first one, is there himself.
	assert(table.find(ResidentConfig.Nights[4], "Briggs"))
	assert(table.find(ResidentConfig.Nights[5], "Elena"))
	assert(table.find(ResidentConfig.Nights[6], "Arthur"))
	assert(not table.find(ResidentConfig.Nights[6], "Maren"))
	-- The lucky number 1 never picks nobody.
	equal(#Impostors.tonight(ImpostorConfig, 9, NAMES, function()
		return 1
	end), 2)
end)

case("fakes come by turns, and an absence ends", function()
	equal(Impostors.fake(ImpostorConfig, "Arthur", 0), FAKES.Arthur[1])
	equal(Impostors.fake(ImpostorConfig, "Arthur", 1), FAKES.Arthur[2])
	equal(Impostors.fake(ImpostorConfig, "Arthur", 2), FAKES.Arthur[1])
	local away = { Dale = 2, Maren = 1 }
	local first = Impostors.passNight(away)
	assert(first.Dale and first.Maren and not first.Arthur)
	local second = Impostors.passNight(away)
	assert(second.Dale and not second.Maren)
	equal(next(Impostors.passNight(away)), nil)
	equal(next(away), nil)
	-- Nobody comes in their place on a night with a list, and the others can on any other night.
	local tonight = Residents.tonight(ResidentConfig, 5, math.random, { Dale = true })
	equal(table.concat(tonight, ","), "Maren,Elena")
	for _ = 1, 100 do
		local later = Residents.tonight(ResidentConfig, 8, math.random, { Dale = true, Ray = true })
		equal(#later, 3)
		assert(not table.find(later, "Dale") and not table.find(later, "Ray"))
	end
end)

case("their voices are ready in time, and there is room for them", function()
	for number, night in NightConfig do
		local list = VoiceCast.story(
			VoiceConfig,
			Customers,
			night,
			StoryConfig.Finale,
			Impostors.lines(ImpostorConfig, number)
		)
		assert(#list <= VoiceConfig.MostKept - VoiceConfig.MostReady + 10, `Night {number}: {#list} lines`)
		local texts = {}
		for _, line in list do
			texts[line.text] = line.voice
		end
		for _, entry in ImpostorConfig.Nights[number] or {} do
			for _, text in FAKES[entry.Name][1].Say do
				equal(texts[text].speed, VoiceConfig.Characters[entry.Name].Speed, text)
			end
		end
	end
end)

---------------------------------------------------------------- in the game

local function visit(who: string?, options: any?)
	local o = options or {}
	local engine, players = boot(o.names or { "Casey" }, 1080, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", o.night or 4)
		if o.props then
			Importer.import(engine, { files = { "LastStopPeople" } })
		end
		if o.sounds then
			Hear.import(engine)
		end
	end)
	engine.draws = o.draws == true
	engine.frame = 1 / 20
	if who then
		Play.send(engine, players[1], "DebugRun", `Resident:{who}`)
		engine:run(0.2)
	end
	return engine, players[1], players
end

local function find(engine, tag: string, name: string)
	for _, model in tagged(engine, tag) do
		if model:GetAttribute("Style") == name then
			return model
		end
	end
	return nil
end

-- Brings a false one in, and returns its body.
local function bring(engine, player, name: string)
	Play.send(engine, player, "DebugRun", `False:{name}`)
	return waitUntil(engine, 5, `a false {name}`, function()
		return find(engine, "Customer", name)
	end)
end

-- Waits until it stands at the register, with the player behind the counter, and sends everybody else away.
local function toCounter(engine, player, model)
	Play.place(player, 26, 8)
	Play.trigger(engine, tagged(engine, "Register")[1], player)
	local decide = Play.item(player, "Register", "Decide")
	waitUntil(engine, 240, "them at the counter", function()
		local at = model.HumanoidRootPart.Position
		if not Play.isShowing(decide) then
			return false
		elseif (at - v(18, at.Y, 8)).Magnitude > 1.7 then
			Play.press(engine, decide.Refuse)
			return false
		end
		return true
	end)
	return decide
end

-- Serves it with a robot that lets everybody in, until `isDone`.
local function serve(engine, player, isDone: () -> any)
	Bot.run(engine, { Bot.new(engine, player, { jobs = { register = true }, judges = false }) }, 400, isDone)
end

local function hasPaid(model): boolean
	return table.find(ImpostorConfig.Served, model:GetAttribute("Speech")) ~= nil
end

local function noticesOf(player): string
	return Play.notices(player)
end

for part = 1, 4 do
	local pair = { NAMES[part], NAMES[part + 4] }
	case(`{table.concat(pair, " and ")}: says and buys what is written, served without a look`, function()
		for _, name in pair do
			local engine, player = visit("None")
			for _, fake in FAKES[name] do
				local model = bring(engine, player, name)
				local from = model.HumanoidRootPart.Position
				assert(math.abs(from.X) > 90 or math.abs(from.Z) > 60, `{name} does not come from the road`)
				local said, items = {}, 0
				serve(engine, player, function()
					local text = model.Parent and model:GetAttribute("Speech")
					if text and said[#said] ~= text then
						table.insert(said, text)
					end
					local goods = model.Parent and model:GetAttribute("Goods")
					items = math.max(items, if goods then #goods:split(",") else 0)
					return model.Parent == nil
				end)
				equal(model.Parent, nil, `{name} is still here`)
				equal(items, #fake.Wants, `what {name} buys`)
				for i, text in fake.Say do
					equal(said[i], text, `{name} says`)
				end
				assert(table.find(ImpostorConfig.Served, said[#said]), `{name}: {said[#said]}`)
			end
			-- Nobody real was here, so nobody is missing.
			engine:run(20)
			assert(not noticesOf(player):find("Nobody has seen", 1, true))
			assertClean(engine)
		end
	end)
end

case("served: it goes to the real one, and when nobody looks both are gone", function()
	local engine, player = visit("Arthur", { draws = false })
	local model = bring(engine, player, "Arthur")
	assert(find(engine, "Resident", "Arthur"), "the real one has to be where he always is")
	serve(engine, player, function()
		return hasPaid(model)
	end)
	assert(hasPaid(model), "it was not served")
	local real = find(engine, "Resident", "Arthur").HumanoidRootPart.Position
	local nearest = math.huge
	-- The player stays at the register, a building away.
	waitUntil(engine, 120, "both to be gone", function()
		if model.Parent then
			nearest = math.min(nearest, (model.HumanoidRootPart.Position - real).Magnitude)
		end
		return model.Parent == nil
	end)
	assert(nearest > 2.5 and nearest < 6, `it came within {nearest} studs`)
	equal(find(engine, "Resident", "Arthur"), nil, "he is still there")
	engine:run(ImpostorConfig.NoticeSeconds + 1)
	assert(noticesOf(player):find("Nobody has seen Arthur for a while", 1, true), noticesOf(player))
	command(engine, player, "Dawn")
	waitUntil(engine, 90, "the end", function()
		return Play.state(engine, "State") ~= "Shift"
	end)
	engine:run(1)
	local results = table.concat(Bot.results(player), "\n")
	assert(results:find("Arthur is missing", 1, true), results)
	assert(results:find(`One was not Arthur. It {FAKES.Arthur[1].Wrong} (rule {RULE})`, 1, true), results)
	assertClean(engine)
end)

case("served, but watched: it gives up, and the real one is still there", function()
	local engine, player = visit("Arthur")
	local model = bring(engine, player, "Arthur")
	serve(engine, player, function()
		return hasPaid(model)
	end)
	local real = find(engine, "Resident", "Arthur")
	-- Outside the office, with nothing between them.
	local at = real.HumanoidRootPart.CFrame
	local place = at.Position + at.LookVector * 7
	local hasGivenUp = false
	waitUntil(engine, 200, "it to go", function()
		player.Character.HumanoidRootPart.CFrame =
			roblox.CFrame.lookAt(v(place.X, 3.5, place.Z), v(at.Position.X, 3.5, at.Position.Z))
		hasGivenUp = hasGivenUp or table.find(ImpostorConfig.Watched, model:GetAttribute("Speech")) ~= nil
		return model.Parent == nil
	end)
	assert(hasGivenUp, "it said nothing")
	assert(find(engine, "Resident", "Arthur"), "he was taken in plain sight")
	engine:run(20)
	assert(not noticesOf(player):find("Nobody has seen", 1, true))
	assertClean(engine)
end)

case("reported by the right rule: it leaves, and the real one never moved", function()
	local engine, player = visit("Briggs")
	local model = bring(engine, player, "Briggs")
	toCounter(engine, player, model)
	local before = Play.state(engine, "Reputation")
	Play.press(engine, Play.item(player, "Register", "Report"))
	Play.press(engine, Play.item(player, "Report", `Rule{RULE}`))
	engine:run(1)
	assert(Play.state(engine, "Reputation") >= before, "it cost something")
	assert(table.find(ImpostorConfig.Caught, model:GetAttribute("Speech")), model:GetAttribute("Speech"))
	waitUntil(engine, 90, "it gone", function()
		return model.Parent == nil
	end)
	assert(find(engine, "Resident", "Briggs"), "the real one is gone")
	-- Now the real one can come.
	Play.send(engine, player, "DebugRun", "Guest:Briggs")
	waitUntil(engine, 5, "him to get up", function()
		return find(engine, "Customer", "Briggs")
	end)
	assertClean(engine)
end)

case("the real one refused: hurt, and away for exactly two nights", function()
	-- A crew that stays for four nights. Dale is there on Night 5, by the plan.
	local engine, player = visit("Dale", { night = 5 })
	Play.send(engine, player, "DebugRun", "Guest:Dale")
	local dale = waitUntil(engine, 5, "him", function()
		return find(engine, "Customer", "Dale")
	end)
	local decide = toCounter(engine, player, dale)
	Play.press(engine, decide.Refuse)
	equal(dale:GetAttribute("Speech"), Customers.Dale.Lines.Refused[1])
	local seen = {}
	for night = 1, 4 do
		if night > 1 then
			waitUntil(engine, 60, "the lobby", function()
				return Play.state(engine, "State") == "Lobby"
			end)
			engine:run(1)
			Play.press(engine, Play.item(player, "Lobby", "Ready"))
			waitUntil(engine, 60, "the next night", function()
				return Play.state(engine, "State") == "Shift"
			end)
			engine:run(1)
			seen[night] = find(engine, "Resident", "Dale") ~= nil
		end
		command(engine, player, "Dawn")
		waitUntil(engine, 90, "the end", function()
			return Play.state(engine, "State") ~= "Shift"
		end)
		if night == 1 then
			engine:run(1)
			local results = table.concat(Bot.results(player), "\n")
			assert(results:find("Dale was sent away", 1, true), results)
		end
	end
	equal(seen[2], false, "the first night after")
	equal(seen[3], false, "the second night after")
	equal(seen[4], true, "the third night after")
	assertClean(engine)
end)

case("only one of them walks at a time", function()
	local engine, player = visit("Ray")
	bring(engine, player, "Ray")
	-- The real one stays where he is while the other is here, and no second false one comes.
	Play.send(engine, player, "DebugRun", "Guest:Ray")
	Play.send(engine, player, "DebugRun", "False:Ray")
	engine:run(3)
	local count = 0
	for _, model in tagged(engine, "Customer") do
		count += if model:GetAttribute("Style") == "Ray" then 1 else 0
	end
	equal(count, 1)
	assert(find(engine, "Resident", "Ray"))
	-- And none comes while the real one is on his feet.
	local other, casey = visit("Ray")
	Play.send(other, casey, "DebugRun", "Guest:Ray")
	other:run(3)
	Play.send(other, casey, "DebugRun", "False:Ray")
	other:run(3)
	count = 0
	for _, model in tagged(other, "Customer") do
		count += if model:GetAttribute("Style") == "Ray" then 1 else 0
	end
	equal(count, 1)
	assertClean(engine)
	assertClean(other)
end)

case("the night ends in the middle of it, and nothing stays behind", function()
	for _, seconds in { 5, 40, 90, 125 } do
		local engine, player = visit("Arthur")
		local model = bring(engine, player, "Arthur")
		local since = engine.time
		serve(engine, player, function()
			return engine.time - since > seconds
		end)
		command(engine, player, "Dawn")
		waitUntil(engine, 90, "the end", function()
			return Play.state(engine, "State") ~= "Shift"
		end)
		engine:run(ImpostorConfig.NoticeSeconds + 2)
		equal(#tagged(engine, "Customer"), 0)
		equal(#tagged(engine, "Resident"), 0)
		equal(model.Parent, nil)
		assertClean(engine)
	end
end)

---------------------------------------------------------------- what players can see and hear

case("only what can be seen or heard tells them apart: no attribute says it", function()
	local engine, player = visit("Everyone")
	local shown = { Tips = true, Silent = true } -- how the cup is held, and whether the radio answers
	for _, name in { "Arthur", "Dale", "Maren" } do
		local fake = bring(engine, player, name)
		for key in fake:GetAttributes() do
			assert(shown[key] or key ~= "Fake" and not key:find("Tell") and not key:find("False"), key)
		end
		equal(fake.Name, Customers[name] and find(engine, "Customer", name).Name)
		local prompt = waitUntil(engine, 30, "the prompt", function()
			return fake.HumanoidRootPart:FindFirstChild("ProximityPrompt")
		end)
		equal(prompt.ObjectText, PEOPLE[name].Called, "called by the name of the real one")
	end
end)

case("Mr. Briggs answers at once, and Elena hurries", function()
	local engine, player = visit("None")
	local model = bring(engine, player, "Briggs")
	local decide = Play.item(player, "Register", "Decide")
	local front, spoke = nil, nil
	Play.place(player, 26, 8)
	Play.trigger(engine, tagged(engine, "Register")[1], player)
	waitUntil(engine, 240, "a word", function()
		local at = model.HumanoidRootPart.Position
		if (at - v(18, at.Y, 8)).Magnitude < 1.7 then
			front = front or engine.time
		elseif Play.isShowing(decide) then
			Play.press(engine, decide.Refuse)
		end
		if model:GetAttribute("Speech") == FAKES.Briggs[1].Say[1] then
			spoke = engine.time
		end
		return spoke
	end)
	near(spoke - front, 0.5, 0.8, "seconds before it says anything")
	assert(spoke - front < PEOPLE.Briggs.Delay - 3)
	assert(FAKES.Elena[1].WalkSpeed > Customers.Elena.WalkSpeed * 1.6, "hardly faster than she is")
	local elena = bring(engine, player, "Elena")
	engine:run(1)
	local from = elena.HumanoidRootPart.Position
	engine:run(2)
	local speed = ((elena.HumanoidRootPart.Position - from) * v(1, 0, 1)).Magnitude / 2
	near(speed, FAKES.Elena[1].WalkSpeed, 1.5, "studs a second")
	assertClean(engine)
end)

-- How far it is from level in every situation is in tests/cast. This is whether a device draws it.
case("Maren's cup is at a slant, and only the false one's", function()
	local function wristOf(isFalse: boolean): any
		local engine, player = visit("None", { draws = true, props = true })
		local maren
		if isFalse then
			maren = bring(engine, player, "Maren")
		else
			Play.send(engine, player, "DebugRun", "Guest:Maren")
			maren = waitUntil(engine, 5, "her", function()
				return find(engine, "Customer", "Maren")
			end)
		end
		equal(maren:GetAttribute("Tips"), if isFalse then true else nil)
		engine:run(6)
		local at = maren.HumanoidRootPart.Position
		Play.place(player, at.X, at.Z + 6)
		engine:run(1)
		assertClean(engine)
		return assert(maren:FindFirstChild("RightWrist", true), "no wrist").Transform
	end
	local right, wrong = wristOf(false), wristOf(true)
	local _, turned = (right:Inverse() * wrong):ToAxisAngle()
	assert(math.deg(math.abs(turned)) > 20, `only {math.deg(turned)} degrees between them`)
end)

case("the Handbook has a page about them, from the night they come", function()
	local function pages(night: number): string
		local engine, player = visit(nil, { night = night })
		Play.press(engine, Play.item(player, "Dock", "Handbook"))
		local text = {}
		for _, label in Play.item(player, "Handbook", "Pages"):GetChildren() do
			if label:IsA("TextLabel") then
				table.insert(text, label.Text)
			end
		end
		return table.concat(text, "\n")
	end
	assert(not pages(3):find("People you know", 1, true))
	local all = pages(4)
	assert(all:find("PEOPLE YOU KNOW", 1, true) or all:find("People you know", 1, true), all)
	for _, name in NAMES do
		local line = `{Residents.shortName(PEOPLE[name])}: {ImpostorConfig.Known[name]}`
		assert(all:find(line, 1, true), line)
	end
end)

case("a crew without voices can ask who is where", function()
	local engine, player, players = visit("Arthur", { names = { "Casey", "Robin" } })
	local arthur = find(engine, "Resident", "Arthur").HumanoidRootPart.CFrame
	local at = arthur.Position + arthur.LookVector * 7
	Play.place(players[2], at.X, at.Z)
	Play.place(player, 26, 8)
	local text = "Robin: Arthur is here with me"
	Play.press(engine, Play.item(players[2], "Dock", "CallOuts"))
	Play.press(engine, Play.item(players[2], "CallOuts", "Call5"))
	engine:run(0.5)
	assert(noticesOf(player):find(text, 1, true), noticesOf(player))
	engine:run(5)
	Play.send(engine, player, "CallOut", 5)
	engine:run(0.5)
	assert(noticesOf(player):find("Casey: No regular is here", 1, true), noticesOf(player))
	assertClean(engine)
	local early, casey = visit(nil, { names = { "Casey", "Robin" }, night = 3 })
	equal(Play.item(casey, "CallOuts", "Call5").Visible, false, "of no use before the rule is known")
	assertClean(early)
end)

for _, night in { 4, 5, 6 } do
	case(`Night {night}: each comes once, from the road, and a crew that looks reports it`, function()
		local engine, players = boot({ "Casey", "Robin" }, 600, 5, function(engine)
			engine.workspace:SetAttribute("TestNight", night)
		end)
		engine.draws, engine.frame = false, 1 / 20
		local bots = {}
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		local came, known = {}, {}
		Bot.run(engine, bots, 640, function()
			for _, model in tagged(engine, "Customer") do
				local name = model:GetAttribute("Style")
				if known[model] or not PEOPLE[name] then
					continue
				end
				known[model] = true
				local at = model.HumanoidRootPart.Position
				if math.abs(at.X) > 90 or math.abs(at.Z) > 60 then
					came[name] = (came[name] or 0) + 1
				end
			end
			return Play.state(engine, "State") ~= "Shift"
		end)
		for _, entry in ImpostorConfig.Nights[night] do
			equal(came[entry.Name], 1, `Night {night}: a false {entry.Name}`)
			came[entry.Name] = nil
		end
		equal(next(came), nil, `Night {night}: somebody else came from the road`)
		engine:run(1)
		local results = table.concat(Bot.results(players[1]), "\n")
		assert(not results:find("missing", 1, true), results)
		assertClean(engine)
	end)
end

Check.finish()
