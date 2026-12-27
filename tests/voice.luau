--[[
	Tests the voices of customers: who has which voice, that they say what the bubble shows and nothing more, that
	the game never asks Roblox for too much, and that it works the same when Roblox does not answer.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/voice

	Nothing can listen here, and Roblox's service is only imitated: see Methods.AudioTextToSpeech in tests/engine.
]]
local roblox = require("@lune/roblox")
local AnomalyConfig = require("../src/shared/Config/AnomalyConfig")
local Customers = require("./load")("src/shared/Config/Customers")
local NightConfig = require("../src/shared/Config/NightConfig")
local OutfitConfig = require("./load")("src/shared/Config/OutfitConfig")
local ResidentConfig = require("./load")("src/shared/Config/ResidentConfig")
local StoryConfig = require("../src/shared/Config/StoryConfig")
local VoiceConfig = require("../src/shared/Config/VoiceConfig")
local Allowance = require("../src/shared/Logic/Allowance")
local Outfit = require("../src/shared/Logic/Outfit")
local Residents = require("../src/shared/Logic/Residents")
local VoiceCast = require("../src/shared/Logic/VoiceCast")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Play = require("./play")
local case, equal, near = Check.case, Check.equal, Check.near
local state, tagged, command, place, waitUntil, assertClean =
	Play.state, Play.tagged, Play.command, Play.place, Play.waitUntil, Play.assertClean

local CFrame = roblox.CFrame
local MINUTE = 60
local WOMEN = { ["2"] = true, ["4"] = true, ["6"] = true, ["8"] = true } -- in Roblox's list
local ENGLISH = 11 -- the voices 1 to 11 speak English

local function bootHearing(names: { string }, night: number?, prepare: ((any) -> ())?, length: number?)
	return Play.boot(names, length or 1080, night, function(engine)
		Hear.import(engine)
		if prepare then
			prepare(engine)
		end
	end)
end

local function client(engine, player, path: { string }): any
	local at = engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
	for _, name in path do
		at = at[name]
	end
	local module = nil
	engine:asClient(player, function()
		module = engine:require(at)
	end)
	return module
end
local function choose(engine, player, choice: number)
	local settings = client(engine, player, { "Settings" })
	engine:asClient(player, function()
		settings.choose("Voices", choice)
	end)
end

local function spokenBy(engine, player, model: any?): { any }
	local found = {}
	for _, line in engine.spoken do
		if line.owner == player and (not model or line.model == model) then
			table.insert(found, line)
		end
	end
	return found
end

-- Somebody to talk to, without waiting for a customer: they say what they are told.
local function dummy(engine, player, at: any): (any, any)
	local model = engine.create("Model")
	model:SetAttribute("Style", "Local")
	model:SetAttribute("VisitId", 4)
	local head = engine.create("Part")
	head.Name = "Head"
	head.CFrame = CFrame.new(at) -- here, Position alone would not move it
	head.Parent = model
	model.Parent = engine.workspace
	local voices = client(engine, player, { "Audio", "Voices" })
	return voices.speaker(model, head), model
end
local function say(engine, player, speaker, text: string): { number }
	local heard = {}
	engine:asClient(player, function()
		speaker:say(text, function(seconds)
			table.insert(heard, seconds)
		end)
	end)
	return heard
end
local function headOf(player): any
	return player.Character.Head.Position
end

---------------------------------------------------------------- who has which voice

local function checkVoice(voice: any, name: string)
	assert(voice.Id % 1 == 0 and voice.Id >= 1 and voice.Id <= ENGLISH, `{name}: the game speaks English`)
	assert(math.abs(voice.Pitch or 0) <= 12, name)
	assert((voice.Speed or 1) >= 0.5 and (voice.Speed or 1) <= 2, name)
end

case("everybody who says something has a voice that Roblox has", function()
	for name, customer in Customers do
		local voice = VoiceCast.of(VoiceConfig, name, nil, 1)
		assert(voice, `{name} has no voice`)
		for _, lines in customer.Lines do
			for _, text in lines do
				assert(#text <= 200, `{name}: Roblox speaks 300 characters, and names come on top`)
			end
		end
	end
	for name, kind in VoiceConfig.Kinds do
		assert(Customers[name], name)
		for _, voice in kind.Man do
			checkVoice(voice, name)
			assert(not WOMEN[tostring(voice.Id)], `{name}: {voice.Id} is a woman`)
		end
		for _, voice in kind.Woman or {} do
			checkVoice(voice, name)
			assert(WOMEN[tostring(voice.Id)], `{name}: {voice.Id} is a man`)
		end
	end
	for name, voice in VoiceConfig.Characters do
		checkVoice(voice, name)
		assert(OutfitConfig.Outfits[name], name)
	end
	for name in VoiceConfig.WomansHair do
		assert(OutfitConfig.Pieces[name], name)
	end
	local people = {}
	for style, customer in Customers do
		for who in customer.People or {} do
			people[who] = true
			local voice = VoiceCast.of(VoiceConfig, style, { who }, 6) :: any
			equal(WOMEN[voice.id] == true, VoiceConfig.Women[who] == true, `{who} sounds like somebody else`)
		end
	end
	for who in VoiceConfig.Women do
		assert(people[who], `{who} is nobody`)
	end
	equal(VoiceCast.of(VoiceConfig, "Nobody", nil, 1), nil)
	assert(10 ^ (VoiceConfig.Level / 20) <= 3, "Roblox's loudest")
	assert(VoiceConfig.Far > VoiceConfig.Near)
end)

case("a voice fits what the customer looks like, and is the same for everybody", function()
	local ids: { [string]: { [string]: boolean } } = {}
	for name in VoiceConfig.Kinds do
		local outfit = OutfitConfig.Outfits[name]
		ids[name] = {}
		for seed = 1, 200 do
			local pieces = outfit and Outfit.pieces(outfit.Wears, seed)
			local voice = VoiceCast.of(VoiceConfig, name, pieces, seed) :: any
			ids[name][voice.id] = true
			local again = VoiceCast.of(VoiceConfig, name, pieces, seed) :: any
			assert(voice.id == again.id and voice.differs == again.differs, "always the same")
			assert(voice.differs >= VoiceConfig.Differs[1] and voice.differs <= VoiceConfig.Differs[2])
			if pieces then
				local hasLongHair, hasBeard = false, false
				for _, piece in pieces do
					hasLongHair = hasLongHair or VoiceConfig.WomansHair[piece] == true
					hasBeard = hasBeard or piece == "Beard" or piece == "Moustache"
				end
				equal(WOMEN[voice.id] == true, hasLongHair, `{name} {seed}`)
				assert(not (hasBeard and WOMEN[voice.id]), "a beard with a woman's voice")
			end
		end
	end
	-- With the detailed body the voice follows whose body it is.
	for name, customer in Customers do
		for who in ids[name] and customer.People or {} do
			for seed = 1, 200 do
				local voice = VoiceCast.of(VoiceConfig, name, { who }, seed) :: any
				ids[name][voice.id] = true
			end
		end
	end
	for name, kind in VoiceConfig.Kinds do
		for _, list in { kind.Man, kind.Woman or {} } do
			for _, voice in list do
				assert(ids[name][tostring(voice.Id)], `{name} never speaks with {voice.Id}`)
			end
		end
	end
	-- Two of a kind, one after the other, do not sound like the same person.
	local first = VoiceCast.of(VoiceConfig, "Trucker", {}, 11) :: any
	local second = VoiceCast.of(VoiceConfig, "Trucker", {}, 12) :: any
	assert(first.id ~= second.id or math.abs(first.differs - second.differs) > 0.01)
end)

case("the common lines are whole, all different, and leave room for the others", function()
	local list, seen = VoiceCast.common(VoiceConfig, Customers), {}
	for _, line in list do
		local key = VoiceCast.key(line.voice, line.text)
		assert(not seen[key], `{key} twice`)
		seen[key] = true
		assert(not line.text:find("[{}]"), line.text)
	end
	assert(#list >= 20, #list)
	assert(#list <= VoiceConfig.MostReady - 10, `{#list} of {VoiceConfig.MostReady}`)
	assert(VoiceConfig.MostReady <= VoiceConfig.MostKept - 15, "room for what is said live")
	-- What a customer says is found again under the same key.
	local voice = VoiceCast.of(VoiceConfig, "Local", { "BunHair" }, 3) :: any
	assert(seen[VoiceCast.key(voice, Customers.Local.Lines.Greeting[1])], "a greeting is made ready")
end)

case("what tonight's guests will say is known before, and only on their night", function()
	for number, night in NightConfig do
		local list = VoiceCast.story(VoiceConfig, Customers, night, StoryConfig.Finale)
		local texts = {}
		for _, line in list do
			texts[line.text] = line.voice
		end
		assert(#list == 0 or night.Guests or night.Finale, `Night {number}`)
		for _, guest in night.Guests or {} do
			for _, text in Customers[guest.Name].Story do
				equal(texts[text].speed, VoiceConfig.Characters[guest.Name].Speed, text)
			end
		end
		if night.Finale then
			for _, text in StoryConfig.Finale.Lines do
				equal(texts[text].pitch, VoiceConfig.Characters.Attendant.Pitch, text)
			end
			for _, text in StoryConfig.Finale.Thanks do
				equal(texts[text].pitch, VoiceConfig.Characters.Freed.Pitch, text)
			end
			assert(texts[StoryConfig.Finale.Unknown] and texts[StoryConfig.Finale.Refused])
		end
	end
end)

case("an allowance holds for every minute, wherever it begins", function()
	math.randomseed(3)
	local allowance, taken, now = Allowance.new(6, MINUTE), {}, 0
	for _ = 1, 4000 do
		now += math.random() * 6
		local left = allowance:left(now)
		local isAllowed = allowance:take(now)
		equal(isAllowed, left > 0)
		if isAllowed then
			table.insert(taken, now)
		end
	end
	for i = 7, #taken do
		assert(taken[i] - taken[i - 6] >= MINUTE, "seven in a minute")
	end
	assert(#taken > 6 * now / MINUTE * 0.85, "and nearly all of it can be used")
end)

---------------------------------------------------------------- in the game

case("a customer says what the bubble shows, from their own mouth, and the mouth moves with it", function()
	local engine, players = bootHearing({ "Ana" }, Play.ENDLESS)
	local p = players[1]
	local model = Play.customerAtCounter(engine, p)
	local serial = model:GetAttribute("SpeechSerial")
	if serial then
		engine:run(2)
	end
	local line = waitUntil(engine, 5, "a voice", function()
		local spoken = spokenBy(engine, p, model)
		return spoken[#spoken]
	end)
	equal(line.text, model:GetAttribute("Speech"))
	equal(line.mouth.Name, "Head")
	equal(line.speech.AutoLocalize, false, "the bubble is English")
	local seed = model:GetAttribute("VisitId")
	local style = model:GetAttribute("Style")
	local pieces = Outfit.pieces(OutfitConfig.Outfits[style].Wears, seed)
	local voice = VoiceCast.of(VoiceConfig, style, pieces, seed) :: any
	equal(line.id, voice.id)
	near(line.speed, voice.differs, 1e-6)
	near(line.volume, 10 ^ (VoiceConfig.Level / 20), 0.02, "in the open")
	assertClean(engine)
end)

case("the bubble stays until the voice has finished", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine.early = 0.02 -- otherwise a bubble could stay for ever
	engine:run(1)
	local model = engine.create("Model")
	model:SetAttribute("Style", "Local")
	model:SetAttribute("VisitId", 4)
	local head = engine.create("Part")
	head.Name = "Head"
	head.CFrame = CFrame.new(headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	head.Parent = model
	model.Parent = engine.workspace
	engine.game:GetService("CollectionService"):AddTag(model, "Customer")
	engine:run(0.5)
	local text = ("I have been driving for a very long time. "):rep(3)
	model:SetAttribute("Speech", text)
	model:SetAttribute("SpeechSerial", 1)
	local line = waitUntil(engine, 3, "a voice", function()
		return spokenBy(engine, p, model)[1]
	end)
	assert(line.seconds > 6, "a long line")
	local bubble = head:FindFirstChild("Bubble").Speech
	engine:run(line.seconds - 0.3)
	assert(bubble.Visible, "still talking")
	engine:run(1.2)
	assert(not bubble.Visible, "finished")
	-- The next one, short: the bubble stays as long as it always did.
	model:SetAttribute("Speech", "Hm.")
	model:SetAttribute("SpeechSerial", 2)
	engine:run(3.7)
	assert(bubble.Visible)
	engine:run(0.6)
	assert(not bubble.Visible)
	assertClean(engine)
end)

case("the mouth moves for as long as the voice, and not longer", function()
	local engine, players = bootHearing({ "Ana" }, Play.ENDLESS, function(engine)
		engine.draws = true -- customers are dressed when somebody sees them
	end)
	local p = players[1]
	local model = Play.customerAtCounter(engine, p)
	engine:run(8)
	-- The mouth is the only piece that ever changes its size.
	local sizes = {}
	for _, part in model.Outfit:GetChildren() do
		sizes[part] = part.Size
	end
	-- Without a voice the mouth would stop much earlier than this voice does.
	local text = ("I have been driving for a very long time. "):rep(3)
	model:SetAttribute("Speech", text)
	model:SetAttribute("SpeechSerial", (model:GetAttribute("SpeechSerial") or 0) + 1)
	local lastMoved, began = 0, engine.time
	while engine.time - began < 14 do
		engine:run(0.1)
		if model:GetAttribute("Speech") ~= text then
			break
		end
		for part, size in sizes do
			if part.Size ~= size then
				lastMoved = engine.time
			end
		end
	end
	local spoken = spokenBy(engine, p, model)
	local line = spoken[#spoken]
	equal(line.text, text)
	near(lastMoved, line.at + line.seconds, 0.6, "the mouth stops with the voice")
	assert(line.seconds > #text * OutfitConfig.SecondsPerLetter + 1.5)
end)

case("a stare has no voice, and one who knows your name says it aloud", function()
	local engine, players = bootHearing({ "Ana" }, Play.ENDLESS)
	local p = players[1]
	local model = Play.customerAtCounter(engine, p, "KnowsName")
	local line = waitUntil(engine, 15, "a voice", function()
		local spoken = spokenBy(engine, p, model)
		return spoken[#spoken]
	end)
	waitUntil(engine, 30, "the name", function()
		for _, other in spokenBy(engine, p, model) do
			if other.text:find("Ana", 1, true) then
				line = other
				return true
			end
		end
		return false
	end)
	assert(line.id, "in the voice they have")
	engine:run(3)
	local count = #spokenBy(engine, p, model)
	Play.press(engine, Play.item(p, "Register", "Decide").Refuse)
	waitUntil(engine, 5, "a stare", function()
		return model:GetAttribute("Speech") == "..."
	end)
	engine:run(3)
	equal(#spokenBy(engine, p, model), count, "silence")
	for _, asked in engine.voices.asked do
		assert(asked.text:find("%a"), "nothing was asked for")
	end
	assertClean(engine)
end)

case("no voice gives an anomaly away", function()
	-- The voice comes from Style and VisitId alone. An anomaly of every kind has the voice that a person with the
	-- same number and clothes has, and it is played at the same loudness.
	for _, rule in AnomalyConfig.Rules do
		if rule.Regulars then
			continue -- see tests/impostors
		end
		local engine, players = bootHearing({ "Ana" }, Play.ENDLESS)
		local p = players[1]
		local model = Play.customerAtCounter(engine, p, rule.Id)
		local line = waitUntil(engine, 25, "a voice", function()
			return spokenBy(engine, p, model)[1]
		end)
		local style, seed = model:GetAttribute("Style"), model:GetAttribute("VisitId")
		local pieces = Outfit.pieces(OutfitConfig.Outfits[style].Wears, seed)
		local voice = VoiceCast.of(VoiceConfig, style, pieces, seed) :: any
		equal(line.id, voice.id, rule.Id)
		equal(line.pitch, 0, rule.Id)
		near(line.speed, voice.differs, 1e-6, rule.Id)
		near(line.filter.HighGain, 0, 3, rule.Id)
		assertClean(engine)
	end
end)

case("Earl tells his story in his own voice, one line after the other", function()
	-- On his own night, when his lines are made ready before he comes.
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", 4)
	end)
	local p = players[1]
	engine:run(150)
	command(engine, p, "Guest:Earl")
	local earl = waitUntil(engine, 30, "Earl", function()
		for _, model in Play.walkers(engine) do
			if model:GetAttribute("Style") == "Earl" then
				return model
			end
		end
		return nil
	end)
	place(p, table.unpack(Play.REGISTER_SPOT))
	local story = Customers.Earl.Story
	waitUntil(engine, 240, "the whole story", function() -- others may be in line before him
		return earl:GetAttribute("Speech") == story[#story]
	end)
	engine:run(6)
	local told, last = {}, nil
	for _, line in spokenBy(engine, p, earl) do
		equal(line.id, tostring(VoiceConfig.Characters.Earl.Id))
		equal(line.pitch, VoiceConfig.Characters.Earl.Pitch)
		if last then
			assert(line.at >= last.at + 1, "he takes his time")
		end
		last = line
		if table.find(story, line.text) then
			table.insert(told, line.text)
		end
	end
	equal(table.concat(told, " "), table.concat(story, " "), "in order, and nothing is missing")
	-- No two of his lines are heard at once.
	local playing = 0
	for _, line in spokenBy(engine, p, earl) do
		playing += if line.speech.IsPlaying then 1 else 0
	end
	assert(playing <= 1)
	assertClean(engine)
end)

---------------------------------------------------------------- the limit of Roblox

case("a busy night never asks for more than Roblox allows, and those who are close are heard", function()
	-- Three nights together: when many customers talk at once, the limit takes the voice of some of them.
	local lines, allHeard = 0, 0
	for seed = 1, 3 do
		local engine, players = bootHearing({ "Ana", "Ben" }, 8, function()
			math.randomseed(20 + seed)
		end, 330)
		local said, seen = {}, {}
		Bot.run(engine, { Bot.new(engine, players[1]), Bot.new(engine, players[2]) }, 420, function()
			for _, model in tagged(engine, "Customer") do
				local serial = model:GetAttribute("SpeechSerial")
				local mouth = model:FindFirstChild(model:GetAttribute("BubblePart") or "Head")
				if serial and seen[model] ~= serial and mouth and model:GetAttribute("Speech"):find("%a") then
					seen[model] = serial
					for _, player in players do
						local head = player.Character and player.Character:FindFirstChild("Head")
						if head and (head.Position - mouth.Position).Magnitude < VoiceConfig.Close - 2 then
							table.insert(
								said,
								{ player = player, model = model, text = model:GetAttribute("Speech") }
							)
						end
					end
				end
			end
			return state(engine, "State") == "Results"
		end)
		engine:run(3)
		equal(engine.voices.refused, 0, "refused by Roblox")
		for _, player in players do
			local asked = {}
			for _, request in engine.voices.asked do
				if request.owner == player then
					table.insert(asked, request.at)
				end
			end
			assert(#asked > 12, `{#asked} lines`)
			for i = VoiceConfig.PerMinute + 1, #asked do
				assert(asked[i] - asked[i - VoiceConfig.PerMinute] >= MINUTE - 1e-6, "too many in a minute")
			end
		end
		local heard = 0
		for _, line in said do
			for _, spoken in engine.spoken do
				if
					spoken.owner == line.player
					and spoken.model == line.model
					and spoken.text == line.text
				then
					heard += 1
					break
				end
			end
		end
		assert(#said >= 15, `only {#said} lines were said near a player`)
		lines += #said
		allHeard += heard
		-- A line that was made once is used again.
		assert(
			#engine.spoken > 0.7 * #engine.voices.asked,
			`{#engine.spoken} said, {#engine.voices.asked} made`
		)
		assertClean(engine)
	end
	print(`        ({allHeard} of {lines} lines near a player were heard)`)
	-- The false regulars say what nobody else says, and Roblox makes only so many new lines a minute: over 12 nights
	-- 79% are heard, and 83% were before them. The rest is only shown.
	-- It depends on the night: 69% to 83% in what was tried.
	assert(allHeard >= 0.65 * lines, `{allHeard} of {lines} lines were heard`)
end)

case("only so many lines stay in memory", function()
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.workspace:SetAttribute("TestShiftSeconds", 3000)
	end, 3000)
	local p = players[1]
	place(p, 0, 300) -- alone
	engine:run(1)
	local ahead = engine.workspace.CurrentCamera.CFrame.LookVector
	local speaker, model = dummy(engine, p, headOf(p) + ahead * 5)
	local folder = engine.game:GetService("SoundService").Voices
	local function count(): number
		local found = 0
		for _, child in folder:GetChildren() do
			found += if child.ClassName == "AudioTextToSpeech" then 1 else 0
		end
		return found
	end
	for i = 1, 130 do
		model.Head.CFrame = CFrame.new(headOf(p) + ahead * 5) -- the shift ends in between
		say(engine, p, speaker, `Line number {i}.`)
		engine:run(12)
		assert(count() <= VoiceConfig.MostKept, `{count()} lines after {i}`)
	end
	assert(count() >= VoiceConfig.MostKept - 1, `{count()} lines`)
	local asked = #engine.voices.asked
	say(engine, p, speaker, "Line number 130.")
	engine:run(0.1)
	equal(#engine.voices.asked, asked, "the newest is still there")
	equal(engine.voices.refused, 0)
	assertClean(engine)
end)

case("the lines of the story are made first, and kept until they are said", function()
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", 7)
	end, 3000)
	local p = players[1]
	place(p, 0, 300)
	local wanted = VoiceCast.story(VoiceConfig, Customers, NightConfig[7], StoryConfig.Finale)
	engine:run(#wanted / (VoiceConfig.PerMinute - VoiceConfig.KeepForNow) * MINUTE + 10)
	local folder = engine.game:GetService("SoundService").Voices
	local function missing(): number
		local ready = {}
		for _, child in folder:GetChildren() do
			if child.ClassName == "AudioTextToSpeech" and child.IsLoaded then
				ready[child.Text] = true
			end
		end
		local count = 0
		for _, line in wanted do
			count += if ready[line.text] then 0 else 1
		end
		return count
	end
	equal(missing(), 0, "missing at first")
	local ahead = engine.workspace.CurrentCamera.CFrame.LookVector
	local speaker, model = dummy(engine, p, headOf(p) + ahead * 5)
	for i = 1, 110 do
		model.Head.CFrame = CFrame.new(headOf(p) + ahead * 5) -- the shift ends in between
		say(engine, p, speaker, `Line number {i}.`)
		engine:run(12)
	end
	equal(missing(), 0, "missing after a long night")
	assertClean(engine)
end)

case("a text that Roblox refuses is not tried for ever, and does not stop the others", function()
	local bad = Customers.Local.Lines.Greeting[1]
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.voices.dislikes = bad
	end)
	place(players[1], 0, 300)
	engine:run(400)
	local tries, others = 0, 0
	for _, request in engine.voices.asked do
		tries += if request.text == bad then 1 else 0
		others += if request.text == bad then 0 else 1
	end
	assert(tries > 0 and tries <= 4, `{tries} tries, in two voices`)
	assert(others >= 12, `{others} others`)
	equal(#engine.errors, 0)
	equal(#engine.warnings, 0, "one line is no reason to worry")
end)

---------------------------------------------------------------- when Roblox does not answer

case("without voices the bubbles work as before, with one message and few attempts", function()
	local engine, players = bootHearing({ "Ana" }, Play.ENDLESS, function(engine)
		engine.voices.status = "Failure"
	end)
	local p = players[1]
	local model = Play.customerAtCounter(engine, p)
	engine:run(1)
	assert(model.Head.Bubble.Speech, "the bubble")
	assert(model:GetAttribute("Speech"), "something is said")
	engine:run(120)
	equal(#engine.spoken, 0)
	local told = 0
	for _, message in engine.warnings do
		told += if message:find("[Voices]", 1, true) then 1 else 0
	end
	equal(told, 1, "messages")
	assert(#engine.voices.asked <= 12, `{#engine.voices.asked} attempts`)
	equal(#engine.errors, 0)

	-- Roblox is back: so are they.
	engine.voices.status = "Success"
	waitUntil(engine, 700, "a voice", function()
		local speaker = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
		local heard = say(engine, p, speaker, "Hello again.")
		engine:run(5)
		return #heard > 0
	end)
end)

case("when others leave, Roblox allows less at once: a short silence and no false alarm", function()
	local engine, players = bootHearing({ "Ana", "Ben", "Cleo", "Dan" }, nil, nil, 3000)
	local p = players[1]
	for i, player in players do
		place(player, 20 * i, 300)
	end
	local speakers = {}
	local ahead = engine.workspace.CurrentCamera.CFrame.LookVector
	for i, player in players do
		speakers[i] = dummy(engine, player, headOf(player) + ahead * 5)
	end
	for i = 1, 6 do
		for n, player in players do
			say(engine, player, speakers[n], `Player {n}, line {i}.`)
		end
		engine:run(3)
	end
	equal(engine.voices.refused, 0, "with everybody here")
	for n = 2, 4 do
		engine:leave(players[n])
	end
	local back, silent, left = nil, 0, engine.time
	for i = 1, 20 do
		local heard = say(engine, p, speakers[1], `Now I am alone, {i}.`)
		engine:run(12)
		if #heard > 0 then
			back = back or engine.time - left
		elseif back then
			silent += 1 -- at times: lines for later are made as well
		end
	end
	assert(engine.voices.refused <= 6, `{engine.voices.refused} refused`)
	assert(back and back < 150, `silent until {back} seconds later`)
	assert(silent <= 2, `and {silent} times after that`)
	equal(#engine.warnings, 0, engine.warnings[1])
	equal(#engine.errors, 0, engine.errors[1])
end)

case("no answer at all, or a late one, never holds anybody up", function()
	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.voices.status = nil
	end)
	local p = players[1]
	place(p, 0, 300) -- alone: customers would use up what may be asked for
	engine:run(VoiceConfig.GiveUpSeconds + 5)
	local folder = engine.game:GetService("SoundService").Voices
	local speaker = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	say(engine, p, speaker, "Anybody here?")
	engine:run(VoiceConfig.GiveUpSeconds + 1)
	for _, child in folder:GetChildren() do
		assert(child.ClassName ~= "AudioTextToSpeech" or child.Text ~= "Anybody here?", "we gave up on it")
	end
	equal(#engine.spoken, 0)
	equal(#engine.errors, 0)

	-- Late: not said now, but the next time at once.
	engine.voices.status, engine.voices.delay = "Success", VoiceConfig.LateSeconds + 1
	engine:run(2 * VoiceConfig.RestSeconds + 10)
	local heard = say(engine, p, speaker, "Evening to you.")
	engine:run(VoiceConfig.LateSeconds + 3)
	equal(#heard, 0, "too late")
	heard = say(engine, p, speaker, "Evening to you.")
	equal(#heard, 1, "ready by now")
	-- Said something else in the meantime.
	engine.voices.delay = 1.5
	engine:run(20)
	local old = say(engine, p, speaker, "First thing.")
	engine:run(0.5)
	local new = say(engine, p, speaker, "Second thing.")
	engine:run(3)
	equal(#old, 0, "the first is over")
	equal(#new, 1)
	assert(#engine.errors == 0, engine.errors[1])
end)

case("a customer who has left says nothing, and leaves nothing behind", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(1)
	local function emitters(): number
		local count = 0
		for _, instance in engine.workspace:GetDescendants() do
			count += if instance.ClassName == "AudioEmitter" then 1 else 0
		end
		return count
	end
	local speaker, model = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	local heard = say(engine, p, speaker, "I will be going, then.")
	engine:run(0.3)
	model:Destroy()
	engine:run(3)
	equal(#heard, 0)
	speaker, model = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	heard = say(engine, p, speaker, "I will be going, then.")
	equal(#heard, 1)
	equal(emitters(), 1)
	model:Destroy()
	engine:run(0.2)
	equal(emitters(), 0)
	assertClean(engine)
end)

---------------------------------------------------------------- where, and whether

case("nobody is heard from far away or through a wall, and then nothing is asked for", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(2)
	local v = headOf(p)
	local function hears(at: any): (boolean, any)
		engine:run(30)
		local before = {}
		for _, request in engine.voices.asked do
			before[request] = true
		end
		local speaker = dummy(engine, p, at)
		local text = `Hello from {math.floor(at.X)} and {math.floor(at.Z)}.`
		local heard = say(engine, p, speaker, text)
		engine:run(2)
		local wasAsked = false
		for _, request in engine.voices.asked do
			wasAsked = wasAsked or (not before[request] and request.text == text)
		end
		equal(wasAsked, #heard > 0, "asked for exactly what is heard")
		return #heard > 0, engine.spoken[#engine.spoken]
	end
	local isHeard, line = hears(v + (v * 0 + engine.workspace.CurrentCamera.CFrame.LookVector * 6))
	assert(isHeard, "in the same room")
	assert(line.filter.Bypass, "clear")
	assert(
		not hears(v + engine.workspace.CurrentCamera.CFrame.LookVector * (VoiceConfig.Far + 2)),
		"far away"
	)
	-- From the backroom through one shut door: softer and duller.
	place(p, 10, -20)
	engine:run(2)
	isHeard, line = hears(v)
	assert(isHeard, "through one door")
	assert(line.volume < 0.5 * 10 ^ (VoiceConfig.Level / 20), "softer")
	assert(not line.filter.Bypass and line.filter.HighGain < -10, "and duller")
	-- From the security room, two doors or a wall away from the backroom: no word can be understood.
	local back = headOf(p)
	place(p, 25, -20)
	engine:run(2)
	assert((headOf(p) - back).Magnitude < VoiceConfig.Close, "near, but")
	assert(not hears(back), "behind a wall")
	assertClean(engine)
end)

case("the option makes them quiet or silent, also in the middle of a word", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(1)
	local speaker = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	choose(engine, p, 2)
	local heard = say(engine, p, speaker, "This is a line that takes a little while to say.")
	engine:run(1.2)
	equal(#heard, 1)
	local line = engine.spoken[#engine.spoken]
	near(line.volume, 0.4 * 10 ^ (VoiceConfig.Level / 20), 0.01, "quiet")
	assert(line.speech.IsPlaying)
	choose(engine, p, 1)
	assert(not line.speech.IsPlaying, "stops at once")
	local asked = #engine.voices.asked
	heard = say(engine, p, speaker, "This is a line that takes a little while to say.")
	say(engine, p, speaker, "And another one.")
	engine:run(60)
	equal(#heard, 0)
	equal(#engine.voices.asked, asked, "nothing is asked for")
	assertClean(engine)
end)

case("nobody talks over themselves, and two people never share one voice at the same moment", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(1)
	local ahead = engine.workspace.CurrentCamera.CFrame.LookVector
	local one = dummy(engine, p, headOf(p) + ahead * 5)
	local two = dummy(engine, p, headOf(p) + ahead * 8)
	say(engine, p, one, "It is a long way to the next town from here.")
	engine:run(1.2)
	local line = engine.spoken[#engine.spoken]
	assert(line.speech.IsPlaying)
	local other = say(engine, p, two, "It is a long way to the next town from here.")
	equal(#other, 0, "the same words in the same voice")
	assert(line.speech.IsPlaying, "the first one goes on")
	say(engine, p, one, "Never mind.")
	assert(not line.speech.IsPlaying, "their own next line comes first")
	engine:run(2)
	equal(engine.spoken[#engine.spoken].text, "Never mind.")
	-- Now it is free for the other, and comes from there.
	other = say(engine, p, two, "It is a long way to the next town from here.")
	equal(#other, 1)
	assert(engine.spoken[#engine.spoken].mouth ~= line.mouth, "from the one who says it")
	assertClean(engine)
end)

case("the voices have an ear, a room and a way out", function()
	local engine, players = bootHearing({ "Ana" })
	local p = players[1]
	place(p, 0, 6)
	engine:run(1)
	local folder = engine.game:GetService("SoundService").Voices
	local ear = engine.workspace.Terrain:FindFirstChild("Ear")
	local listener = ear:FindFirstChildOfClass("AudioListener")
	local function nextOf(from: any): any
		for _, wire in folder:GetChildren() do
			if wire.ClassName == "Wire" and wire.SourceInstance == from then
				return wire.TargetInstance
			end
		end
		return nil
	end
	local room = nextOf(listener)
	equal(room.ClassName, "AudioReverb")
	local out = nextOf(room)
	equal(out.ClassName, "AudioDeviceOutput")
	equal(out.Player, p, "only for this player")

	local speaker = dummy(engine, p, headOf(p) + engine.workspace.CurrentCamera.CFrame.LookVector * 5)
	say(engine, p, speaker, "Can you hear me?")
	engine:run(1.2)
	local emitter = engine.spoken[#engine.spoken].filter.Parent
	equal(emitter.AudioInteractionGroup, listener.AudioInteractionGroup, "the ear hears the mouth")
	assert(listener.AudioInteractionGroup ~= "", "and Roblox's own ear for voice chat does not")
	near((ear.WorldCFrame.Position - headOf(p)).Magnitude, 0, 0.5, "the ear is on the head")
	local curve = emitter:GetDistanceAttenuation()
	local last, lastVolume = 0, 2
	for _ = 1, 20 do
		local nearest = math.huge
		for distance in curve do
			nearest = if distance > last then math.min(nearest, distance) else nearest
		end
		if nearest == math.huge then
			break
		end
		assert(curve[nearest] <= lastVolume, "softer with every stud")
		last, lastVolume = nearest, curve[nearest]
	end
	near(last, VoiceConfig.Far, 0.01)
	equal(lastVolume, 0)
	equal(room.WetLevel < -5, true)
	local outside = room.DecayTime
	place(p, -20, -20)
	engine:run(4)
	assert(room.DecayTime ~= outside, "the room answers")
	assertClean(engine)
end)

case("without the sounds of the game there are no voices either, and nothing breaks", function()
	local engine, players = Play.boot({ "Ana" }, 1080, Play.ENDLESS)
	Play.customerAtCounter(engine, players[1])
	engine:run(10)
	equal(#engine.voices.asked, 0)
	equal(engine.game:GetService("SoundService"):FindFirstChild("Voices"), nil)
	assertClean(engine)
end)

case("the last guest speaks low and slow, and like a man once he is free", function()
	local him = VoiceCast.of(VoiceConfig, "Attendant", nil, 1) :: any
	local freed = VoiceCast.of(VoiceConfig, "Freed", nil, 1) :: any
	equal(him.id, freed.id, "the same man")
	assert(freed.pitch > him.pitch and freed.speed > him.speed)
	for _, text in StoryConfig.Finale.Lines do
		assert(#text < 120, text)
	end
end)

case("the regulars: what they can be asked is made ready, and a guest of the story comes first", function()
	-- The list: only of those who are here, only what can be asked tonight, one question of each in turn.
	local people = ResidentConfig.People
	local list = VoiceCast.residents(VoiceConfig, people, { "Arthur", "Maren" }, 1, Residents.topics)
	equal(list[1].text, people.Maren.Greets)
	equal(list[2].text, people.Arthur.Topics[1].Say[1])
	local count = 1
	for _, name in { "Arthur", "Maren" } do
		for _, topic in Residents.topics(people[name], 1) do
			count += #topic.Say
		end
	end
	equal(#list, count)
	for _, line in list do
		assert(line.text ~= people.Arthur.Topics[#people.Arthur.Topics].Say[1], "for a later night")
	end
	equal(#VoiceCast.residents(VoiceConfig, people, {}, 1, Residents.topics), 0)
	-- What Arthur comes for goes before the questions, and only what he wants tonight.
	local counter = { Arthur = Residents.counterLines(people.Arthur, 2, Customers.Arthur) }
	list = VoiceCast.residents(VoiceConfig, people, { "Arthur", "Maren" }, 1, Residents.topics, counter)
	equal(list[2].text, people.Arthur.Errands[2].Say[1])
	equal(list[4].text, Customers.Arthur.Lines.Thanks[1])
	equal(#list, count + #counter.Arthur)

	local engine, players = bootHearing({ "Ana" }, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", 1)
	end)
	local p = players[1]
	place(p, 60, 60)
	local function isMade(text: string): boolean
		for _, request in engine.voices.asked do
			if request.text == text then
				return true
			end
		end
		return false
	end
	engine:run(200)
	assert(isMade(people.Maren.Greets), "Maren's greeting")
	assert(isMade(people.Arthur.Errands[1].Say[1]), "what Arthur comes for")
	-- Somebody who asks one thing after the other leaves a voice for the guest who may come in now.
	local arthur
	for _, model in Play.tagged(engine, "Resident") do
		arthur = if model.Name == "Arthur" then model else arthur
	end
	local from = engine.time
	for i = 1, 12 do
		arthur:SetAttribute("Speech", `Something new, number {i}.`)
		place(p, arthur.PrimaryPart.Position.X, arthur.PrimaryPart.Position.Z + 4)
		arthur:SetAttribute("SpeechSerial", i)
		engine:run(2)
	end
	local asked = 0
	for _, request in engine.voices.asked do
		asked += if engine.time - request.at < 60 then 1 else 0
	end
	assert(asked <= VoiceConfig.PerMinute - VoiceConfig.KeepForStory, `{asked} in a minute`)
	local spoken = spokenBy(engine, p, arthur)
	assert(#spoken > 0 and spoken[#spoken].at >= from, "he has no voice at all")
	assertClean(engine)
end)

Check.finish()
