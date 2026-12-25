--[[
	The campaign: the seven nights, choosing and unlocking them, the pages, the special customers and the endings.
	Boots the real place file in the stand-in engine.   Run: lune run tests/story [filter or shard]
]]
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local AchievementConfig = require("../src/shared/Config/AchievementConfig")
local AnomalyConfig = require("../src/shared/Config/AnomalyConfig")
local EventConfig = require("../src/shared/Config/EventConfig")
local NightConfig = require("../src/shared/Config/NightConfig")
local PageConfig = require("../src/shared/Config/PageConfig")
local ProgressConfig = require("../src/shared/Config/ProgressConfig")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local StoryConfig = require("../src/shared/Config/StoryConfig")
local VoiceConfig = require("../src/shared/Config/VoiceConfig")
local Director = require("../src/shared/Logic/Director")
local Profile = require("../src/shared/Logic/Profile")
local Story = require("../src/shared/Logic/Story")
local Bot = require("./bot")
local Check = require("./check")
local Engine = require("./engine")
local Hear = require("./hear")
local Play = require("./play")
local Customers = require("./load")("src/shared/Config/Customers")
local case, equal = Check.case, Check.equal
local gui, press, state, tagged = Play.gui, Play.press, Play.state, Play.tagged
local item, isShowing = Play.item, Play.isShowing
local place, trigger, waitUntil = Play.place, Play.trigger, Play.waitUntil

local LAST = StoryConfig.LastNight
local FINALE = StoryConfig.Finale

---------------------------------------------------------------- helpers

type Options = {
	night: number?, -- the highest one unlocked, which the lobby then offers
	pages: number?, -- how many each player has already found
	story: { [string]: number }?,
	length: number?, -- in seconds, instead of the night's own
	isCalm: boolean?,
	seed: number?,
}

-- A server with players in the lobby.
local function lobby(names: { string }, options: Options)
	math.randomseed(options.seed or 5)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestShiftSeconds", options.length or 0)
	engine.workspace:SetAttribute("TestCalm", options.isCalm == true)
	local story = table.clone(options.story or {})
	story.Unlocked = options.night or 1
	local pages = {}
	for i = 1, options.pages or 0 do
		pages[PageConfig[i].Id] = 1
	end
	for i in names do
		Play.given(engine.cloud, i, { story = story, pages = pages })
	end
	engine:startServer()
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	engine:run(1)
	return engine, players
end
local function begin(engine)
	for _, player in engine.players:GetPlayers() do
		press(engine, item(player, "Lobby", "Ready"))
	end
	waitUntil(engine, 10, "the shift", function()
		return state(engine, "State") == "Shift"
	end)
	engine:run(0.5)
end
local function boot(names: { string }, options: Options)
	local engine, players = lobby(names, options)
	begin(engine)
	return engine, players
end
local function choose(engine, player, name: string)
	press(engine, item(player, "Lobby", name))
end
local function saved(engine, userId: number)
	engine:run(ProgressConfig.Save.SoonSeconds + 2)
	local json = engine.cloud.values[`{ProgressConfig.Save.StudioStore}/Player_{userId}`]
	return serde.decode("json", json).profile
end
local function results(player): string
	return table.concat(Bot.results(player), " | ")
end
local function textIn(parent): string
	local texts = {}
	for _, label in parent:GetChildren() do
		if label:IsA("TextLabel") then
			table.insert(texts, label.Text)
		end
	end
	return table.concat(texts, "\n")
end
local function pagesLying(engine): { any }
	local found = {}
	for _, part in engine.workspace:GetChildren() do
		if part.Name == "Page" then
			table.insert(found, part)
		end
	end
	return found
end
local function randomSource(seed: number)
	local value = seed * 7919 % 2147483647
	return function()
		value = value * 48271 % 2147483647
		return value / 2147483647
	end
end

---------------------------------------------------------------- the texts and numbers

case("nights: complete, and only things that exist", function()
	equal(#NightConfig, LAST + 1, "seven nights and the endless one")
	local minutes = 0
	for number, night in NightConfig do
		assert(#night.Title > 0 and #night.Blurb > 0 and #night.Blurb < 50, `Night {number} text`)
		assert(
			night.Minutes >= minutes and night.Minutes <= ShiftConfig.LengthSeconds / 60,
			"nights get longer"
		)
		minutes = night.Minutes
		assert(night.Rules >= 1 and night.Rules <= #AnomalyConfig.Rules)
		for name, changes in night.Events or {} do
			local event = assert(EventConfig.Events[name], `Night {number} has unknown event {name}`)
			for key in changes do
				assert(event[key] ~= nil or key == "MustHappenBy" or key == "MostTimes", `{name}.{key}`)
			end
			local by = changes.MustHappenBy
			local first = if type(by) == "table" then by[1] else by
			assert(
				not first or first >= (changes.FromHour or event.FromHour),
				`{name} is due before it may come`
			)
		end
		for key in night.Casting or {} do
			assert(AnomalyConfig.Casting[key], `Night {number} casting {key}`)
		end
		for _, guest in night.Guests or {} do
			assert(Customers[guest.Name] and Customers[guest.Name].Case, `Night {number} guest {guest.Name}`)
			assert(guest.At > 0 and guest.At < 0.8, `{guest.Name} could come too late`)
		end
		equal(night.Finale == true, number == LAST)
	end
	equal(NightConfig[#NightConfig].Minutes * 60, ShiftConfig.LengthSeconds)
end)

case("pages: two or three a night, short, and enough to be found before the last night", function()
	local seen, perNight, before = {}, {}, 0
	for _, page in PageConfig do
		assert(not seen[page.Id] and page.Id:match("^%a+$"), page.Id)
		seen[page.Id] = true
		perNight[page.Night] = (perNight[page.Night] or 0) + 1
		before += if page.Night < LAST then 1 else 0
		assert(#page.Title > 0 and #page.Title < 48, page.Id)
		assert(#page.Lines >= 2 and #page.Lines <= 4, page.Id)
		assert(#table.concat(page.Lines, " ") < 330, `{page.Id} is too long to read while scared`)
	end
	equal(#perNight, LAST)
	for night, count in perNight do
		assert(count == 2 or count == 3, `Night {night} has {count} pages`)
	end
	assert(before >= StoryConfig.PagesForTruth + 3, "a few may be missed")
	for _, achievement in AchievementConfig do
		if achievement.Stat == "Pages" then
			equal(achievement.Need, #PageConfig, "every page")
		end
	end
	for name, ending in StoryConfig.Endings do
		equal(#ending.Lines, 4, name)
	end
end)

case("unlocking: one night at a time, for those who were there", function()
	local profile = Profile.new()
	local function survive(number: number, changes)
		local night = { number = number, survived = true, share = 1, met = 4, served = 1 }
		for key, value in changes or {} do
			night[key] = value
		end
		return Story.addNight(profile, night)
	end
	equal(Story.unlocked(profile), 1)
	equal(survive(1, { survived = false }), nil)
	equal(survive(1, { share = 0.4 }), nil)
	equal(Story.unlocked(profile), 1)
	equal(profile.story.Met1, nil, "a lost night leaves no trace")
	equal(survive(1, { share = 0.5 }), 2)
	equal(survive(1), nil, "nothing new the second time")
	equal(survive(4), 5, "came along to a friend's night")
	equal(survive(7), 8)
	equal(survive(8), nil, "the endless night is the last")
	equal(Story.unlocked(profile), 8)
	equal(profile.story.Met8, nil, "it does not count for the town")
	for _, wrong in { 0, 9, 1.5, -1, 0 / 0, math.huge, "2", true } do
		equal(Story.isNight(wrong, 8), false, tostring(wrong))
	end
	equal(Story.isNight(nil, 8), false)
	equal(Story.isNight(3, 2), false, "still locked")
	profile.story.Unlocked = 99
	equal(Story.unlocked(profile), 8, "a wrong number in the data does no harm")
end)

case("the town: every night's best try counts, and decides between Bad and Escape", function()
	local profile = Profile.new()
	local function night(number: number, met: number, served: number)
		Story.addNight(profile, { number = number, survived = true, share = 1, met = met, served = served })
	end
	equal(Story.ending(profile, false), "Escape", "nobody met, nobody let through")
	night(1, 4, 0)
	night(2, 6, 5)
	equal(Story.townShare(profile), 0.5)
	equal(Story.ending(profile, false), "Bad")
	equal(Story.ending(profile, true), "Truth", "whatever they did before")
	night(2, 6, 6)
	equal(Story.townShare(profile), 0.5, "a worse try is not kept")
	night(2, 6, 1)
	equal(Story.townShare(profile), 0.1)
	equal(Story.ending(profile, false), "Escape")
	night(2, 0, 0)
	equal(profile.story.Met2, 0)
	local texts = {}
	for _, served in { 0, 1, 3, 9 } do
		local one = Profile.new()
		one.story.Met1, one.story.Let1 = 10, served
		texts[Story.townText(one)] = true
		equal(Story.ending(one, false), if served == 9 then "Bad" else "Escape")
	end
	local count = 0
	for _ in texts do
		count += 1
	end
	equal(count, 4, "the lobby warns in steps")
end)

case("pages: kept once, counted over the crew", function()
	local a, b = Profile.new(), Profile.new()
	equal(Story.addPage(a, "JobAd"), true)
	equal(Story.addPage(a, "JobAd"), false)
	equal(Story.addPage(a, "Nonsense"), false)
	Story.addPage(a, "Letter")
	Story.addPage(b, "JobAd")
	Story.addPage(b, "TapeLog")
	equal(a.stats.Pages, 2)
	equal(Story.pagesFound({ a, b }), 3)
	equal(Story.pagesFound({}), 0)
	equal(Story.knowsEnough(StoryConfig.PagesForTruth - 1), false)
	equal(Story.knowsEnough(StoryConfig.PagesForTruth), true)
end)

case("saved before the campaign: everything is kept and the story starts at Night 1", function()
	local old = {
		version = 1,
		coins = 70,
		xp = 300,
		upgrades = { Storage = 1 },
		achievements = { FirstNight = 1 },
		stats = { Nights = 4 },
	}
	local profile = assert(Profile.load(old))
	equal(profile.version, 3)
	equal(next(profile.settings), nil)
	equal(profile.coins, 70)
	equal(profile.xp, 300)
	equal(profile.upgrades.Storage, 1)
	equal(profile.achievements.FirstNight, 1)
	equal(profile.stats.Nights, 4)
	equal(Story.unlocked(profile), 1)
	equal(Story.pagesFound({ profile }), 0)
	equal(old.version, 1, "what was read is not changed")
	local odd = Profile.load({ version = 3, story = "text", pages = { JobAd = "yes", [4] = 1 } })
	equal(Story.unlocked(odd), 1)
end)

---------------------------------------------------------------- the Night Director

case("events: 1600 simulated nights have only what each night allows, and what it promises", function()
	local cost = {}
	for number, night in NightConfig do
		local total, attendant = 0, { least = math.huge, most = 0 }
		for seed = 1, 200 do
			local random = randomSource(seed + number * 1000)
			local director = Director.new(EventConfig, random, night)
			local length, ends, visits = night.Minutes * 60, {}, 0
			for now = 0, length do
				local hour = now / length * 6
				for name, endsAt in table.clone(ends) do
					if now >= endsAt then
						ends[name] = nil
						director:finished(name, now)
					end
				end
				local name = director:update(now, { hour = hour, players = seed % 4 + 1, threat = seed % 6 })
				if name then
					local changes = if night.Events then night.Events[name] else {}
					assert(changes, `Night {number} had {name}`)
					assert(
						hour >= (changes.FromHour or EventConfig.Events[name].FromHour),
						`{name} too early`
					)
					total += EventConfig.Events[name].Cost
					ends[name] = now + 30 + random() * 60
					visits += if name == "Attendant" then 1 else 0
				end
			end
			attendant.least, attendant.most =
				math.min(attendant.least, visits), math.max(attendant.most, visits)
		end
		cost[number] = total / 200
		print(
			`        (night {number}: events worth {string.format("%.1f", cost[number])}, `
				.. `the Attendant {attendant.least} to {attendant.most} times)`
		)
		if number <= 2 then
			equal(attendant.most, 0, "not yet")
		elseif number <= 4 then
			equal(attendant.least, 1)
			equal(attendant.most, 1)
		elseif number == 5 then
			equal(attendant.least, 2)
			equal(attendant.most, 2)
		else
			assert(attendant.least >= 1)
		end
	end
	equal(cost[1], 0)
	for number = 2, LAST do
		assert(cost[number] > cost[number - 1], `Night {number} is quieter than the one before`)
	end
end)

case("events: one that may come only so often stops coming, however much room there is", function()
	local function visits(mostTimes: number?): number
		local most = 0
		for seed = 1, 40 do
			local night = {
				Events = { MissingStock = {}, Attendant = { FromHour = 0, MostTimes = mostTimes } },
				Budget = 6,
			}
			local director = Director.new(EventConfig, randomSource(seed), night)
			local count, running, endsAt = 0, nil, 0
			for now = 0, 3600 do -- a very long night
				if running and now >= endsAt then
					director:finished(running, now)
					running = nil
				end
				local name = director:update(now, { hour = now / 600, players = 4, threat = 5 })
				if name then
					running, endsAt = name, now + 20
					count += if name == "Attendant" then 1 else 0
				end
			end
			most = math.max(most, count)
		end
		return most
	end
	assert(visits(nil) > 2, "there would be room for more")
	equal(visits(1), 1)
	equal(visits(2), 2)
end)

---------------------------------------------------------------- choosing a night

case("a new player: Night 1, two rules, no events, and then Night 2", function()
	local engine, players = lobby({ "Casey" }, {})
	local p = players[1]
	local tonight, news = gui(p, "Lobby").Tonight, gui(p, "Lobby").Status.News
	equal(tonight.Night.Number.Text, "Night 1 of 7")
	equal(tonight.Night.Title.Text, "Training")
	equal(tonight.Facts.Length.Text, "10 minutes")
	equal(tonight.Facts.Found.Text, "0 of 2 pages")
	equal(tonight.Night.Previous.Visible, false)
	equal(tonight.Night.Next.Interactable, false, "there, but locked")
	equal(news.Text:find("Word from town", 1, true), nil, "no news before the first night")
	Play.send(engine, p, "ChooseNight", 2)
	equal(state(engine, "Night"), 1, "still locked")

	local handbook = textIn(item(p, "Handbook", "Pages"))
	assert(handbook:find("2. Customers face you", 1, true), handbook)
	assert(not handbook:find("3. ", 1, true), handbook)
	assert(handbook:find("torn out", 1, true) and not handbook:find("standing outside", 1, true), handbook)

	begin(engine)
	equal(state(engine, "ShiftLength"), 600)
	equal(item(p, "NightTitle", "Title").Text, "Training")
	equal(gui(p, "NightTitle").Enabled, true)
	engine:run(8)
	equal(gui(p, "NightTitle").Enabled, false)
	equal(gui(p, "Crew").Panel.Shift.Text, "Night 1, ends 6:00 AM")

	-- Rules that are not in force cannot be reported.
	Play.customerAtCounter(engine, p, "FacesAway")
	press(engine, item(p, "Register", "Report"))
	equal(item(p, "Report", "Rule2").Visible, true)
	equal(item(p, "Report", "Rule3").Visible, false)
	Play.send(engine, p, "ReportSubmit", 3)
	assert(not Play.notices(p):find("not a person", 1, true), Play.notices(p))
	press(engine, item(p, "Register", "Refuse"))

	Bot.run(engine, { Bot.new(engine, p) }, 620, function()
		return state(engine, "State") == "Results"
	end)
	equal(item(p, "Results", "Title").Text, "Night survived")
	equal(item(p, "Results", "Detail").Text, "Night 1: Training ended at 6:00 AM")
	assert(results(p):find("Night 2: Small things is unlocked", 1, true), results(p))
	equal(engine.warned and engine.warned.Warning, nil)
	waitUntil(engine, 20, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	equal(tonight.Night.Number.Text, "Night 2 of 7")
	equal(tonight.Night.Title.Text, "Small things")
	assert(news.Text:find("Word from town", 1, true), news.Text)
	assert(textIn(item(p, "Handbook", "Pages")):find("4. ", 1, true))
	equal(saved(engine, 1).story.Unlocked, 2)
	Play.assertClean(engine)
end)

case("choosing: any night one of the crew has, and everyone is asked again", function()
	math.randomseed(5)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestCalm", true)
	Play.given(engine.cloud, 1, { story = { Unlocked = 5 } })
	engine:startServer()
	local casey = engine:join("Casey", 1)
	engine:run(1)
	equal(state(engine, "Night"), 5, "the first to come continues where they were")
	local robin = engine:join("Robin", 2)
	engine:run(1)
	equal(state(engine, "Night"), 5, "a friend changes nothing")
	equal(state(engine, "Unlocked"), 5)

	press(engine, item(casey, "Lobby", "Ready"))
	equal(casey:GetAttribute("Ready"), true)
	choose(engine, robin, "Previous")
	equal(state(engine, "Night"), 4)
	equal(casey:GetAttribute("Ready"), false, "they agreed to another night")
	for _, wrong in { 0, 6, 8, 2.5, -1, 0 / 0, "4", {} } do
		Play.send(engine, robin, "ChooseNight", wrong)
		engine:run(0.6)
		equal(state(engine, "Night"), 4, tostring(wrong))
	end
	Play.send(engine, robin, "ChooseNight", 5)
	engine:run(0.2)
	equal(state(engine, "Night"), 5)

	-- Not once the countdown has begun, nor during the shift.
	for _, player in { casey, robin } do
		press(engine, item(player, "Lobby", "Ready"))
	end
	equal(state(engine, "State"), "Intermission")
	equal(item(casey, "Lobby", "Previous").Visible, false)
	Play.send(engine, robin, "ChooseNight", 2)
	engine:run(7)
	equal(state(engine, "State"), "Shift")
	equal(state(engine, "Night"), 5)
	Play.send(engine, robin, "ChooseNight", 2)
	engine:run(1)
	-- Tonight stays what it is, even when the one who unlocked it goes home.
	engine:leave(casey)
	engine:run(1)
	equal(state(engine, "Night"), 5)
	Play.command(engine, robin, "Dawn")
	waitUntil(engine, 40, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	equal(saved(engine, 2).story.Unlocked, 6, "they were there")
	equal(state(engine, "Night"), 6)
	engine:leave(robin)
	engine:run(1)
	equal(state(engine, "Night"), 1)
	Play.given(engine.cloud, 3, { story = { Unlocked = 4 } })
	local alex = engine:join("Alex", 3)
	engine:run(1)
	equal(state(engine, "Night"), 4, "a new crew starts where it was")
	equal(item(alex, "Lobby", "Night").Number.Text, "Night 4 of 7")
	Play.assertClean(engine)
end)

case("only the rules in force are broken: nobody can be caught out by one they were never told", function()
	local broken = {}
	for seed = 1, 4 do
		local engine, players = boot({ "Casey" }, { night = 1, seed = seed })
		Bot.run(engine, { Bot.new(engine, players[1], { judges = false }) }, 620, function()
			return state(engine, "State") == "Results"
		end)
		for rule in results(players[1]):gmatch("%(rule (%d)%)") do
			broken[tonumber(rule)] = true
		end
		Play.assertClean(engine)
	end
	assert(broken[1] and broken[2], "both were broken")
	assert(not broken[3] and not broken[4], "and no others")
end)

case("choosing: when the one who unlocked it leaves the lobby, the crew gets a night it has", function()
	local engine, players = lobby({ "Casey" }, { night = 6 })
	engine:join("Robin", 2)
	engine:run(1)
	equal(state(engine, "Night"), 6)
	engine:leave(players[1])
	engine:run(0.5)
	equal(state(engine, "Unlocked"), 1)
	equal(state(engine, "Night"), 1)
	Play.assertClean(engine)
end)

case("the lobby fits a phone with everything in it", function()
	local engine, players = lobby(
		{ "Casey", "Robin", "Sam", "Alex" },
		{ night = 5, story = { Met1 = 9, Let1 = 3 } }
	)
	local news = gui(players[1], "Lobby").Status.News
	assert(news.Text:find("backs turned", 1, true), news.Text)
	Play.assertFitsPhone(engine, players[1], "Lobby")
	Play.remote(engine, "Progress"):FireClient(players[1], { status = "Retrying" })
	engine:run(0.2)
	assert(news.Text:find("Saving is not working", 1, true), "makes room for the warning")
	Play.assertFitsPhone(engine, players[1], "Lobby")
	Play.assertClean(engine)
end)

case("the test menu: unlocks nights and pages, fits a phone, and does nothing in the live game", function()
	local engine, players = lobby({ "Casey" }, {})
	local p = players[1]
	press(engine, item(p, "Debug", "Toggle"))
	local grid, count = gui(p, "Debug").Panel, 0
	for _, button in grid:GetChildren() do
		count += if button:IsA("TextButton") then 1 else 0
	end
	local columns = grid.Size.X.Offset // (170 + 6)
	assert(math.ceil(count / columns) * 40 + 12 <= 375 / 0.75 - 58 / 0.75, `{count} buttons do not fit`)
	assert(150 + grid.Size.X.Offset <= 667 / 0.75, `{columns} columns do not fit`)
	Play.command(engine, p, "Nights")
	engine:run(0.5)
	equal(state(engine, "Unlocked"), 8)
	equal(state(engine, "Night"), 1, "the choice stays with the crew")
	Play.command(engine, p, "Pages")
	engine:run(0.5)
	press(engine, item(p, "Lobby", "Pages"))
	assert(item(p, "Pages", "Detail").Text:find("18 of 18", 1, true), item(p, "Pages", "Detail").Text)
	Play.command(engine, p, "Dawn") -- not in a shift: nothing happens
	Play.assertClean(engine)

	math.randomseed(5)
	engine = Engine.new("build/LastStop.rbxl")
	engine:startServer()
	p = engine:join("Casey", 1)
	engine:run(1)
	for _, wanted in { "Nights", "Pages" } do
		Play.send(engine, p, "DebugRun", wanted)
		engine:run(0.6)
	end
	equal(state(engine, "Unlocked"), 1)
	begin(engine)
	Play.send(engine, p, "DebugRun", "Dawn")
	Play.send(engine, p, "DebugRun", "Guest:Earl")
	engine:run(8)
	equal(state(engine, "State"), "Shift")
	equal(#Play.walkers(engine), 0)
	equal(
		next(
			engine
				:require(engine.game:GetService("ServerScriptService").Server.Services.DataService)
				.profile(p).pages
		),
		nil
	)
	Play.assertClean(engine)
end)

case("a short night pays its share", function()
	local paid = {}
	for _, night in { 1, 6 } do
		local engine, players = boot({ "Casey" }, { night = night, isCalm = true })
		Play.command(engine, players[1], "Dawn")
		waitUntil(engine, 20, "the results", function()
			return state(engine, "State") == "Results"
		end)
		local coins, xp = results(players[1]):match("You earned (%d+) coins and (%d+) XP")
		local bonus = tonumber(results(players[1]):match("%(%+(%d+) coins%)"))
		paid[night] = { coins = tonumber(coins) - bonus, xp = tonumber(xp) }
		Play.assertClean(engine)
	end
	print(`        (Night 1: {paid[1].coins} coins, {paid[1].xp} XP. Night 6: {paid[6].coins}, {paid[6].xp})`)
	Check.near(paid[1].xp / paid[6].xp, 10 / 18, 0.02)
	Check.near(paid[1].coins / paid[6].coins, 10 / 18, 0.03)
end)

---------------------------------------------------------------- pages

case("pages: whoever finds one reads it, and everyone keeps it", function()
	local engine, players = boot({ "Casey", "Robin" }, { night = 3, isCalm = true })
	local p, q = players[1], players[2]
	local pages = pagesLying(engine)
	equal(#pages, 3)
	-- Not from across the map.
	place(p, 60, 60)
	trigger(engine, pages[1], p)
	equal(#pagesLying(engine), 3, "too far away")
	place(p, pages[1].Position.X, pages[1].Position.Z)
	trigger(engine, pages[1], p)
	equal(#pagesLying(engine), 2)
	local reader = gui(p, "Page")
	equal(reader.Enabled, true)
	assert(#textIn(item(p, "Page", "Text")) > 40)
	Play.assertFitsPhone(engine, p, "Page")
	equal(gui(q, "Page").Enabled, false)
	assert(
		Play.notices(q):find(`Page 1 of 3 found: {item(p, "Page", "Title").Text}`, 1, true),
		Play.notices(q)
	)
	-- Danger closes it.
	p:SetAttribute("Hunted", true)
	engine:run(0.1)
	equal(reader.Enabled, false)
	p:SetAttribute("Hunted", nil)

	-- Someone who comes late has it too.
	local late = engine:join("Sam", 3)
	engine:run(2)
	for _, player in { q } do
		place(player, pages[2].Position.X, pages[2].Position.Z)
	end
	trigger(engine, pages[2], q)
	press(engine, item(q, "Page", "Close"))
	equal(gui(q, "Page").Enabled, false)
	for userId = 1, 3 do
		local count = 0
		for _ in saved(engine, userId).pages do
			count += 1
		end
		equal(count, 2, `player {userId}`)
	end
	equal(saved(engine, 3).stats.Pages, 2)
	Play.command(engine, p, "Dawn")
	waitUntil(engine, 40, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	equal(#pagesLying(engine), 0, "none are left behind")

	-- The next night counts from one again.
	equal(state(engine, "Night"), 4)
	begin(engine)
	local first = pagesLying(engine)[1]
	place(p, first.Position.X, first.Position.Z)
	trigger(engine, first, p)
	assert(Play.notices(q):find("Page 1 of 3 found", 1, true), Play.notices(q))
	press(engine, item(p, "Page", "Close"))
	Play.command(engine, p, "Dawn")
	waitUntil(engine, 40, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)

	-- The list in the lobby.
	press(engine, item(late, "Lobby", "Pages"))
	Play.assertFitsPhone(engine, late, "Pages")
	assert(item(late, "Pages", "Detail").Text:find("3 of 18", 1, true), item(late, "Pages", "Detail").Text)
	local known, unknown = 0, 0
	for _, row in item(late, "Pages", "List"):GetChildren() do
		if row:IsA("Frame") then
			if row.Read.Visible then
				known += 1
				press(engine, row.Read)
				equal(item(late, "Page", "Title").Text, row.Heading.Text)
				press(engine, item(late, "Page", "Close"))
			else
				unknown += 1
				equal(row.Heading.Text, "Not found yet", "no titles are given away")
			end
		end
	end
	equal(known, 3)
	equal(unknown, 15)
	Play.assertClean(engine)
end)

case("pages: two of a kind never share a spot, even if the map has no spot to spare", function()
	for seed = 1, 4 do
		local engine, players = lobby({ "Casey" }, { night = 3, isCalm = true, seed = seed, length = 60 })
		local left = 0
		for _, spot in tagged(engine, "PageSpot") do
			if spot:GetAttribute("Area") == "Back" then
				left += 1
				if left > 2 then
					spot:Destroy()
				end
			end
		end
		begin(engine)
		local at = {}
		for _, page in pagesLying(engine) do
			local key = `{page.Position.X} {page.Position.Z}`
			assert(not at[key], "two pages at one spot")
			at[key] = true
		end
		equal(#pagesLying(engine), 3)
		engine:leave(players[1])
		Play.assertClean(engine)
	end
end)

case("pages: each night has its own, at different places, and the endless night has none", function()
	for number = 1, #NightConfig do
		local expected = #Story.pagesOf(number)
		local places = {}
		for seed = 1, 3 do
			local engine = boot({ "Casey" }, { night = number, isCalm = true, seed = seed, length = 60 })
			local pages = pagesLying(engine)
			equal(#pages, expected, `Night {number}`)
			for i, a in pages do
				places[`{a.Position.X} {a.Position.Z}`] = true
				for j = 1, i - 1 do
					assert((a.Position - pages[j].Position).Magnitude > 4, "two pages at one spot")
				end
			end
			Play.assertClean(engine)
		end
		local count = 0
		for _ in places do
			count += 1
		end
		assert(expected == 0 or count > expected, `Night {number}: always at the same places`)
	end
end)

---------------------------------------------------------------- guests

-- Works the register until this guest starts to talk, and lets them finish.
local function guestAtCounter(engine, player, name: string)
	local first = Customers[name].Story[1]
	local model = nil
	Bot.run(engine, { Bot.new(engine, player, { jobs = { register = true } }) }, 500, function()
		for _, other in Play.walkers(engine) do
			if other:GetAttribute("Speech") == first then
				model = other
			end
		end
		return model ~= nil
	end)
	assert(model, `{name} never came`)
	place(player, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], player)
	local heard = {}
	waitUntil(engine, 60, "their things on the counter", function()
		heard[model:GetAttribute("Speech")] = true
		return item(player, "Register", "Decide").Visible
	end)
	for _, line in Customers[name].Story do
		assert(heard[line], `{name} never said: {line}`)
	end
	return model
end

case("the old customer: comes once by himself, and is an ordinary man", function()
	local engine, players = boot({ "Casey", "Robin" }, { night = 4, seed = 2 })
	local p = players[1]
	guestAtCounter(engine, p, "Earl")
	press(engine, item(p, "Register", "Refuse"))
	assert(Play.notices(p):find("You turned away a real customer", 1, true), Play.notices(p))
	local came = 0
	local seen = {}
	Bot.run(engine, { Bot.new(engine, p), Bot.new(engine, players[2]) }, 900, function()
		for _, model in Play.walkers(engine) do
			if model:GetAttribute("Speech") == Customers.Earl.Story[1] and not seen[model] then
				seen[model] = true
				came += 1
			end
		end
		return state(engine, "State") ~= "Shift"
	end)
	equal(came, 0, "he came once")
	Play.assertClean(engine)
end)

case("the stranger: refusing is right, serving is a mistake, and the results say so", function()
	for _, action in { "Refuse", "Report", "Serve" } do
		local engine, players = boot({ "Casey" }, { night = 6, isCalm = true })
		local p = players[1]
		Play.command(engine, p, "Guest:Stranger")
		local model = guestAtCounter(engine, p, "Stranger")
		if action == "Refuse" then
			press(engine, item(p, "Register", "Refuse"))
			assert(Play.notices(p):find("It left. That was not a person", 1, true), Play.notices(p))
			engine:run(1)
			equal(model:GetAttribute("Speech"), "Thank you.")
		elseif action == "Report" then
			press(engine, item(p, "Register", "Report"))
			press(engine, item(p, "Report", "Rule1"))
			assert(Play.notices(p):find("not the rule it broke", 1, true), Play.notices(p))
		else
			local bot = Bot.new(engine, p, { judges = false, jobs = { register = true } })
			Bot.run(engine, { bot }, 60, function()
				return model:GetAttribute("Speech") == "Oh. Oh no."
			end)
			equal(model:GetAttribute("Speech"), "Oh. Oh no.")
		end
		Play.command(engine, p, "Dawn")
		waitUntil(engine, 20, "the results", function()
			return state(engine, "State") == "Results"
		end)
		local text = results(p)
		assert(text:find(`Not people, turned away {if action == "Refuse" then 1 else 0} of 1`, 1, true), text)
		equal(text:find("One asked you not to serve them", 1, true) ~= nil, action ~= "Refuse", action)
		local story = saved(engine, 1).story
		equal(story.Met6, 1)
		equal(story.Let6, if action == "Serve" then 1 else 0)
		Play.assertClean(engine)
	end
end)

case("guests come only when they are invited, even if nobody else can come", function()
	local engine = lobby({ "Casey" }, { night = 8, isCalm = true })
	local rig = engine:require(engine.game:GetService("ServerScriptService").Server.Customers.Rig)
	rig.isReady = function(name)
		return Customers[name] ~= nil and Customers[name].Case ~= nil
	end
	begin(engine)
	for _ = 1, 60 do
		engine:run(1)
		equal(#Play.walkers(engine), 0)
	end
	Play.assertClean(engine)
end)

---------------------------------------------------------------- camera doubles

local function doubles(engine): { any }
	local found = {}
	for _, model in engine.workspace:GetChildren() do
		if model.Name == "Double" then
			table.insert(found, model)
		end
	end
	return found
end

case("camera four: it shows you, somewhere you are not, and only while you look", function()
	local engine, players = boot({ "Casey" }, { night = 3 })
	local p = players[1]
	place(p, 26, -18)
	local console = tagged(engine, "SecurityConsole")[1]
	for visit = 1, 2 do
		trigger(engine, console, p)
		for _ = 1, 3 do
			press(engine, item(p, "Cameras", "Next"))
		end
		assert(item(p, "Cameras", "Title").Text:find("CAM 4", 1, true))
		if visit == 1 then
			equal(#doubles(engine), 1, "the first look at camera four")
			local double = doubles(engine)[1]
			local at = double.HumanoidRootPart.Position
			assert((at - Play.root(p).Position).Magnitude > 14)
			assert(at.Y > 2 and at.Y < 5, `it stands at {at.Y}`)
			for _, part in double:GetDescendants() do
				if part:IsA("BasePart") then
					assert(part.Anchored and not part.CanCollide and not part.CanQuery, part.Name)
				end
				assert(not part:IsA("ProximityPrompt") and not part:IsA("LuaSourceContainer"))
			end
			equal(double:HasTag("Customer"), false, "it cannot be marked")
			equal(p.Character.Archivable, false, "the real one is left as it was")
			-- It stays for as long as you look, and goes when the picture does.
			engine:run(5)
			equal(doubles(engine)[1], double)
			Play.command(engine, p, "Event:CameraInterference")
			engine:run(6)
			equal(#doubles(engine), 0, "no signal, no picture")
			trigger(engine, console, p) -- closed by moving? no: reset
			press(engine, item(p, "Cameras", "Close"))
			engine:run(20)
		end
	end
	if gui(p, "Cameras").Enabled then
		press(engine, item(p, "Cameras", "Close"))
	end
	equal(#doubles(engine), 0)
	Play.assertClean(engine)
end)

case("camera doubles: every camera has a place for one, and calm nights have none", function()
	local engine = boot({ "Casey" }, { night = 8, isCalm = true })
	local service = engine:require(engine.game:GetService("ServerScriptService").Server.Services.CCTVService)
	for _, camera in tagged(engine, "CCTVCamera") do
		local spots = service.doubleSpots(camera)
		assert(#spots >= 1, `{camera.Name} can never show a double`)
		for _, spot in spots do
			assert(spot.Position.Y < 1, `{camera.Name}: a double would float at {spot.Position}`)
		end
		-- Not where someone is standing: there it would only look like them.
		local p = engine.players:GetPlayers()[1]
		place(p, spots[1].Position.X, spots[1].Position.Z)
		for _, spot in service.doubleSpots(camera) do
			assert((spot.Position - Play.root(p).Position).Magnitude > 13, `{camera.Name}: too close`)
		end
		place(p, 0, 100)
	end
	local p = engine.players:GetPlayers()[1]
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	for _ = 1, 40 do
		press(engine, item(p, "Cameras", "Next"))
		equal(#doubles(engine), 0)
	end
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the last customer

-- Goes to the last night's dawn, with someone at the register, and waits for him.
local function dawn(engine, player)
	Play.command(engine, player, "Dawn")
	engine:run(5.5)
	equal(state(engine, "Power"), false, "the lights go off once")
	engine:run(FINALE.DarkSeconds)
	equal(state(engine, "Power"), true)
	equal(state(engine, "State"), "Shift", "the night waits")
	assert(Play.notices(player):find("Someone is at the register", 1, true), Play.notices(player))
	local him = Play.walkers(engine)
	equal(#him, 1, "everyone else is gone")
	assert(him[1]:FindFirstChild("Eyes"), "it is the Attendant")
	place(player, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], player)
	return him[1]
end
local function serveHim(engine, player)
	equal(item(player, "Register", "Title").Text, FINALE.Ask)
	press(engine, item(player, "Register", "Option1"))
	equal(item(player, "Register", "Option1").Text, FINALE.Button)
	press(engine, item(player, "Register", "Option1"))
end
local function untilResults(engine)
	waitUntil(engine, 60, "the results", function()
		return state(engine, "State") == "Results"
	end)
	engine:run(0.2)
end
local function ending(player): string
	assert(gui(player, "Ending").Enabled, "the ending is shown")
	return item(player, "Ending", "Title").Text
end

case("the truth: with enough pages between them, he clocks out and the lights stay off", function()
	-- Neither of them has enough alone.
	math.randomseed(5)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.workspace:SetAttribute("TestShiftSeconds", 0)
	engine.workspace:SetAttribute("TestCalm", true)
	for i = 1, 2 do
		local pages = {}
		for n = (i - 1) * 6 + 1, i * 6 do
			pages[PageConfig[n].Id] = 1
		end
		-- One of them let everything through. This ending is for the whole crew all the same.
		Play.given(engine.cloud, i, { story = { Unlocked = 7, Met1 = 5, Let1 = (i - 1) * 5 }, pages = pages })
	end
	Hear.import(engine)
	engine:startServer()
	local p, q = engine:join("Casey", 1), engine:join("Robin", 2)
	engine:run(1)
	begin(engine)
	engine:run(20)
	local him = dawn(engine, p)
	local register = tagged(engine, "Register")[1]
	local gap = register.Position - him.HumanoidRootPart.Position
	assert(gap.Magnitude < 6, `he stands {gap.Magnitude} away`)
	assert(him.HumanoidRootPart.CFrame.LookVector:Dot(gap.Unit) > 0.7, "facing you")
	engine:run(26)
	equal(him:GetAttribute("Speech"), FINALE.Lines[#FINALE.Lines], "he says all he has to say")
	equal(state(engine, "State"), "Shift")
	assert(gui(p, "HUD").Clock.Time.Text == "6:00 AM", gui(p, "HUD").Clock.Time.Text)
	serveHim(engine, p)
	engine:run(1)
	equal(him:GetAttribute("Speech"), FINALE.Thanks[1])
	equal(him:FindFirstChild("Eyes"), nil, "only a man")
	waitUntil(engine, 40, "the dark", function()
		return state(engine, "Power") == false
	end)
	assert(him.HumanoidRootPart.Position.Z > 20, "he is outside by then")
	-- All of it aloud, and with another voice once he is free.
	local voice = {}
	for _, line in engine.spoken do
		if line.model == him and line.owner == p then
			voice[line.text] = line
		end
	end
	for _, text in FINALE.Lines do
		assert(voice[text], `"{text}" was not heard`)
		equal(voice[text].pitch, VoiceConfig.Characters.Attendant.Pitch)
	end
	equal(voice[FINALE.Thanks[1]].pitch, VoiceConfig.Characters.Freed.Pitch, "a man's own voice")
	untilResults(engine)
	for _, player in { p, q } do
		equal(ending(player), "The truth")
		equal(gui(player, "Results").Enabled, true, "underneath")
	end
	Play.assertFitsPhone(engine, p, "Ending")
	equal(item(p, "Ending", "Line1").TextTransparency, 1, "one line after another")
	engine:run(14)
	equal(item(p, "Ending", "Line4").TextTransparency, 0)
	press(engine, item(p, "Ending", "Continue"))
	equal(gui(p, "Ending").Enabled, false)
	assert(results(p):find("Endless night is unlocked", 1, true), results(p))
	assert(results(p):find("Clocked out", 1, true), results(p))
	assert(results(p):find("Casey  6.0 hours", 1, true), "the scene is not paid work")
	for userId = 1, 2 do
		local profile = saved(engine, userId)
		equal(profile.stats.EndingTruth, 1)
		equal(profile.stats.EndingBad, nil)
		equal(profile.story.Unlocked, 8)
	end
	equal(state(engine, "Power"), true, "for the next night")
	engine:run(ShiftConfig.ResultsSeconds)
	equal(state(engine, "State"), "Results", "there is time to read the ending")
	waitUntil(engine, ShiftConfig.EndingSeconds, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	equal(gui(q, "Ending").Enabled, false)
	equal(state(engine, "Night"), 8)
	Play.assertClean(engine)
end)

case("the other endings: he leaves, and the town decides", function()
	for _, try in
		{
			{ pages = 11, action = "Serve", let = 1, ending = "Escape", hint = "11 of the 12 pages" },
			{ pages = 18, action = "Refuse", let = 1, ending = "Escape", hint = "only wanted to clock out" },
			{ pages = 18, action = "Report", let = 9, ending = "Home", hint = "only wanted to clock out" },
			{ pages = 0, action = "Nothing", let = 9, ending = "Home", hint = "only wanted to clock out" },
		}
	do
		local engine, players = boot(
			{ "Casey" },
			{ night = 7, pages = try.pages, story = { Met1 = 10, Let1 = try.let }, isCalm = true }
		)
		local p = players[1]
		local him = dawn(engine, p)
		local earnings, reputation = state(engine, "Earnings"), state(engine, "Reputation")
		if try.action == "Serve" then
			serveHim(engine, p)
		elseif try.action == "Nothing" then
			engine:run(92)
		else
			press(engine, item(p, "Register", try.action))
			if try.action == "Report" then
				press(engine, item(p, "Report", "Rule2"))
			end
		end
		engine:run(1)
		equal(him:GetAttribute("Speech"), if try.action == "Serve" then FINALE.Unknown else FINALE.Refused)
		equal(state(engine, "Earnings"), earnings)
		equal(state(engine, "Reputation"), reputation, "he is not a customer in the books")
		assert(him:FindFirstChild("Eyes"))
		untilResults(engine)
		equal(ending(p), try.ending, try.action)
		engine:run(14)
		local hint = item(p, "Ending", "Line5").Text
		assert(hint:find(try.hint, 1, true), hint)
		local stats = saved(engine, 1).stats
		equal(stats.EndingTruth, nil)
		equal(stats[if try.ending == "Home" then "EndingBad" else "EndingEscape"], 1)
		Play.assertClean(engine)
	end
end)

case("the last customer cannot keep the night from ending", function()
	-- Everyone leaves in the middle of the scene.
	local engine, players = boot({ "Casey" }, { night = 7, isCalm = true })
	dawn(engine, players[1])
	engine:leave(players[1])
	engine:run(1)
	equal(state(engine, "State"), "Lobby")
	equal(#Play.walkers(engine), 0)
	equal(state(engine, "Power"), true)
	Play.assertClean(engine)

	-- Someone keeps opening and closing the register and never decides.
	engine, players = boot({ "Casey" }, { night = 7, isCalm = true })
	local him, began = dawn(engine, players[1]), engine.time
	press(engine, item(players[1], "Register", "Option1"))
	waitUntil(engine, FINALE.LongestSeconds + 5, "the results", function()
		press(engine, item(players[1], "Register", "Leave"))
		trigger(engine, tagged(engine, "Register")[1], players[1])
		return state(engine, "State") == "Results"
	end)
	assert(engine.time - began <= FINALE.LongestSeconds + 5)
	equal(him.Parent, nil)
	Play.assertClean(engine)

	-- The scene gets stuck.
	engine, players = lobby({ "Casey" }, { night = 7, isCalm = true })
	local entity = engine:require(engine.game:GetService("ServerScriptService").Server.Entities.Attendant)
	entity.isReady = function()
		while true do
			engine.globals.task.wait(1)
		end
	end
	begin(engine)
	Play.command(engine, players[1], "Dawn")
	engine:run(FINALE.LongestSeconds)
	equal(state(engine, "State"), "Shift")
	engine:run(6)
	equal(state(engine, "State"), "Results")
	equal(ending(players[1]), "Escape")
	Play.assertClean(engine)

	-- His body never loads: the night ends at six as always.
	engine, players = lobby({ "Casey" }, { night = 7, isCalm = true })
	local attendant = engine:require(engine.game:GetService("ServerScriptService").Server.Entities.Attendant)
	attendant.isReady = function()
		return false
	end
	begin(engine)
	Play.command(engine, players[1], "Dawn")
	engine:run(6)
	equal(state(engine, "State"), "Results")
	equal(ending(players[1]), "Escape")
	Play.assertClean(engine)
end)

case("the last customer: who comes for the last minute sees the ending, and has not earned it", function()
	local engine, players = boot({ "Casey" }, { night = 7, pages = 18, isCalm = true, length = 120 })
	engine:run(100)
	local late = engine:join("Robin", 2)
	engine:run(2)
	dawn(engine, players[1])
	serveHim(engine, players[1])
	untilResults(engine)
	equal(ending(late), "The truth")
	equal(saved(engine, 1).stats.EndingTruth, 1)
	local profile = saved(engine, 2)
	equal(profile.stats.EndingTruth, nil)
	equal(profile.achievements.Truth, nil)
	equal(Story.unlocked(profile), 1)
	Play.assertClean(engine)
end)

case("dawn of the last night ends whatever is happening", function()
	for _, event in { "Blackout", "Attendant", "CameraInterference" } do
		local engine, players = boot({ "Casey", "Robin" }, { night = 7, isCalm = true })
		local p = players[1]
		Play.command(engine, p, `Event:{event}`)
		engine:run(9)
		dawn(engine, p)
		equal(#tagged(engine, "Attendant"), 0)
		equal(state(engine, "Danger"), nil)
		engine:run(20)
		equal(state(engine, "Danger"), nil)
		equal(state(engine, "CamerasDown"), false)
		serveHim(engine, p)
		untilResults(engine)
		Play.assertClean(engine)
	end
end)

---------------------------------------------------------------- whole nights

for number = 1, #NightConfig do
	case(`{Story.nightName(number)}: a crew plays it from start to end`, function()
		local engine, players = boot({ "Casey", "Robin" }, { night = number, seed = 40 + number })
		local night = NightConfig[number]
		local bots = {
			Bot.new(engine, players[1]),
			Bot.new(engine, players[2], { jobs = { stock = true, cameras = true, fuel = true } }),
		}
		local warnings, met = {}, 0
		Bot.run(engine, bots, night.Minutes * 60 + 10, function()
			for name, event in EventConfig.Events do
				if Play.notices(players[1]):find(event.Warning.Text, 1, true) then
					warnings[name] = true
				end
			end
			met = math.max(met, #Play.walkers(engine))
			return state(engine, "State") == "Results"
				or Play.notices(players[1]):find("Someone is at the register", 1, true)
		end)
		for name in warnings do
			assert(not night.Events or night.Events[name], `Night {number} had {name}`)
		end
		if night.Finale and state(engine, "State") == "Shift" then
			Bot.run(engine, { bots[1] }, 160, function()
				return state(engine, "State") == "Results"
			end)
		end
		equal(state(engine, "State"), "Results")
		print(`        ({item(players[1], "Results", "Title").Text}: {results(players[1])})`)
		Play.assertClean(engine)
	end)
end

Check.finish()
