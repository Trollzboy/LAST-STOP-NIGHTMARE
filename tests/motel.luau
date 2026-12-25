--[[
	The motel as a job: guests who want a room, the keys, the linen, and the doors of rooms 11 to 13.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/motel
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Bot = require("./bot")
local Check = require("./check")
local Hear = require("./hear")
local Play = require("./play")
local load = require("./load")
local CoffeeConfig = load("src/shared/Config/CoffeeConfig")
local Customers = load("src/shared/Config/Customers")
local MotelConfig = load("src/shared/Config/MotelConfig")
local MoveConfig = load("src/shared/Config/MoveConfig")
local StationConfig = load("src/shared/Config/StationConfig")
local ArrivalSchedule = load("src/shared/Logic/ArrivalSchedule")
local Ledger = load("src/shared/Logic/Ledger")
local MotelJob = load("src/shared/Logic/MotelJob")
local Objectives = load("src/shared/Logic/Objectives")
local PromptHints = load("src/shared/Logic/PromptHints")
local case, equal, near = Check.case, Check.equal, Check.near
local tagged, trigger, place, state, waitUntil, assertClean =
	Play.tagged, Play.trigger, Play.place, Play.state, Play.waitUntil, Play.assertClean
local v = roblox.Vector3.new

local function random(seed: number): () -> number
	local n = seed * 7919 + 1
	return function()
		n = n * 16807 % 2147483647
		return n / 2147483647
	end
end

---------------------------------------------------------------- the rules

case("rooms: a key goes from the board to a hand, to a guest, and back only after clean linen", function()
	local rooms = MotelJob.rooms(MotelConfig)
	equal(rooms:state(12), "Ready")
	equal(rooms:state(14), nil, "room 14 is not to be let")
	equal(rooms:take(14), false)
	equal(rooms:give(12), false, "a key nobody holds")
	equal(rooms:take(12), true)
	equal(rooms:take(12), false, "twice")
	equal(rooms:hangBack(12), true)
	equal(rooms:hangBack(12), false)
	equal(rooms:take(12), true)
	equal(rooms:give(12), true)
	equal(rooms:give(12), false)
	equal(rooms:makeUp(12), false, "while somebody sleeps there")
	equal(rooms:free(), 2)
	equal(rooms:leave(12), true)
	equal(rooms:leave(12), false)
	equal(rooms:free(), 3)
	equal(rooms:take(12), false, "before it is clean")
	equal(rooms:makeUp(12), true)
	equal(rooms:take(12), true)
end)

case("wishes: only rooms whose key can be had, and any room if there is none", function()
	local rooms, rolls = MotelJob.rooms(MotelConfig), random(2)
	local seen = {}
	for _ = 1, 200 do
		seen[rooms:wish(rolls)] = true
	end
	assert(seen[11] and seen[12] and seen[13], "not every room is asked for")
	equal(
		rooms:wish(function()
			return 1
		end),
		13,
		"the end of the list"
	)
	for _, number in { 11, 13 } do
		rooms:take(number)
		rooms:give(number)
	end
	rooms:take(12)
	for _ = 1, 50 do
		equal(rooms:wish(rolls), 12, "somebody has it in their hand")
	end
	rooms:give(12)
	equal(rooms:wish(rolls), nil)
	equal(rooms:free(), 0)
	equal(MotelJob.crew(MotelConfig, 0), MotelConfig.Crew[1])
	equal(MotelJob.crew(MotelConfig, 9), MotelConfig.Crew[4])
end)

case("words: everybody who can come here can ask for a room, and names it", function()
	for name, customer in Customers do
		if customer.Behaviour ~= "Shopper" or customer.Case then
			continue
		end
		for _, kind in { "RoomAsk", "RoomAny", "RoomWrong", "Towels", "RoomOut" } do
			local lines = customer.Lines[kind]
			assert(lines and #lines > 0, `{name} cannot say {kind}`)
			for _, line in lines do
				assert(#line <= 52, line)
				local names = line:find("{room}", 1, true) ~= nil
				equal(names, kind == "RoomAsk" or kind == "RoomWrong", line)
			end
		end
	end
	for _, number in MotelConfig.Rooms do
		assert(MotelConfig.Words[number], `room {number} has no word`)
	end
end)

case("arrivals: they come in place of shoppers, rare alone, and never more customers than before", function()
	local nights = {}
	for players = 1, 4 do
		local function count(hasRoom: boolean): (number, number, number)
			local all, lodgers, diners = 0, 0, 0
			for night = 1, 40 do
				local schedule = ArrivalSchedule.new(StationConfig.Arrivals, 0, random(night))
				for now = 0, 1080 do
					local kind = schedule:poll(now, now / 1080, {
						players = players,
						shoppers = 0,
						freePumps = 2,
						stools = 1,
						coffeeShare = CoffeeConfig.Crew[players].Share,
						hasRoom = hasRoom,
						motelShare = MotelConfig.Crew[players].Share,
					})
					all += if kind then 1 else 0
					lodgers += if kind == "Lodger" then 1 else 0
					diners += if kind == "Diner" then 1 else 0
				end
			end
			return all / 40, lodgers / 40, diners / 40
		end
		local all, lodgers, diners = count(true)
		local before, none, dinersBefore = count(false)
		equal(none, 0, "without a free room")
		near(all, before, 1, `customers a night for {players}`)
		near(diners, dinersBefore, 1.5, "they take nobody from the coffee counter")
		nights[players] = lodgers
	end
	print(
		string.format("        (a night, for 1 to 4 players: %.1f, %.1f, %.1f, %.1f)", table.unpack(nights))
	)
	assert(nights[1] >= 0.8 and nights[1] <= 3, "alone it should be rare")
	assert(nights[2] > nights[1] and nights[4] > nights[2], "a crew has more")
end)

case("prompts and the crew list: say what this player can do now, and what is missing", function()
	local function hint(kind: string, facts: any)
		facts.stock, facts.capacity, facts.shelfCapacity = 0, 6, 6
		return PromptHints.of(kind, facts) or {}
	end
	equal(hint("MotelDesk", { wants = 12 }).action, "Get key 12 from the board")
	equal(hint("MotelDesk", { wants = 12 }).isBlocked, true)
	equal(hint("MotelDesk", { wants = 0 }).action, "Get a key from the board")
	equal(hint("MotelDesk", { wants = 12, key = 11 }).action, "You have key 11")
	equal(hint("MotelDesk", { wants = 12, key = 12 }).action, "Hand over key 12")
	equal(hint("MotelDesk", { wants = 0, key = 13 }).action, "Hand over key 13")
	equal(hint("MotelKey", { room = 11, roomState = "Ready" }).action, nil)
	equal(hint("MotelKey", { room = 11, roomState = "Held", key = 11 }).action, "Hang the key back")
	equal(hint("MotelKey", { room = 11, roomState = "Used" }).isBlocked, true)
	equal(hint("MotelKey", { room = 11, roomState = "Taken", key = 12 }).action, "The key is not here")
	equal(hint("MotelRoom", {}).isBlocked, true)
	equal(hint("MotelRoom", { hasLinen = true }).isBlocked, nil)
	equal(hint("LinenCart", { hasLinen = true }).action, "Put the linen back")

	local facts = {
		hasPower = true,
		isRearDoorOpen = false,
		queue = 0,
		hasCashier = false,
		cars = 0,
		areCamerasDown = false,
		emptyShelves = 0,
		lowShelves = 0,
		pagesLeft = 0,
		pages = 0,
		lodgers = 1,
		calls = { 12 },
		used = { 11, 13 },
	}
	local list = Objectives.list(facts)
	equal(#list, 3)
	equal(`{list[1].text}, {list[1].value}`, "Motel desk, 1 waiting")
	equal(`{list[2].text}, {list[2].value}`, "Bring clean towels, room 12")
	equal(`{list[3].text}, {list[3].value}`, "Change the linen, rooms 11, 13")
	equal(Objectives.countUrgent(list), 2)
end)

case("a tip: money, and nothing else", function()
	local ledger = Ledger.new(StationConfig)
	local before = ledger.reputation
	ledger:tip(300)
	equal(ledger.earnings, 300)
	equal(ledger.served, 0)
	equal(ledger.reputation, before)
end)

case("the map: a door, a hook and a dark for each room, a cart, a desk, and nothing for room 14", function()
	local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
	local found = { MotelKey = {}, MotelRoom = {}, RoomDoor = {}, RoomDark = {} }
	local desk, cart, arthur
	for _, part in map:GetDescendants() do
		for tag, list in found do
			if part:HasTag(tag) then
				local number = part:GetAttribute("Room")
				assert(not list[number], `two {tag} for room {number}`)
				list[number] = part
			end
		end
		desk = if part:HasTag("MotelDesk") then part else desk
		cart = if part:HasTag("LinenCart") then part else cart
		arthur = if part:GetAttribute("Who") == "Arthur" then part else arthur
	end
	for tag, list in found do
		local count = 0
		for number in list do
			assert(table.find(MotelConfig.Rooms, number), `{tag} for room {number}`)
			count += 1
		end
		equal(count, #MotelConfig.Rooms, tag)
	end
	for number, part in found.MotelRoom do
		local sign = map.Motel[`MotelNumber{number}`].CFrame.Position
		near(part.CFrame.Position.X, sign.X, 0.1, `room {number} is not at its door`)
		near(part:GetAttribute("Outside").X, sign.X, 0.1)
		assert(part:GetAttribute("Outside").Z > 12.5 and part:GetAttribute("Inside").Z < 11)
	end
	local clerk = v(-54.6, 3.3, 1.2) -- behind the desk, where whoever works here stands
	for _, hook in found.MotelKey do
		assert((hook.CFrame.Position - clerk).Magnitude < MotelConfig.KeyRange, hook.Name)
	end
	assert((desk.CFrame.Position - clerk).Magnitude < MotelConfig.KeyRange, "the desk")
	assert(cart, "no cart")
	assert(arthur.CFrame.Position.Z > 5, "Arthur still stands where the crew works")
end)

---------------------------------------------------------------- a shift

local function boot(names: { string }?, prepare: ((any) -> ())?)
	local engine, players = Play.boot(names or { "Casey" }, nil, nil, function(engine)
		Hear.import(engine)
		if prepare then
			prepare(engine)
		end
	end)
	return engine, players[1], players
end
local function part(engine, tag: string, number: number?)
	for _, other in tagged(engine, tag) do
		if not number or other:GetAttribute("Room") == number then
			return other
		end
	end
	return nil
end
local BESIDE =
	{ MotelKey = v(0, 0, 3), MotelDesk = v(0, 0, -2.4), LinenCart = v(0, 0, 2.2), MotelRoom = v(0, 0, 3) }
local function use(engine, player, tag: string, number: number?)
	local thing = part(engine, tag, number)
	local at = thing.Position + BESIDE[tag]
	place(player, at.X, at.Z)
	trigger(engine, thing, player)
end
local function atDesk(engine)
	local desk = part(engine, "MotelDesk")
	for _, model in Play.walkers(engine) do
		if (model.HumanoidRootPart.Position - desk.Position).Magnitude < 6 then
			return model
		end
	end
	return nil
end
-- Brings somebody in, and waits until they have said which room they want.
local function guest(engine, player): (any, number)
	Play.command(engine, player, "Motel:Next")
	local desk = part(engine, "MotelDesk")
	local wish = waitUntil(engine, 60, "somebody who wants a room", function()
		return desk:GetAttribute("Wants")
	end)
	return assert(atDesk(engine), "nobody stands at the desk"), wish
end
local function giveKey(engine, player, number: number)
	use(engine, player, "MotelKey", number)
	use(engine, player, "MotelDesk")
end
local function check(engine, player, number: number, wanted: string)
	equal(part(engine, "MotelKey", number):GetAttribute("State"), wanted, `room {number}`)
end
local function report(engine, player, model, rule: number)
	local at = model.HumanoidRootPart.Position
	place(player, at.X + 3, at.Z)
	trigger(engine, model.HumanoidRootPart, player)
	Play.press(engine, Play.item(player, "Report", `Rule{rule}`))
end
local function gone(engine, model)
	waitUntil(engine, 120, "them to leave", function()
		return not model.Parent
	end)
end

case("a guest: asks for a room, gets its key, pays, sleeps, leaves, and the room needs linen", function()
	local engine, player = boot()
	local model, wish = guest(engine, player)
	local desk, root = part(engine, "MotelDesk"), model.HumanoidRootPart
	local word = MotelConfig.Words[wish]
	assert(model:GetAttribute("Speech"):find(word, 1, true), model:GetAttribute("Speech"))
	equal(desk.ProximityPrompt.ObjectText, `Wants room {wish}`)
	assert(root.CFrame.LookVector.Z < -0.9, "does not look at the desk")
	engine:run(12)
	assert(model:GetAttribute("Patience") < 1, "the bar stands still")
	local earned, reputation = state(engine, "Earnings"), state(engine, "Reputation")

	-- Without a key, and with the wrong one.
	use(engine, player, "MotelDesk")
	assert(Play.notices(player):find(`the key to room {wish}`, 1, true), Play.notices(player))
	local other = if wish == 11 then 12 else 11
	giveKey(engine, player, other)
	equal(player:GetAttribute("Key"), other, "they took the wrong key")
	assert(model:GetAttribute("Speech"):find(word, 1, true), "they do not say it again")
	equal(state(engine, "Earnings"), earned)
	use(engine, player, "MotelKey", wish)
	check(engine, player, other, "Ready")
	equal(player:GetAttribute("Key"), wish)
	assert(player.Character:FindFirstChild("RoomKey"), "no key to be seen")
	use(engine, player, "MotelDesk")
	equal(player:GetAttribute("Key"), nil)
	equal(player.Character:FindFirstChild("RoomKey"), nil)
	check(engine, player, wish, "Taken")
	equal(desk:GetAttribute("Wants"), nil)
	equal(state(engine, "Earnings") - earned, MotelConfig.Price)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Served)
	trigger(engine, desk, player)
	equal(state(engine, "Earnings") - earned, MotelConfig.Price, "paid twice")

	-- To the door, through it, and nobody can see them.
	local room, leaf = part(engine, "MotelRoom", wish), part(engine, "RoomDoor", wish)
	waitUntil(engine, 60, "the door to open", function()
		return leaf:GetAttribute("IsOpen")
	end)
	near(root.Position.X, room.Position.X, 2, "at another door")
	waitUntil(engine, 10, "the door to shut", function()
		return not leaf:GetAttribute("IsOpen")
	end)
	near(root.Position.Z, room:GetAttribute("Inside").Z, 0.1, "not behind the wall")
	engine:run(2)
	local went = engine.time
	waitUntil(engine, 200, "them to come out", function()
		return leaf:GetAttribute("IsOpen")
	end)
	assert(engine.time - went > MotelConfig.StaySeconds[1] - 5, "they hardly slept")
	waitUntil(engine, 10, "the key", function()
		return room:GetAttribute("State") == "Used"
	end)
	equal(room.ProximityPrompt.Enabled, true)
	gone(engine, model)

	-- Its key cannot be had before the bed is made.
	use(engine, player, "MotelKey", wish)
	equal(player:GetAttribute("Key"), nil)
	use(engine, player, "MotelRoom", wish)
	check(engine, player, wish, "Used")
	use(engine, player, "LinenCart")
	equal(player:GetAttribute("Linen"), true)
	assert(player.Character:FindFirstChild("LinenPile"), "no linen to be seen")
	use(engine, player, "MotelRoom", wish)
	equal(player:GetAttribute("Linen"), nil)
	check(engine, player, wish, "Ready")
	equal(leaf:GetAttribute("IsOpen"), true, "the door stays shut")
	engine:run(MotelConfig.DoorSeconds + 0.5)
	equal(leaf:GetAttribute("IsOpen"), false)
	equal(room.ProximityPrompt.Enabled, false)
	assertClean(engine)
end)

-- For boot(): every guest is like this.
local function crewOf(crew)
	return function(engine)
		local job = engine:require(engine.game:GetService("ReplicatedStorage").Shared.Logic.MotelJob)
		job.crew = function()
			return crew
		end
	end
end

case("towels: a guest calls, somebody brings them and gets a tip, or nobody does", function()
	for round = 1, 2 do
		local engine, player = boot({ "Casey" }, crewOf({ Share = 0, Patience = 2, Calls = 1 }))
		local model, wish = guest(engine, player)
		giveKey(engine, player, wish)
		local room, leaf = part(engine, "MotelRoom", wish), part(engine, "RoomDoor", wish)
		waitUntil(engine, 90, "the call", function()
			return room:GetAttribute("Needs")
		end)
		equal(room:GetAttribute("State"), "Taken")
		assert(Play.notices(player):find(`Room {wish} asks for`, 1, true), Play.notices(player))
		local earned = state(engine, "Earnings")
		if round == 1 then
			use(engine, player, "LinenCart")
			use(engine, player, "MotelRoom", wish)
			equal(state(engine, "Earnings") - earned, MotelConfig.Tip)
			equal(player:GetAttribute("Linen"), nil)
			waitUntil(engine, 5, "somebody at the door", function()
				return model:GetAttribute("Speech"):find("Towel")
					or model.HumanoidRootPart.Position.Z > 14 and leaf:GetAttribute("IsOpen")
			end)
			waitUntil(engine, 15, "them to go in again", function()
				return not leaf:GetAttribute("IsOpen")
			end)
			assert(model.HumanoidRootPart.Position.Z < 10, "still outside")
		else
			engine:run(MotelConfig.CallSeconds + 1)
			equal(room:GetAttribute("Needs"), nil, "they wait forever")
			equal(state(engine, "Earnings"), earned)
		end
		gone(engine, model)
		equal(room:GetAttribute("State"), "Used")
		assertClean(engine)
	end
end)

case("nobody comes: they walk out once, the desk is free again, and no key is lost", function()
	local engine, player = boot({ "Casey" }, crewOf({ Share = 0, Patience = 0.4, Calls = 0 }))
	local model, wish = guest(engine, player)
	use(engine, player, "MotelKey", wish)
	local reputation = state(engine, "Reputation")
	waitUntil(engine, 400, "them to give up", function()
		if part(engine, "MotelDesk"):GetAttribute("Wants") then
			reputation = state(engine, "Reputation") -- others in the store walk out too
			return false
		end
		return true
	end)
	equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.WalkedOut)
	use(engine, player, "MotelDesk")
	equal(player:GetAttribute("Key"), wish)
	use(engine, player, "MotelKey", wish)
	equal(player:GetAttribute("Key"), nil, "it is not hung back")
	check(engine, player, wish, "Ready")
	gone(engine, model)
	guest(engine, player)
	assertClean(engine)
end)

case("full: three guests take three rooms, the fourth is not let in, and then any room will do", function()
	local engine, player = boot()
	local models = {}
	for i = 1, 3 do
		local model, wish = guest(engine, player)
		Play.command(engine, player, "Motel:Next")
		assert(Play.notices(player):find("desk is taken", 1, true), "two at one desk")
		giveKey(engine, player, wish)
		models[i] = model
		engine:run(3)
	end
	Play.command(engine, player, "Motel:Next")
	engine:run(40)
	equal(atDesk(engine), nil, "a fourth guest without a bed")
	for _, model in models do
		gone(engine, model)
	end
	local model, wish = guest(engine, player)
	equal(wish, 0, "they ask for a room that is not clean")
	equal(part(engine, "MotelDesk").ProximityPrompt.ObjectText, "Takes any room")
	use(engine, player, "LinenCart")
	use(engine, player, "MotelRoom", 13)
	giveKey(engine, player, 13)
	check(engine, player, 13, "Taken")
	assert(model.Parent)
	assertClean(engine)
end)

case("the next guest keeps the room while the one before is still on the way home", function()
	local engine, player = boot()
	local first, wish = guest(engine, player)
	giveKey(engine, player, wish)
	local room = part(engine, "MotelRoom", wish)
	waitUntil(engine, 200, "them to leave the room", function()
		return room:GetAttribute("State") == "Used"
	end)
	use(engine, player, "LinenCart")
	use(engine, player, "MotelRoom", wish)
	-- As quick as nobody could be, but the rules must hold.
	local service = engine:require(engine.game:GetService("ServerScriptService").Server.Services.MotelService)
	assert(first.Parent, "already gone")
	local someone = { say = function() end }
	local stay = service.reserve(someone)
	repeat
		service.ask(stay)
	until stay.wish == wish
	use(engine, player, "MotelKey", wish)
	use(engine, player, "MotelDesk")
	equal(stay.room, wish)
	gone(engine, first)
	equal(room:GetAttribute("State"), "Taken", "the one before took the room with them")
	service.leaveDesk(stay)
end)

case(
	"one that is not a person: shows it at the desk, on the camera, and can be reported from there",
	function()
		local engine, player = boot()
		Play.command(engine, player, "Tell:FacesAway")
		local model = guest(engine, player)
		assert(model.HumanoidRootPart.CFrame.LookVector.Z > 0.8, "it faces the desk")
		local reputation = state(engine, "Reputation")
		report(engine, player, model, 2)
		equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.Reported)
		equal(part(engine, "MotelDesk"):GetAttribute("Wants"), nil, "it can still get a key")
		gone(engine, model)

		Play.command(engine, player, "Tell:KnowsName")
		model = guest(engine, player)
		assert(not model:GetAttribute("Speech"):find("Casey"), "first it says what it wants")
		waitUntil(engine, 20, "the name", function()
			return model:GetAttribute("Speech"):find("Casey", 1, true)
		end)
		report(engine, player, model, 3)
		gone(engine, model)

		Play.command(engine, player, "Tell:NoSteps")
		model = guest(engine, player)
		equal(engine.evidence[model], "NoSteps")
		report(engine, player, model, 1)
		gone(engine, model)

		-- Whoever is at the desk is in the middle of the fifth camera.
		model = guest(engine, player)
		local camera = nil
		for _, other in tagged(engine, "CCTVCamera") do
			camera = if other:GetAttribute("CameraId") == 5 then other else camera
		end
		local seen = camera.CFrame:PointToObjectSpace(model.HumanoidRootPart.Position)
		assert(seen.Z < 0 and math.abs(seen.X / seen.Z) < 0.4 and math.abs(seen.Y / seen.Z) < 0.4, `{seen}`)
		reputation = state(engine, "Reputation")
		report(engine, player, model, 1)
		equal(state(engine, "Reputation") - reputation, StationConfig.Reputation.ReportedWrongly)
		gone(engine, model)
		assertClean(engine)
	end
)

case("let in by mistake: it pays, thanks, sleeps and leaves like anybody", function()
	local engine, player = boot()
	Play.command(engine, player, "Tell:FacesAway")
	local model, wish = guest(engine, player)
	local earned = state(engine, "Earnings")
	giveKey(engine, player, wish)
	equal(state(engine, "Earnings") - earned, MotelConfig.Price)
	equal(model.HumanoidRootPart:FindFirstChild("ProximityPrompt"), nil, "it can still be reported")
	gone(engine, model)
	check(engine, player, wish, "Used")
	local notices = Play.notices(player):lower()
	for _, word in { "not a person", "anomaly", "mistake" } do
		assert(not notices:find(word, 1, true), notices)
	end
	assertClean(engine)
end)

case("hands: linen and a box never together, nobody runs with linen, and a fall empties them", function()
	local engine, player = boot()
	use(engine, player, "LinenCart")
	equal(player:GetAttribute("Linen"), true)
	local crate = tagged(engine, "SupplyCrate")[1]
	place(player, crate.Position.X + 3, crate.Position.Z)
	trigger(engine, crate, player)
	equal(player:GetAttribute("Linen"), nil)
	assert(player:GetAttribute("BoxCount"), "no box")
	use(engine, player, "MotelKey", 11)
	equal(player:GetAttribute("BoxCount"), nil)
	equal(player:GetAttribute("Key"), 11)
	use(engine, player, "LinenCart")
	equal(player:GetAttribute("Key"), nil)
	check(engine, player, 11, "Ready")
	Play.send(engine, player, "Move", table.find(MoveConfig.Paces, "Sprint"))
	engine:run(0.5)
	assert(player:GetAttribute("Pace") ~= "Sprint", "runs with linen")
	use(engine, player, "LinenCart")
	equal(player:GetAttribute("Linen"), nil, "it is not put back")
	use(engine, player, "MotelKey", 12)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	engine:run(8)
	equal(player:GetAttribute("Key"), nil)
	check(engine, player, 12, "Ready")
	assertClean(engine)
end)

case("cheating and leaving: nothing from far away, and a key comes back from whoever is gone", function()
	local engine, player, players = boot({ "Casey", "Robin" })
	local hook = part(engine, "MotelKey", 11)
	place(player, 0, 14)
	trigger(engine, hook, player)
	equal(player:GetAttribute("Key"), nil)
	local model, wish = guest(engine, player)
	local earned = state(engine, "Earnings")
	engine:asClient(player, function()
		player:SetAttribute("Key", wish)
	end)
	use(engine, player, "MotelDesk")
	equal(state(engine, "Earnings"), earned, "an imaginary key")
	player:SetAttribute("Key", nil)
	use(engine, player, "MotelRoom", wish)
	check(engine, player, wish, "Ready")
	use(engine, player, "LinenCart")
	use(engine, player, "MotelRoom", wish)
	equal(player:GetAttribute("Linen"), true, "a made bed is not made again, for credit")
	check(engine, player, wish, "Ready")
	use(engine, players[2], "MotelKey", wish)
	check(engine, player, wish, "Held")
	engine:leave(players[2])
	engine:run(1)
	check(engine, player, wish, "Ready")
	giveKey(engine, player, wish)
	check(engine, player, wish, "Taken")
	assert(model.Parent)
	assertClean(engine)
end)

case(
	"the night ends with one at the desk, one asleep and a key in a hand: the next one starts clean",
	function()
		local engine, player = boot()
		local _, wish = guest(engine, player)
		giveKey(engine, player, wish)
		engine:run(25)
		guest(engine, player)
		use(engine, player, "MotelKey", if wish == 11 then 12 else 11)
		Play.command(engine, player, "Dawn")
		waitUntil(engine, 60, "the end", function()
			return state(engine, "State") ~= "Shift"
		end)
		engine:run(2)
		equal(#Play.walkers(engine), 0)
		equal(player:GetAttribute("Key"), nil)
		equal(part(engine, "MotelDesk"):GetAttribute("Wants"), nil)
		for _, number in MotelConfig.Rooms do
			equal(part(engine, "MotelRoom", number):GetAttribute("State"), nil)
			equal(part(engine, "MotelRoom", number).ProximityPrompt.Enabled, false)
			equal(part(engine, "RoomDoor", number):GetAttribute("IsOpen") == true, false)
		end
		for _, card in engine.workspace:GetDescendants() do
			if card.Name == "KeyCard" then
				equal(card.Transparency, 1, "a card is left on the board")
			end
		end
		assertClean(engine)
	end
)

---------------------------------------------------------------- what players see and hear

case("the screen: the crew list, the prompts and the bell say what is wanted, and it fits a phone", function()
	local engine, player = boot()
	local Input = roblox.Enum.ProximityPromptInputType
	local function look(tag: string, number: number?, input: any?): string
		local thing = part(engine, tag, number)
		local at = thing.Position + BESIDE[tag]
		place(player, at.X, at.Z)
		engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(function(owner)
			return owner == player
		end, thing.ProximityPrompt, input or Input.Keyboard)
		engine:run(0.1)
		local text =
			`{Play.item(player, "Prompts", "Object").Text} / {Play.item(player, "Prompts", "Action").Text}`
		if input == Input.Touch then
			Play.assertFitsPhone(engine, player, "Prompts")
		end
		engine.signal(thing.ProximityPrompt, "PromptHidden"):fire()
		engine:run(0.1)
		return text
	end
	local from = engine.time
	local _, wish = guest(engine, player)
	engine:run(0.5)
	assert(Hear.since(engine, from, player).DoorChime, "no bell")
	local found = false
	for _, label in Play.gui(player, "Crew"):GetDescendants() do
		found = found or (label:IsA("TextLabel") and label.Text == "Motel desk")
	end
	assert(found, "the crew list does not mention it")
	equal(look("MotelDesk"), `Wants room {wish} / Get key {wish} from the board`)
	look("MotelDesk", nil, Input.Touch)
	equal(look("MotelKey", wish), `Room {wish} / Take the key`)
	use(engine, player, "MotelKey", wish)
	equal(look("MotelKey", wish), `Room {wish} / Hang the key back`)
	equal(look("MotelDesk"), `Wants room {wish} / Hand over key {wish}`)
	use(engine, player, "MotelDesk")
	equal(look("MotelKey", wish), `Room {wish} / The key is not here`)
	equal(look("LinenCart"), "Linen cart / Take clean linen")
	assertClean(engine)
end)

local function reportOnTheWay(engine, player, z: number)
	local known = {}
	for _, other in Play.walkers(engine) do
		known[other] = true
	end
	Play.command(engine, player, "Motel:Next")
	local model = waitUntil(engine, 60, `one at {z}`, function()
		for _, other in Play.walkers(engine) do
			local at = other.HumanoidRootPart.Position
			if not known[other] and math.abs(at.Z - z) < 2 and at.X < -42 and at.X > -56 then
				return other
			end
		end
		return nil
	end)
	report(engine, player, model, 1)
	gone(engine, model)
end
-- Each in a night of its own: the station would not survive all of them in one.
local WAYS = {
	["sleeps"] = function(engine, player)
		local model, wish = guest(engine, player)
		giveKey(engine, player, wish)
		gone(engine, model)
	end,
	["gives up"] = function(engine, player)
		gone(engine, (guest(engine, player)))
	end,
	["is reported at the desk"] = function(engine, player)
		local model = guest(engine, player)
		report(engine, player, model, 1)
		gone(engine, model)
	end,
	["is reported in the lot"] = function(engine, player)
		reportOnTheWay(engine, player, 40)
		reportOnTheWay(engine, player, 24)
	end,
	["is reported in the door"] = function(engine, player)
		reportOnTheWay(engine, player, 14)
	end,
}
case("the ways: a guest walks through nothing, however the visit ends", function()
	for how, visit in WAYS do
		local engine, player = boot({ "Casey" }, crewOf({ Share = 0, Patience = 0.5, Calls = 0 }))
		engine.walls = {}
		for _, block in engine.workspace.Map:GetDescendants() do
			if block:IsA("BasePart") and block.CanCollide and block.Size.Y > 1.5 then
				if
					not block:HasTag("Boundary")
					and not block:HasTag("Door")
					and not block:HasTag("AutoDoor")
				then
					table.insert(engine.walls, block)
				end
			end
		end
		table.clear(engine.collisions)
		visit(engine, player)
		for wall, where in engine.collisions do
			-- Others in the store take something from a shelf and stand right in front of it.
			local isShelf = wall:find("ShelfSpine") or wall:find("Refrigerator")
			assert(isShelf and where.X > -34.5, `who {how}: through {wall} at {where}`)
		end
		engine.walls = nil
		assertClean(engine)
	end
end)

case("the doors: there only while they are open, and nobody goes through a wall or the desk", function()
	local engine, player = boot()
	local leaf, dark
	Play.command(engine, player, "Motel:Next")
	local desk = part(engine, "MotelDesk")
	engine.draws = true
	place(player, -56, 20)
	local model, wish, wasOpen, wasThere
	local out = {}
	local function solid(at): string?
		for _, block in engine.game:GetService("Workspace").Map.Motel:GetDescendants() do
			if block:IsA("BasePart") and block.CanCollide and block.Size.Y > 2 then
				local here = block.CFrame:PointToObjectSpace(at)
				local half = block.Size / 2
				if math.abs(here.X) < half.X and math.abs(here.Y) < half.Y and math.abs(here.Z) < half.Z then
					return block.Name
				end
			end
		end
		return nil
	end
	for _ = 1, 1200 do
		engine:run(0.1)
		model = model or Play.walkers(engine)[1]
		if desk:GetAttribute("Wants") and not wish then
			wish = desk:GetAttribute("Wants")
			leaf, dark = part(engine, "RoomDoor", wish), part(engine, "RoomDark", wish)
			equal(leaf.Transparency, 1)
			giveKey(engine, player, wish)
			place(player, -56, 20)
		end
		if model and model:FindFirstChild("HumanoidRootPart") then
			local at = model.HumanoidRootPart.Position
			local isAtDoor = leaf and leaf:GetAttribute("IsOpen")
			local inside = leaf and at.Z < 12 and math.abs(at.X - leaf.Position.X) < 2.5
			local wall = solid(at)
			if wall and not (isAtDoor or inside) then
				out[wall] = true
			end
		end
		if leaf and leaf:GetAttribute("IsOpen") then
			wasOpen = true
			equal(leaf.Transparency, 0)
			equal(dark.Transparency, 0)
			wasThere = true
		elseif wasOpen then
			break
		end
	end
	assert(wasThere, "no door opened")
	equal(next(out), nil, `through {next(out)}`)
	engine:run(2)
	equal(leaf.Transparency, 1, "it stays after it is shut")
	equal(dark.Transparency, 1)
	assertClean(engine)
end)

---------------------------------------------------------------- whole nights

case("night 2: nobody wants a room yet, and on night 3 somebody does", function()
	for night = 2, 3 do
		local engine, players = Play.boot({ "Casey", "Robin", "Sam", "Alex" }, 600, 3, function(engine)
			engine.workspace:SetAttribute("TestNight", night)
		end)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came = {}, false
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		Bot.run(engine, bots, 620, function()
			came = came or part(engine, "MotelDesk"):GetAttribute("Wants") ~= nil
			return state(engine, "State") ~= "Shift" or (night == 3 and came)
		end)
		equal(came, night == 3, `night {night}`)
		assertClean(engine)
	end
end)

for _, crew in { { "Casey" }, { "Casey", "Robin", "Sam", "Alex" } } do
	case(`a whole night with {#crew}: guests come, get their keys, and the night goes well`, function()
		local engine, players = Play.boot(crew, 700, 11)
		engine.draws, engine.frame = false, 1 / 20
		local bots, came, let, last = {}, 0, 0, nil
		for i, player in players do
			bots[i] = Bot.new(engine, player)
		end
		local states = {}
		Bot.run(engine, bots, 760, function()
			local wants = part(engine, "MotelDesk"):GetAttribute("Wants")
			came += if wants and not last then 1 else 0
			last = wants
			for _, room in tagged(engine, "MotelRoom") do
				local now = room:GetAttribute("State")
				let += if now == "Taken" and states[room] ~= "Taken" then 1 else 0
				states[room] = now
			end
			return state(engine, "State") ~= "Shift"
		end)
		print(`        ({came} came to the desk, {let} got a room; {Bot.results(players[1])[1]})`)
		equal(state(engine, "State"), "Results")
		if #crew > 1 then
			assert(came >= 2, `only {came} came`)
			assert(let >= 0.5 * came, `{let} of {came} got a room`)
		end
		assertClean(engine)
	end)
end

Check.finish()
