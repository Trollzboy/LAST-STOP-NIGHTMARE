--[[
	Plays with saved progress: loading, saving, outages, two servers, earning, buying, and what upgrades do.
	Boots the real place file in the stand-in engine.   Run: lune run tests/progress [filter or shard]
]]
local serde = require("@lune/serde")

local ProgressConfig = require("../src/shared/Config/ProgressConfig")
local Progress = require("../src/shared/Logic/Progress")
local Bot = require("./bot")
local Check = require("./check")
local Engine = require("./engine")
local Play = require("./play")
local case, equal = Check.case, Check.equal
local gui, press, state, given = Play.gui, Play.press, Play.state, Play.given
local item = Play.item

local SAVE = ProgressConfig.Save

---------------------------------------------------------------- helpers

-- A server with nobody on it. Servers that share a cloud share what is saved. `at` is the time of day.
-- In Studio a night is two calm minutes. A real server has real nights, which fail if nobody works.
local function server(cloud, at: number?, isStudio: boolean?)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = isStudio == true
	engine.cloud = cloud or engine.cloud
	engine.epoch = (at or 0) - engine.time
	engine.workspace:SetAttribute("TestShiftSeconds", 120)
	engine.workspace:SetAttribute("TestCalm", true)
	engine:startServer()
	return engine
end
local function clock(engine): number
	return engine.time + engine.epoch
end
local function stored(cloud, userId: number, isStudio: boolean?)
	local json = cloud.values[`{if isStudio then SAVE.StudioStore else SAVE.Store}/Player_{userId}`]
	return json and serde.decode("json", json)
end
-- What the player reads in the lobby.
local function standing(player): string
	local bar, texts = item(player, "Lobby", "Standing"), {}
	if bar.Visible then
		table.insert(texts, `{bar.Level.Text}   {bar.Coins.Text} coins`)
	end
	local news = gui(player, "Lobby").Status.News
	if news.Visible and news:GetAttribute("IsProblem") then
		table.insert(texts, news.Text)
	end
	return table.concat(texts, " / ")
end
local function buyButton(player, id: string)
	return item(player, "Upgrades", id).Buy
end
-- Opens the list if it is closed, and presses the button as a player would.
local function buy(engine, player, id: string)
	if not gui(player, "Upgrades").Enabled then
		press(engine, item(player, "Lobby", "Upgrades"))
	end
	press(engine, buyButton(player, id))
end
local function noErrors(engine)
	equal(table.concat(engine.errors, "\n"), "")
end
-- Everyone readies up; returns once the shift has begun.
local function startShift(engine)
	for _, player in engine.players:GetPlayers() do
		press(engine, item(player, "Lobby", "Ready"))
	end
	Play.waitUntil(engine, 10, "the shift", function()
		return state(engine, "State") == "Shift"
	end)
end
local function results(player): string
	return table.concat(Bot.results(player), " | ")
end
local function finishShift(engine)
	Play.waitUntil(engine, 1200, "the results", function()
		return state(engine, "State") == "Results"
	end)
	engine:run(0.3)
end

---------------------------------------------------------------- loading and saving

case("saving: progress is there on the next visit, also in another server", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500, xp = 120 })
	local first = server(cloud)
	local casey = first:join("Casey", 1)
	first:run(1)
	equal(standing(casey), "Level 2   500 coins")
	buy(first, casey, "Storage")
	equal(standing(casey), "Level 2   420 coins")
	first:leave(casey)
	first:run(1)
	local record = stored(cloud, 1)
	equal(record.profile.coins, 420)
	equal(record.profile.upgrades.Storage, 1)
	equal(record.lock, nil, "nobody owns it any more")

	local second = server(cloud, clock(first))
	casey = second:join("Casey", 1)
	second:run(1)
	equal(standing(casey), "Level 2   420 coins")
	Play.assertClean(first)
	Play.assertClean(second)
end)

case("saving: changes are saved soon, and the lock is renewed even when nothing changes", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	buy(engine, casey, "Storage")
	engine:run(SAVE.SoonSeconds + 2)
	equal(stored(cloud, 1).profile.coins, 420, "a crash now loses nothing")
	local at, requests = stored(cloud, 1).lock.at, cloud.requests
	engine:run(SAVE.EverySeconds * 3 + 5)
	assert(stored(cloud, 1).lock.at - at >= SAVE.EverySeconds * 3 - 5, "renewed")
	equal(cloud.requests - requests, 3, "and no more often than needed")
	Play.assertClean(engine)
end)

case("saving: a second server waits until the first has let go", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local first = server(cloud)
	local casey = first:join("Casey", 1)
	first:run(1)
	buy(first, casey, "Storage")

	-- They are already on the next server while the last one has not saved yet.
	local second = server(cloud, clock(first))
	local again = second:join("Casey", 1)
	second:run(3)
	equal(standing(again), "Loading your progress")
	assert(second.players:GetPlayers()[1]:GetAttribute("Level") == nil)
	equal(buyButton(again, "Storage").Interactable, false)
	Play.send(second, again, "BuyUpgrade", "Storage", 1)
	equal(#second.errors, 0)

	first:leave(casey)
	first:run(1)
	second:run(20)
	equal(standing(again), "Level 1   420 coins", "never the old amount")
	Play.assertClean(second)
end)

case("saving: a crashed server's lock ends, and that server can no longer write", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500, xp = 1000 })
	local first = server(cloud)
	local casey = first:join("Casey", 1)
	first:run(1)
	-- It loses its connection. It still runs, but none of its saves arrive.
	local second = server(cloud, clock(first))
	local again = second:join("Casey", 1)
	second:run(SAVE.LockSeconds - 60)
	equal(standing(again), "Loading your progress")
	second:run(120)
	equal(standing(again), "Level 6   500 coins")
	buy(second, again, "Storage")
	second:run(SAVE.SoonSeconds + 2)

	buy(first, casey, "Lighting")
	first:run(SAVE.EverySeconds)
	equal(standing(casey), "Level 6   420 coins / Your progress is not being saved")
	first:leave(casey)
	first:run(20)
	equal(stored(cloud, 1).profile.upgrades.Lighting, nil)
	equal(stored(cloud, 1).profile.upgrades.Storage, 1, "what the new owner wrote is untouched")
	assert(stored(cloud, 1).lock, "and so is its lock")
	noErrors(first)
	Play.assertClean(second)
end)

case("saving: leaving and coming back at once keeps everything", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	cloud.delay = 1.5
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(3)
	buy(engine, casey, "Storage")
	engine:leave(casey)
	casey = engine:join("Casey", 1)
	engine:run(20)
	equal(standing(casey), "Level 1   420 coins")
	Play.assertClean(engine)
end)

case("saving: leaving while a save is under way loses nothing", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 1000, xp = 5000 })
	cloud.delay = 3
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(5)
	buy(engine, casey, "Storage")
	engine:run(SAVE.SoonSeconds + 1.5) -- the save has been sent, with one purchase in it
	buy(engine, casey, "Lighting")
	engine:leave(casey)
	engine:run(20)
	local record = stored(cloud, 1)
	equal(record.profile.coins, 1000 - 80 - 80)
	equal(record.lock, nil)
	Play.assertClean(engine)
end)

case("outage: what is earned while loading is added later, and nothing old is overwritten", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500, xp = 1000 })
	cloud.failure = "502: API Services rejected request"
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(3)
	equal(standing(casey), "Loading your progress")
	startShift(engine)
	finishShift(engine)
	assert(results(casey):find("added once your progress has loaded", 1, true), results(casey))
	equal(stored(cloud, 1).profile.coins, 500)
	cloud.failure = nil
	engine:run(SAVE.SoonSeconds + 45)
	local profile = stored(cloud, 1).profile
	assert(profile.coins > 500 and profile.xp > 1000, `{profile.coins} coins, {profile.xp} xp`)
	noErrors(engine)
end)

case("outage: the player is told, and it is saved once it is over", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	cloud.failure = "502: API Services rejected request"
	buy(engine, casey, "Storage")
	engine:run(SAVE.SoonSeconds + 2)
	equal(standing(casey), "Level 1   420 coins", "one failed try is not worth worrying anyone")
	engine:run(SAVE.RetrySeconds + 2)
	equal(standing(casey), "Level 1   420 coins / Saving is not working. Still trying")
	cloud.failure = nil
	engine:run(SAVE.RetrySeconds + 2)
	equal(standing(casey), "Level 1   420 coins")
	equal(stored(cloud, 1).profile.coins, 420)
	noErrors(engine)
end)

case("outage: someone who leaves is saved even if the first tries fail", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	buy(engine, casey, "Storage")
	cloud.failures = 3
	engine:leave(casey)
	engine:run(20)
	equal(stored(cloud, 1).profile.coins, 420)
	equal(stored(cloud, 1).lock, nil)
	noErrors(engine)
end)

case("outage: a save that worked but was reported as failed changes nothing twice", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	cloud.lost = 1
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(5)
	equal(standing(casey), "Level 1   500 coins", "its own lock does not keep it out")
	buy(engine, casey, "Storage")
	cloud.lost = 1
	engine:leave(casey)
	engine:run(20)
	equal(stored(cloud, 1).profile.coins, 420)
	equal(stored(cloud, 1).lock, nil)
	noErrors(engine)
end)

case("shutdown: the server waits until everyone is saved", function()
	local cloud = Engine.newCloud()
	cloud.delay = 1
	local engine = server(cloud)
	for i = 1, 4 do
		given(cloud, i, { coins = 500 })
		engine:join(`Player{i}`, i)
	end
	engine:run(3)
	for _, player in engine.players:GetPlayers() do
		buy(engine, player, "Storage")
	end
	cloud.failures = 4
	assert(engine:shutDown(), "finished within 30 seconds")
	for i = 1, 4 do
		equal(stored(cloud, i).profile.coins, 420, `player {i}`)
		equal(stored(cloud, i).lock, nil, `player {i}`)
	end
	noErrors(engine)
end)

case("shutdown: does not hang when nothing can be saved", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local engine = server(cloud)
	engine:join("Casey", 1)
	engine:run(1)
	cloud.failure = "502: API Services rejected request"
	assert(engine:shutDown())
	noErrors(engine)

	-- Requests that never come back.
	cloud = given(Engine.newCloud(), 1, { coins = 500 })
	engine = server(cloud)
	engine:join("Casey", 1)
	engine:run(1)
	cloud.delay = 1000
	assert(engine:shutDown())
end)

case("damaged or newer data is never replaced, and the game still works", function()
	for _, text in
		{
			`"text"`,
			`\{"profile": 5\}`,
			`\{"profile": \{"version": 99, "coins": 12345\}\}`,
		}
	do
		local cloud = Engine.newCloud()
		cloud.values[`{SAVE.Store}/Player_1`] = text
		local engine = server(cloud)
		local casey = engine:join("Casey", 1)
		engine:run(2)
		equal(standing(casey), "Your progress is not being saved")
		equal(buyButton(casey, "Storage").Interactable, false)
		Play.send(engine, casey, "BuyUpgrade", "Storage", 1)
		startShift(engine)
		finishShift(engine)
		engine:run(SAVE.EverySeconds)
		engine:leave(casey)
		engine:run(20)
		equal(cloud.values[`{SAVE.Store}/Player_1`], text)
		noErrors(engine)
	end
end)

case("Studio: uses its own store, and works without permission to save", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 500 })
	local before = cloud.values[`{SAVE.Store}/Player_1`]
	local engine = server(cloud, 0, true)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	buy(engine, casey, "Storage")
	engine:leave(casey)
	engine:run(2)
	equal(stored(cloud, 1, true).profile.coins, 420)
	equal(cloud.values[`{SAVE.Store}/Player_1`], before, "real progress is untouched")

	-- A test that was cut off leaves its lock behind.
	engine = server(cloud, 100, true)
	engine:join("Casey", 1)
	engine:run(1)
	engine = server(cloud, 105, true)
	casey = engine:join("Casey", 1)
	engine:run(15)
	equal(standing(casey), "Level 1   420 coins")

	cloud = Engine.newCloud()
	cloud.failure = "403: Cannot write to DataStore from Studio if API access is not enabled."
	engine = server(cloud, 0, true)
	casey = engine:join("Casey", 1)
	engine:run(1)
	equal(standing(casey), "Level 1   0 coins / Your progress is not being saved")
	Play.command(engine, casey, "Coins")
	buy(engine, casey, "Storage")
	equal(standing(casey), "Level 6   920 coins / Your progress is not being saved")
	startShift(engine)
	finishShift(engine)
	assert(results(casey):find("You earned %d+ coins"), results(casey))
	assert(results(casey):find("not being saved", 1, true), results(casey))
	noErrors(engine)
	assert(engine.warnings[2]:find("Enable Studio Access to API Services", 1, true))
end)

---------------------------------------------------------------- earning

case("earning: a shift is paid once, and matches what the results say", function()
	local cloud = Engine.newCloud()
	local engine = server(cloud, 0, true)
	local casey, robin = engine:join("Casey", 1), engine:join("Robin", 2)
	engine:run(1)
	equal(standing(casey), "Level 1   0 coins")
	startShift(engine)
	finishShift(engine)
	local said = {}
	for i, player in { casey, robin } do
		local text = results(player)
		local coins, xp = text:match("You earned (%d+) coins and (%d+) XP")
		assert(text:find("Achieved: First night", 1, true), text)
		assert(tonumber(coins) > 25 and tonumber(xp) >= 80, text) -- 80 is a night without a goal
		assert(text:find("Night 2: Small things is unlocked", 1, true), text)
		said[i] = { coins = tonumber(coins), xp = tonumber(xp) }
	end
	Play.waitUntil(engine, 30, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	engine:run(SAVE.SoonSeconds + 2)
	for userId, player in { casey, robin } do
		local profile = stored(cloud, userId, true).profile
		equal(profile.coins, said[userId].coins)
		equal(profile.xp, said[userId].xp)
		equal(profile.achievements.FirstNight, 1)
		equal(profile.stats.Nights, 1)
		equal(standing(player), `Level {Progress.level(profile.xp)}   {profile.coins} coins`)
		equal(player:GetAttribute("Level"), Progress.level(profile.xp))
	end
	Play.assertClean(engine)
end)

case("earning: whoever has left is not paid, and the others see that", function()
	local cloud = Engine.newCloud()
	local engine = server(cloud, 0, true)
	local casey, robin = engine:join("Casey", 1), engine:join("Robin", 2)
	engine:run(1)
	startShift(engine)
	engine:run(60)
	engine:leave(robin)
	finishShift(engine)
	assert(results(casey):find("Robin  %d+%.%d hours  left"), results(casey))
	equal(stored(cloud, 2, true).profile.coins, 0)
	equal(stored(cloud, 2, true).lock, nil)
	Play.assertClean(engine)
end)

case("earning: coming back before the end is paid for the hours worked", function()
	local cloud = Engine.newCloud()
	local engine = server(cloud, 0, true)
	local casey = engine:join("Casey", 1)
	local robin = engine:join("Robin", 2)
	engine:run(1)
	startShift(engine)
	engine:run(60)
	engine:leave(robin)
	engine:run(20)
	robin = engine:join("Robin", 2)
	finishShift(engine)
	local mine = tonumber(results(robin):match("You earned (%d+) coins"))
	local full = tonumber(results(casey):match("You earned (%d+) coins"))
	assert(mine > 0 and mine < full, `{mine} of {full}`)
	engine:run(SAVE.SoonSeconds + 2)
	equal(stored(cloud, 2, true).profile.coins, mine)
	Play.assertClean(engine)
end)

case("the client cannot give itself anything", function()
	local cloud = given(Engine.newCloud(), 1, { coins = 100, xp = 1000 })
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	local nan = 0 / 0
	for _, args in
		{
			{},
			{ "Storage" },
			{ "Storage", 2 },
			{ "Storage", 0 },
			{ "Storage", -1 },
			{ "Storage", nan },
			{ "Storage", math.huge },
			{ "Storage", "1" },
			{ 1, 1 },
			{ "Nothing", 1 },
			{ "Generator", 1 }, -- costs more than they have
			{ { Id = "Storage" }, 1 },
		}
	do
		Play.send(engine, casey, "BuyUpgrade", table.unpack(args))
		engine:run(1)
	end
	equal(standing(casey), "Level 6   100 coins")
	-- The remote that shows progress only goes one way.
	Play.send(engine, casey, "Progress", { status = "Ready", profile = { coins = 1e6 } })
	Play.send(engine, casey, "BuyUpgrade", "Storage", 1)
	equal(standing(casey), "Level 6   20 coins")
	for _ = 1, 5 do
		Play.send(engine, casey, "BuyUpgrade", "Storage", 1)
	end
	equal(standing(casey), "Level 6   20 coins", "sent five more times")
	engine:leave(casey)
	engine:run(1)
	equal(stored(cloud, 1).profile.coins, 20)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- upgrades at work

local RICH = { coins = 5000, xp = 5000 }

-- A calm Studio night with these upgrades owned by the first player.
local function withUpgrades(names: { string }, upgrades)
	local cloud = given(Engine.newCloud(), 1, { coins = 0, xp = 0, upgrades = upgrades })
	local engine = server(cloud, 0, true)
	engine.workspace:SetAttribute("TestShiftSeconds", 1080)
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	engine:run(1)
	startShift(engine)
	return engine, players
end

case("upgrades: nothing can be bought during a shift", function()
	local cloud = given(Engine.newCloud(), 1, RICH)
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	press(engine, item(casey, "Lobby", "Upgrades"))
	assert(gui(casey, "Upgrades").Enabled)
	startShift(engine)
	assert(not gui(casey, "Upgrades").Enabled, "closes when work starts")
	Play.send(engine, casey, "BuyUpgrade", "Storage", 1)
	engine:run(SAVE.SoonSeconds + 2)
	equal(stored(cloud, 1).profile.coins, 5000)
	equal(next(stored(cloud, 1).profile.upgrades), nil)
end)

case("upgrades: the whole crew has the best of what anyone owns", function()
	local engine, players = withUpgrades({ "Casey", "Robin" }, { Storage = 2 })
	local robin = players[2]
	local crate = Play.tagged(engine, "SupplyCrate")[1]
	Play.place(robin, crate.Position.X, crate.Position.Z)
	Play.trigger(engine, crate, robin)
	equal(robin:GetAttribute("BoxCount"), 24)
	engine:leave(players[1])
	engine:run(2)
	assert(state(engine, "Upgrades"):find(`"Storage":2`, 1, true), "stays for the rest of the night")
	Play.assertClean(engine)
end)

case("upgrades: someone who joins late brings theirs", function()
	local engine = withUpgrades({ "Casey" }, {})
	given(engine.cloud, 2, { upgrades = { Storage = 1 } })
	assert(state(engine, "Upgrades"):find(`"Storage":0`, 1, true))
	engine:join("Robin", 2)
	engine:run(1)
	assert(state(engine, "Upgrades"):find(`"Storage":1`, 1, true))
	Play.assertClean(engine)
end)

-- Seconds from starting an event until `isOver`.
local function lasts(upgrades, event: string, most: number, isOver: (any) -> boolean): number
	local engine, players = withUpgrades({ "Casey" }, upgrades)
	Play.command(engine, players[1], `Event:{event}`)
	Play.waitUntil(engine, 10, event, function()
		return not isOver(engine)
	end)
	local began = engine.time
	while not isOver(engine) and engine.time - began < most do
		engine:run(0.5)
	end
	Play.assertClean(engine)
	return engine.time - began
end
local function near(value: number, expected: number)
	assert(math.abs(value - expected) <= 1.5, `took {value}, expected {expected}`)
end

case("upgrades: the generator restarts itself", function()
	local function isLit(engine)
		return state(engine, "Power")
	end
	near(lasts({}, "Blackout", 100, isLit), 100)
	near(lasts({ Generator = 1 }, "Blackout", 100, isLit), 60)
	near(lasts({ Generator = 2 }, "Blackout", 100, isLit), 30)
end)

case("upgrades: the cameras come back sooner", function()
	local function works(engine)
		return not state(engine, "CamerasDown")
	end
	near(lasts({}, "CameraInterference", 100, works), 60)
	near(lasts({ Cameras = 1 }, "CameraInterference", 100, works), 35)
	near(lasts({ Cameras = 2 }, "CameraInterference", 100, works), 15)
end)

case("upgrades: the rear exit shuts itself in time", function()
	local function isShut(engine)
		return not Play.tagged(engine, "RearDoor")[1]:GetAttribute("IsOpen")
	end
	near(lasts({}, "UnlockedDoor", 50, isShut), 50)
	near(lasts({ RearExit = 1 }, "UnlockedDoor", 50, isShut), 22)
	near(lasts({ RearExit = 2 }, "UnlockedDoor", 50, isShut), 9)
end)

case("upgrades: closed doors hold the Attendant longer", function()
	-- The longest it stood still before a door opened for it. In one visit of twelve it meets no shut door at all.
	local function held(upgrades, tries: number?): number
		local engine, players = withUpgrades({ "Casey" }, upgrades)
		Play.place(players[1], 8, -20) -- in the backroom, with every door shut
		local wasOpen, longest = {}, 0
		Play.command(engine, players[1], "Event:Attendant")
		local position, stillSince = nil, engine.time
		for _ = 1, 1500 do
			engine:run(0.1)
			local body = Play.tagged(engine, "Attendant")[1]
			local now = body and body.HumanoidRootPart.Position
			if now ~= position then
				position, stillSince = now, engine.time
			end
			for _, door in Play.tagged(engine, "Door") do
				local isOpen = door:GetAttribute("IsOpen") == true
				if isOpen and not wasOpen[door] and now and (door.Position - now).Magnitude < 8 then
					longest = math.max(longest, engine.time - stillSince)
				end
				wasOpen[door] = isOpen
			end
		end
		if longest == 0 and (tries or 1) < 4 then
			return held(upgrades, (tries or 1) + 1)
		end
		return longest
	end
	near(held({}), 2.5)
	near(held({ Doors = 2 }), 8)
end)

case("upgrades: emergency lights are brighter, and only in a blackout", function()
	local function brightness(upgrades)
		local engine, players = withUpgrades({ "Casey" }, upgrades)
		local light = nil
		for _, instance in Play.tagged(engine, "EmergencyLight")[1]:GetDescendants() do
			light = if instance:IsA("Light") then instance else light
		end
		engine:run(0.5)
		equal(light.Brightness, 0)
		Play.command(engine, players[1], "Event:Blackout")
		engine:run(8)
		return light.Brightness
	end
	local plain = brightness({})
	assert(plain > 0)
	assert(math.abs(brightness({ Lighting = 2 }) / plain - 2.6) < 0.01)
end)

---------------------------------------------------------------- screens

case("screens: both lists show the right thing", function()
	local cloud = given(Engine.newCloud(), 1, {
		coins = 100,
		xp = 120,
		upgrades = { Storage = 2 },
		achievements = { FirstNight = 1 },
		stats = { Nights = 3 },
	})
	local engine = server(cloud)
	local casey = engine:join("Casey", 1)
	engine:run(1)
	equal(buyButton(casey, "Storage").Text, "Owned")
	equal(buyButton(casey, "Lighting").Text, "80 coins")
	equal(buyButton(casey, "Doors").Text, "Needs level 4")
	equal(buyButton(casey, "Storage").Interactable, false)
	equal(buyButton(casey, "Doors").Interactable, false)
	Play.send(engine, casey, "BuyUpgrade", "Doors", 1) -- someone who sends it anyway
	assert(Play.notices(casey):find("You need to be level 4", 1, true), Play.notices(casey))
	press(engine, item(casey, "Lobby", "Record"))
	local record = gui(casey, "Record")
	assert(record.Enabled)
	equal(item(casey, "Record", "Detail").Text, "Level 2. 130 XP to level 3")
	equal(item(casey, "Record", "FirstNight").Line.Text, "Survive a night")
	equal(item(casey, "Record", "FirstNight").Amount.Text, "Done")
	equal(item(casey, "Record", "Regular").Line.Text, "Survive 7 nights")
	equal(item(casey, "Record", "Regular").Amount.Text, "3/7, 100 coins")
	press(engine, item(casey, "Record", "Close"))
	assert(not record.Enabled)
	Play.assertClean(engine)
end)

case("screens: the lobby and both lists fit a phone", function()
	local engine = server()
	local casey = engine:join("Casey", 1)
	for i = 2, 4 do
		engine:join(`Player{i}`, i)
	end
	engine:run(1)
	Play.assertFitsPhone(engine, casey, "Lobby")
	press(engine, item(casey, "Lobby", "Upgrades"))
	Play.assertFitsPhone(engine, casey, "Upgrades")
	press(engine, item(casey, "Upgrades", "Close"))
	press(engine, item(casey, "Lobby", "Record"))
	Play.assertFitsPhone(engine, casey, "Record")
	Play.assertClean(engine)
end)

Check.finish()
