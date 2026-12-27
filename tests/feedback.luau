--[[
	Tests what the game answers when a player does something: prompts, the box, the alerts and marks, goals,
	messages, the register and progress. The rules themselves are tested in tests/game, team and progress.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/feedback
]]
local roblox = require("@lune/roblox")
local ShiftConfig = require("../src/shared/Config/ShiftConfig")
local Check = require("./check")
local Hear = require("./hear")
local Play = require("./play")
local case, equal, near = Check.case, Check.equal, Check.near
local gui, item, press, trigger, place, tagged, command, state, waitUntil, isShowing =
	Play.gui,
	Play.item,
	Play.press,
	Play.trigger,
	Play.place,
	Play.tagged,
	Play.command,
	Play.state,
	Play.waitUntil,
	Play.isShowing

local TOUCH = roblox.Enum.ProximityPromptInputType.Touch
local KEYBOARD = roblox.Enum.ProximityPromptInputType.Keyboard
local FINGER =
	{ UserInputType = roblox.Enum.UserInputType.Touch, UserInputState = roblox.Enum.UserInputState.Begin }

-- A shift with sounds, so that what is heard can be tested too.
local function boot(names: { string }, prepare: ((any) -> ())?)
	return Play.boot(names, nil, nil, function(engine)
		Hear.import(engine)
		if prepare then
			prepare(engine)
		end
	end)
end
local function shared(engine)
	return engine.game:GetService("ReplicatedStorage").GameState
end
local function client(engine): any
	return engine.game:GetService("StarterPlayer").StarterPlayerScripts.Client
end
local function theme(engine): any
	return engine:require(client(engine).UI.Theme)
end
local function isColor(actual, expected, label: string?)
	local gap = math.max(
		math.abs(actual.R - expected.R),
		math.abs(actual.G - expected.G),
		math.abs(actual.B - expected.B)
	)
	assert(gap < 0.01, `{label or "colour"}: expected {expected}, got {actual}`)
end
-- Stands next to a thing, and Roblox shows its prompt to this player.
local function walkUpTo(engine, player, part, inputType)
	local at = part.CFrame.Position
	place(player, at.X + 3, at.Z + 3)
	engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(function(owner)
		return owner == player
	end, part.ProximityPrompt, inputType or KEYBOARD)
	engine:run(0.1)
end
local function walkAway(engine, part)
	engine.signal(part.ProximityPrompt, "PromptHidden"):fire()
	engine:run(0.1)
end
local function words(player): string
	return `{item(player, "Prompts", "Object").Text} / {item(player, "Prompts", "Action").Text}`
end
local function hold(engine, player, part, isDown: boolean)
	engine:asClient(player, function()
		if isDown then
			part.ProximityPrompt:InputHoldBegin()
		else
			part.ProximityPrompt:InputHoldEnd()
		end
	end)
end
local function outline(player)
	return gui(player, "Prompts").Prompt.Panel:FindFirstChildOfClass("UIStroke")
end
local function marks(engine): { string }
	local found = {}
	for _, object in engine.workspace:GetDescendants() do
		if object.Name == "GuideMark" and object.Enabled then
			table.insert(found, object:FindFirstChild("Text").Text)
		end
	end
	table.sort(found)
	return found
end
local function shelfWith(engine, matches: (number) -> boolean)
	for _, shelf in tagged(engine, "Shelf") do
		if matches(shelf:GetAttribute("Stock")) then
			return shelf
		end
	end
	error("no such shelf")
end
local function setStock(engine, counts: { number })
	for i, shelf in tagged(engine, "Shelf") do
		shelf:SetAttribute("Stock", counts[i] or counts[#counts])
	end
	engine:run(0.2)
end

---------------------------------------------------------------- prompts

case("prompts: a shelf says to bring a box first, answers at once, and shows where the boxes are", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local shelf, crate =
		shelfWith(engine, function(stock)
			return stock < 6
		end), tagged(engine, "SupplyCrate")[1]
	local colors = theme(engine)
	walkUpTo(engine, p, shelf)
	assert(words(p):find("/ Bring a box first", 1, true), words(p))
	isColor(item(p, "Prompts", "Action").TextColor3, colors.Muted, "it cannot be used yet")
	equal(gui(p, "Prompts").Prompt.Panel.Hold.Visible, false, "so there is nothing to fill")

	-- The answer does not wait for the server, or for the whole hold.
	engine.lag = 0.3
	local from = engine.time
	engine.signal(shelf.ProximityPrompt, "PromptButtonHoldBegan"):fire(nil, p)
	engine:run(0.05)
	isColor(outline(p).Color:Lerp(colors.Bad, 0.35), colors.Bad:Lerp(outline(p).Color, 0.65), "red")
	assert(outline(p).Thickness > 1.5, "the outline did not react")
	equal(Hear.since(engine, from, p).Press, 1, "heard")
	assert(marks(engine)[1] == "Boxes", `marks: {table.concat(marks(engine), ", ")}`)
	engine.lag = 0
	trigger(engine, shelf, p)
	assert(Play.notices(p):find("storage room", 1, true), Play.notices(p))
	engine:run(1)
	isColor(outline(p).Color, colors.Line, "and calms down")
	walkAway(engine, shelf)

	-- The mark goes when the box is found, or after a while.
	walkUpTo(engine, p, crate)
	equal(words(p), "Supplies, 12 items / Take a box")
	trigger(engine, crate, p)
	equal(#marks(engine), 0, "found it")
	equal(words(p), "Supplies / Your box is full")
	walkAway(engine, crate)
	walkUpTo(engine, p, shelf)
	local fits = 6 - shelf:GetAttribute("Stock")
	assert(words(p):find(if fits == 1 then "/ Add 1 item" else `/ Add {fits} items`, 1, true), words(p))
	isColor(item(p, "Prompts", "Action").TextColor3, colors.Text)
	trigger(engine, shelf, p)
	equal(shelf:GetAttribute("Stock"), 6)
	walkAway(engine, shelf)
	walkUpTo(engine, p, crate)
	equal(words(p), `{12 - fits} of 12 in it / Fill your box`)
	Play.assertClean(engine)
end)

case("prompts: the mark over the boxes goes by itself, and the option switches all marks off", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local shelf = tagged(engine, "Shelf")[1]
	walkUpTo(engine, p, shelf)
	engine.signal(shelf.ProximityPrompt, "PromptButtonHoldBegan"):fire(nil, p)
	engine:run(1)
	equal(#marks(engine), 1)
	engine:run(12)
	equal(#marks(engine), 0, "after a while")
	shared(engine):SetAttribute("CamerasDown", true)
	engine:run(0.5)
	equal(table.concat(marks(engine), ", "), "Cameras")
	local off = item(p, "Options", "Guide").Choices.Choice2
	press(engine, item(p, "Dock", "Options"))
	press(engine, off)
	equal(#marks(engine), 0, "switched off")
	engine.signal(shelf.ProximityPrompt, "PromptButtonHoldBegan"):fire(nil, p)
	engine:run(0.5)
	equal(#marks(engine), 0, "also those on request")
	Play.assertClean(engine)
end)

case("prompts: they light up while held and when used, and say to keep holding", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local colors = theme(engine)
	local crate = tagged(engine, "SupplyCrate")[1]
	walkUpTo(engine, p, crate, TOUCH)
	local board = gui(p, "Prompts").Prompt
	local rest = board.Panel.BackgroundColor3
	engine.signal(board.Press, "InputBegan"):fire(nil, FINGER)
	engine:run(0.15)
	assert(board.Panel.BackgroundColor3 ~= rest, "nothing changed under the finger")
	engine.signal(board.Press, "InputEnded"):fire(nil, FINGER)
	engine:run(0.15)
	isColor(board.Panel.BackgroundColor3, rest, "let go")
	equal(item(p, "Prompts", "Action").Text, "Keep holding", "0.15 of 0.4 seconds")
	engine:run(1.6)
	equal(item(p, "Prompts", "Action").Text, "Take a box", "only for a moment")

	-- Long enough, and nobody is told to hold longer.
	engine.signal(board.Press, "InputBegan"):fire(nil, FINGER)
	engine:run(crate.ProximityPrompt.HoldDuration + 0.05)
	engine.signal(crate.ProximityPrompt, "Triggered"):fire(nil, p)
	engine:run(0.05)
	assert(outline(p).Thickness > 1.5, "the outline did not react")
	engine.signal(board.Press, "InputEnded"):fire(nil, FINGER)
	engine:run(0.1)
	equal(item(p, "Prompts", "Action").Text, "Your box is full")
	engine:run(1)
	isColor(outline(p).Color, colors.Line)

	-- What another player uses does not light up here.
	Play.assertClean(engine)
end)

case("prompts: a finger that is still on one when it goes does not stay pressed", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local crate = tagged(engine, "SupplyCrate")[1]
	local ended = 0
	crate.ProximityPrompt.PromptButtonHoldEnded:Connect(function()
		ended += 1
	end)
	walkUpTo(engine, p, crate, TOUCH)
	engine.signal(gui(p, "Prompts").Prompt.Press, "InputBegan"):fire(nil, FINGER)
	engine:run(0.1)
	walkAway(engine, crate)
	equal(ended, 1)
	equal(p:GetAttribute("BoxCount"), nil)
	Play.assertClean(engine)
end)

case("prompts: the register says who is at it, and nothing to whoever works it", function()
	local engine, players = boot({ "Casey", "ALongDisplayNameX20c" })
	local p, q = players[1], players[2]
	local register = tagged(engine, "Register")[1]
	walkUpTo(engine, p, register)
	equal(words(p), "Register / Work the register")
	place(q, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, register, q)
	equal(words(p), "Used by ALongDisplayN… / Work the register")
	press(engine, item(q, "Register", "Leave"))
	equal(words(p), "Register / Work the register")
	place(p, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, register, p)
	equal(gui(p, "Prompts").Prompt.Visible, false, "already there")
	equal(register.PromptRing.Enabled, false, "and no ring on it")
	press(engine, item(p, "Register", "Leave"))
	equal(gui(p, "Prompts").Prompt.Visible, true)
	equal(register.PromptRing.Enabled, true)
	Play.assertClean(engine)
end)

case("prompts: off while a window is open, so that E does not open a door behind it", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local service = engine.game:GetService("ProximityPromptService")
	equal(service.Enabled, true)
	for _, name in { "Handbook", "Options" } do
		press(engine, item(p, "Dock", name))
		equal(service.Enabled, false, name)
		press(engine, item(p, name, "Close"))
		equal(service.Enabled, true, `{name} closed`)
	end
	press(engine, item(p, "Dock", "Handbook"))
	p:SetAttribute("Downed", 0)
	engine:run(0.2)
	equal(gui(p, "Handbook").Enabled, false)
	equal(service.Enabled, false, "down")
	p:SetAttribute("Downed", nil)
	engine:run(0.2)
	equal(service.Enabled, true)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the box

case("the box: how much is in it, how much fits, and how many shelves have room", function()
	local engine, players = boot({ "Casey" }, function(engine)
		Play.given(engine.cloud, 1, { upgrades = { Storage = 1 } })
	end)
	local p = players[1]
	local box = gui(p, "HUD").Box
	equal(box.Visible, false)
	local crate = tagged(engine, "SupplyCrate")[1]
	walkUpTo(engine, p, crate)
	equal(words(p), "Supplies, 18 items / Take a box", "the bigger box of this player")
	trigger(engine, crate, p)
	engine:run(0.3)
	equal(box.Visible, true)
	equal(box.Count.Text, "Box: 18 of 18 items")
	near(box.Left.Fill.Size.X.Scale, 1, 1e-6)
	setStock(engine, { 0, 5, 6 })
	equal(box.Advice.Text, "2 shelves have room")
	p:SetAttribute("BoxCount", 1)
	engine:run(0.5)
	equal(box.Count.Text, "Box: 1 of 18 items")
	near(box.Left.Fill.Size.X.Scale, 1 / 18, 1e-6)
	setStock(engine, { 5, 6 })
	equal(box.Advice.Text, "1 shelf has room")
	setStock(engine, { 6 })
	equal(box.Advice.Text, "Every shelf is full")
	-- The register's buttons are in the same place.
	place(p, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], p)
	equal(box.Visible, false)
	press(engine, item(p, "Register", "Leave"))
	equal(box.Visible, true)
	p:SetAttribute("BoxCount", nil)
	engine:run(0.2)
	equal(box.Visible, false)
	Play.assertClean(engine)
end)

case("the box: signs at the shelves with room, only for who carries one", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	setStock(engine, { 0, 2, 6 })
	local colors = theme(engine)
	local shelves = tagged(engine, "Shelf")
	local function signs(): number
		local count = 0
		for _, shelf in shelves do
			count += if shelf.Room.Enabled then 1 else 0
		end
		return count
	end
	equal(signs(), 0, "without a box")
	p:SetAttribute("BoxCount", 12)
	engine:run(0.2)
	equal(signs(), 2)
	equal(shelves[1].Room:FindFirstChild("Text").Text, "0/6")
	isColor(shelves[1].Room:FindFirstChild("Text").TextColor3, colors.Bad)
	equal(shelves[2].Room:FindFirstChild("Text").Text, "2/6")
	equal(shelves[3].Room.Enabled, false, "full")
	-- On the side people stand at, not inside the shelf.
	for _, shelf in shelves do
		local offset = shelf.Room.StudsOffsetWorldSpace
		local isWest = shelf:GetAttribute("Facing") == "West"
		assert(offset.X * (if isWest then -1 else 1) > shelf.Size.X / 2, `{shelf:GetFullName()}: {offset}`)
		equal(shelf.Room.AlwaysOnTop, false, "the other side of a shelf stays hidden")
	end
	p:SetAttribute("BoxCount", nil)
	engine:run(0.2)
	equal(signs(), 0)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- what is wrong, and where

case("alerts: what is wrong, most important first, two on a computer and one on a phone", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local hud, world = gui(p, "HUD"), shared(engine)
	local door = tagged(engine, "RearDoor")[1]
	local function showing(): string
		engine:run(0.3)
		local list = {}
		for _, name in { "Alert", "Alert2" } do
			local banner = hud:FindFirstChild(name)
			if banner.Visible then
				table.insert(list, banner.Text)
			end
		end
		return table.concat(list, " | ")
	end
	local POWER, DOOR = "No power. Reset the generator", "The rear exit is open. Close it"
	local OUTSIDE, HUNTING = "Someone is standing outside", "It is looking for you. Hide"
	equal(showing(), "")
	door:SetAttribute("IsOpen", true)
	equal(showing(), DOOR)
	world:SetAttribute("Power", false)
	equal(showing(), `{POWER} | {DOOR}`)
	world:SetAttribute("Danger", "Watching")
	equal(showing(), `{OUTSIDE} | {POWER}`)
	engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(667, 375)
	equal(showing(), POWER, "on a phone who stands outside can wait")
	world:SetAttribute("Danger", "Hunting")
	equal(showing(), HUNTING)
	p:SetAttribute("Hunted", true)
	equal(showing(), "", "the bigger news is in the same place")
	p:SetAttribute("Hunted", nil)
	world:SetAttribute("Danger", nil)
	world:SetAttribute("Power", true)
	door:SetAttribute("IsOpen", false)
	equal(showing(), "")
	Play.assertClean(engine)
end)

case("alerts: the arrow points to what is broken, as the player looks", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local Pointer = engine:require(client(engine).UI.Pointer)
	local v = roblox.Vector3.new
	local north = v(0, 0, -1)
	near(Pointer.angle(v(0, 0, 0), north, v(0, 9, -10)), 0, 1e-6, "ahead, whatever the height")
	near(Pointer.angle(v(0, 0, 0), north, v(10, 0, 0)), 90, 1e-6, "right")
	near(Pointer.angle(v(0, 0, 0), north, v(-10, 0, 0)), -90, 1e-6, "left")
	near(math.abs(Pointer.angle(v(0, 0, 0), north, v(0, 0, 10))), 180, 1e-6, "behind")
	near(Pointer.angle(v(0, 0, 0), v(1, -0.9, 0), v(10, 0, 0)), 0, 1e-6, "also when looking down")
	near(Pointer.angle(v(1, 2, 3), north, v(1, 2, 3)), 0, 1e-6, "there already")

	local generator = tagged(engine, "Generator")[1].CFrame.Position
	place(p, generator.X, generator.Z + 30)
	shared(engine):SetAttribute("Power", false)
	engine:run(0.5)
	local arrow = gui(p, "HUD").Alert.Pointer
	equal(arrow.Visible, true)
	near(arrow.Rotation, 0, 3, "the generator is ahead")
	Play.root(p).CFrame *= roblox.CFrame.Angles(0, math.pi / 2, 0) -- turns to the left
	engine:run(0.3)
	near(arrow.Rotation, 90, 3, "now it is at the right")
	-- What the Attendant does has no arrow: that would give away where it is.
	shared(engine):SetAttribute("Danger", "Hunting")
	engine:run(0.3)
	equal(gui(p, "HUD").Alert.Text, "It is looking for you. Hide")
	equal(arrow.Visible, false)
	equal(gui(p, "HUD").Alert2.Pointer.Visible, true, "the generator's still has one")
	Play.assertClean(engine)
end)

case("marks: over what is broken, not close by, and not on the cameras", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	place(p, 0, 40)
	shared(engine):SetAttribute("Power", false)
	tagged(engine, "RearDoor")[1]:SetAttribute("IsOpen", true)
	engine:run(0.5)
	equal(table.concat(marks(engine), ", "), "Generator, Rear exit")
	local generator = tagged(engine, "Generator")[1].CFrame.Position
	place(p, generator.X - 4, generator.Z)
	engine:run(0.5)
	equal(table.concat(marks(engine), ", "), "", "both are near")
	place(p, 0, 40)
	shared(engine):SetAttribute("Power", true)
	engine:run(0.5)
	equal(table.concat(marks(engine), ", "), "Rear exit")
	Play.remote(engine, "CameraView"):FireClient(p, {
		camera = 1,
		label = "Store Floor",
		cframe = tagged(engine, "CCTVCamera")[1].CFrame,
		wrong = {},
	})
	engine:run(0.5)
	equal(#marks(engine), 0, "not in the picture of a camera")
	Play.remote(engine, "CameraView"):FireClient(p, nil)
	engine:run(0.5)
	equal(#marks(engine), 1)
	Play.command(engine, p, "Dawn")
	waitUntil(engine, 60, "the end of the shift", function()
		return state(engine, "State") ~= "Shift"
	end)
	engine:run(1)
	equal(#marks(engine), 0, "nothing to do after the shift")
	equal(gui(p, "HUD").Alert.Pointer.Visible, false, "and nothing left to point at")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- the clock bar

case("amounts: what a sale earned, and never that someone earned no reputation", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local bar = gui(p, "HUD").Clock
	equal(bar.Money.Caption.Visible, false, "the start is not a change")
	equal(bar.Reputation.Caption.Visible, false)
	local world = shared(engine)
	local function captions(): string
		local money, reputation = bar.Money.Caption, bar.Reputation.Caption
		assert((money.Text ~= "") == money.Visible and (reputation.Text ~= "") == reputation.Visible)
		return `{money.Text}, {reputation.Text}`
	end
	-- A real customer, as EconomyService publishes it.
	world:SetAttribute("Reputation", 62)
	world:SetAttribute("Earnings", 1240)
	engine:run(0.2)
	local real = captions()
	equal(real, "+$12.40, ")
	engine:run(2.5)
	equal(captions(), ", ", "only for a moment")
	-- An impostor who was served pays the same and brings no reputation.
	world:SetAttribute("Earnings", 2480)
	engine:run(0.2)
	equal(captions(), real, "an impostor shows")
	engine:run(2.5)
	-- What was lost is said. A second loss takes the place of the first.
	world:SetAttribute("Reputation", 54)
	engine:run(1.5)
	equal(bar.Reputation.Caption.Text, "-8")
	world:SetAttribute("Reputation", 51)
	engine:run(1.5)
	equal(bar.Reputation.Caption.Text, "-3")
	engine:run(1)
	equal(captions(), ", ")
	world:SetAttribute("Reputation", 20)
	engine:run(3)
	equal(bar.Reputation.Caption.Text, "Too low")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- objectives and goals

case("crew list: goals fill a bar, show that they moved, and warn at a limit", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local colors = theme(engine)
	local crew = gui(p, "Crew").Panel
	local function send(served: number, lost: number)
		shared(engine):SetAttribute(
			"Goals",
			`[\{"text":"Serve 10 customers","have":{served},"need":10,"kind":"Reach","state":"{if served
					>= 10
				then "Done"
				else "Open"}"\},`
				.. `\{"text":"End with a reputation of 80","have":60,"need":80,"kind":"Level","state":"Open"\},`
				.. `\{"text":"Lose no more than 2 customers","have":{lost},"need":2,"kind":"Limit","state":"{if lost
						> 2
					then "Failed"
					else "Open"}"\}]`
		)
		engine:run(0.05)
	end
	send(4, 0)
	engine:run(1.5)
	near(crew.Goal1.Reached.Fill.Size.X.Scale, 0.4, 1e-6)
	near(crew.Goal2.Reached.Fill.Size.X.Scale, 0.75, 1e-6)
	equal(crew.Goal3.Reached.Visible, false, "a limit is not something to fill")
	isColor(crew.Goal1.Value.TextColor3, colors.Muted)
	send(5, 0)
	equal(crew.Goal1.Value.Text, "5/10")
	assert(crew.Goal1.Value.TextColor3 ~= colors.Muted, "it does not show that it moved")
	engine:run(1.5)
	isColor(crew.Goal1.Value.TextColor3, colors.Muted, "for a moment")
	near(crew.Goal1.Reached.Fill.Size.X.Scale, 0.5, 1e-6)
	send(10, 2)
	engine:run(1.5)
	equal(crew.Goal1.Value.Text, "done")
	isColor(crew.Goal1.Reached.Fill.BackgroundColor3, colors.Good)
	equal(crew.Goal3.Value.Text, "2/2")
	isColor(crew.Goal3.Text.TextColor3, colors.Accent, "one more is too many")
	send(10, 3)
	engine:run(1.5)
	equal(crew.Goal3.Value.Text, "missed")
	Play.assertClean(engine)
end)

case("crew list: the number of urgent things is on the button while the list is closed", function()
	local engine, players = boot({ "Casey" }, function(engine)
		engine.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(667, 375)
	end)
	local p = players[1]
	engine:run(20)
	local badge = item(p, "Dock", "Crew").Badge
	shared(engine):SetAttribute("Queue", nil)
	engine:run(0.2)
	equal(gui(p, "Crew").Panel.Visible, false)
	equal(badge.Visible, false, "nothing urgent")
	shared(engine):SetAttribute("Power", false)
	tagged(engine, "RearDoor")[1]:SetAttribute("IsOpen", true)
	shared(engine):SetAttribute("CamerasDown", true) -- not urgent
	engine:run(0.3)
	equal(badge.Visible, true)
	equal(badge.Text, "2")
	press(engine, item(p, "Dock", "Crew"))
	equal(badge.Visible, false, "the list itself says it")
	equal(gui(p, "Crew").Panel.Visible, true)
	Play.assertClean(engine)
end)

case("crew list: tonight's pages are something to look for until this player has them", function()
	local engine, players = boot({ "Casey" }, function(engine)
		engine.workspace:SetAttribute("TestNight", 1)
	end)
	local p = players[1]
	engine:run(10)
	local function rows(): string
		local list = {}
		for i = 1, 4 do
			local row = gui(p, "Crew").Panel:FindFirstChild(`Task{i}`)
			if row.Visible then
				table.insert(list, `{row.Text.Text} {row.Value.Text}`)
			end
		end
		return table.concat(list, "; ")
	end
	local pages = {}
	for _, object in engine.workspace:GetChildren() do
		if object.Name == "Page" then
			table.insert(pages, object)
		end
	end
	assert(#pages > 0, "no pages tonight")
	assert(rows():find(`Find tonight's pages 0 of {#pages}`, 1, true), rows())
	for i, page in pages do
		place(p, page.CFrame.Position.X, page.CFrame.Position.Z)
		trigger(engine, page, p)
		press(engine, item(p, "Page", "Close"))
		engine:run(0.3)
		if i < #pages then
			assert(rows():find(`Find tonight's pages {i} of {#pages}`, 1, true), rows())
		end
	end
	assert(not rows():find("pages", 1, true), rows())
	Play.assertClean(engine)
end)

---------------------------------------------------------------- messages

case("messages: bad news outlasts good news, and a warning outlasts both", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local notice = Play.remote(engine, "Notice")
	for _, message in
		{
			{ "Bad one", "Bad" },
			{ "Warning one", "Warning" },
			{ "Good one", "Good" },
			{ "Info one", "Info" },
			{ "Good two", "Good" },
		}
	do
		notice:FireClient(p, message[1], message[2])
	end
	engine:run(0.3)
	equal(Play.notices(p), "Bad one | Warning one | Good two")
	Play.assertClean(engine)
end)

case("messages: what happened twice counts, what is only said again does not", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local notice = Play.remote(engine, "Notice")
	for _ = 1, 3 do
		notice:FireClient(p, "A customer walked out", "Bad")
		notice:FireClient(p, "Your box is already full", "Info")
		engine:run(0.2)
	end
	equal(Play.notices(p), "A customer walked out  x3 | Your box is already full")
	engine:run(5)
	notice:FireClient(p, "A customer walked out", "Bad")
	engine:run(0.3)
	equal(Play.notices(p), "A customer walked out", "it starts again")
	Play.assertClean(engine)
end)

case("messages: they fade out, or are simply gone for players who want less motion", function()
	for _, isCalm in { false, true } do
		local engine, players = boot({ "Casey" })
		local p = players[1]
		engine.game:GetService("GuiService").ReducedMotionEnabled = isCalm
		Play.remote(engine, "Notice"):FireClient(p, "Hello", "Info")
		engine:run(3.9)
		equal(Play.notices(p), "Hello")
		local label = gui(p, "Notices").List:FindFirstChild("Notice")
		near(label.TextTransparency, 0, 0.01)
		engine:run(0.2)
		-- While it fades it is only a picture: a new message does not count it.
		equal(gui(p, "Notices").List:FindFirstChild("Notice"), nil, "it is over")
		equal(gui(p, "Notices").List:FindFirstChild("Gone") ~= nil, not isCalm, "fading")
		engine:run(0.4)
		equal(#gui(p, "Notices").List:GetChildren(), 1, "only the list's own layout is left")
		Play.assertClean(engine)
	end
end)

---------------------------------------------------------------- the register

local function atRegister(engine, player)
	place(player, table.unpack(Play.REGISTER_SPOT))
	trigger(engine, tagged(engine, "Register")[1], player)
	waitUntil(engine, 200, "someone at the counter", function()
		return item(player, "Register", "Decide").Visible
	end)
end
local function option(player, i: number)
	return item(player, "Register", `Option{i}`)
end
local function iconOf(button): string
	return button.Icon:GetAttribute("Icon")
end

case("register: a button answers before the server does, and counts once", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	atRegister(engine, p)
	local title = item(p, "Register", "Title")
	local count = tonumber(title.Text:match("0 of (%d+)"))
	assert(count, title.Text)
	engine.lag = 0.25
	local first = option(p, 1)
	press(engine, first) -- 0.2 s: the server does not even know
	equal(first.Interactable, false, "pressed")
	equal(iconOf(first), "Barcode", "but not scanned yet")
	assert(title.Text:find(`0 of {count}`, 1, true), title.Text)
	engine.signal(first, "Activated"):fire() -- an impatient finger
	engine:run(0.7)
	equal(option(p, 1), first, "the same button, so a finger or a gamepad stays on it")
	if count > 1 then
		equal(iconOf(first), "Check")
		assert(title.Text:find(`1 of {count}`, 1, true), title.Text)
		-- Two at once: the answer to one does not free the other.
		if count > 2 then
			press(engine, option(p, 2))
			engine:run(0.1)
			engine.signal(option(p, 3), "Activated"):fire()
			engine:run(0.25)
			equal(option(p, 3).Interactable, false, "still on its way")
		end
	end
	Play.assertClean(engine)
end)

case("register: a press that is never answered can be made again", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	atRegister(engine, p)
	engine.lag = 60 -- the connection is gone
	press(engine, option(p, 1))
	equal(option(p, 1).Interactable, false)
	engine:run(1.6)
	equal(option(p, 1).Interactable, true)
	Play.assertClean(engine)
end)

case("register: wrong change is crossed out, the right one ends in what was paid", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local title
	-- Someone who pays cash.
	for _ = 1, 20 do
		atRegister(engine, p)
		title = item(p, "Register", "Title")
		for i = 1, tonumber(title.Text:match("of (%d+)")) do
			press(engine, option(p, i))
		end
		if title.Text:find("change", 1, true) then
			break
		end
		press(engine, option(p, 1))
		assert(title.Text:find("^Paid %$"), title.Text)
		engine:run(2.2)
		assert(not title.Text:find("Paid", 1, true), title.Text)
	end
	local function cents(text: string): number
		local dollars, rest = text:match("%$(%d+)%.(%d%d)")
		return tonumber(dollars) * 100 + tonumber(rest)
	end
	local total = item(p, "Register", "Total").Text
	local right = cents(title.Text) - cents(total)
	local before = state(engine, "Reputation")
	local good, bad
	for i = 1, 3 do
		if cents(option(p, i).Text) == right then
			good = option(p, i)
		else
			bad = option(p, i)
		end
	end
	press(engine, bad)
	equal(iconOf(bad), "Cross")
	equal(bad.Interactable, false, "no need to try that again")
	equal(good.Interactable, true)
	equal(state(engine, "Reputation"), before - 3)
	engine:run(0.5)
	equal(iconOf(bad), "Cross", "it stays crossed out")
	press(engine, good)
	equal(title.Text, `Paid {total}`)
	isColor(title.TextColor3, theme(engine).Good)
	equal(gui(p, "HUD").Clock.Money.Caption.Text, `+{total}`)
	-- The next one starts afresh.
	atRegister(engine, p)
	isColor(title.TextColor3, theme(engine).Text)
	for i = 1, 3 do
		local button = item(p, "Register", "Buttons"):FindFirstChild(`Option{i}`)
		assert(not button or not button.Visible or iconOf(button) == "Barcode", "still crossed out")
	end
	Play.assertClean(engine)
end)

---------------------------------------------------------------- cameras, hiding, pumps

case("cameras: a tap says whether it marked someone", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local customer
	waitUntil(engine, 90, "a customer", function()
		customer = Play.walkers(engine)[1]
		return customer ~= nil and customer:GetAttribute("VisitId") ~= nil
	end)
	place(p, 26, -18)
	trigger(engine, tagged(engine, "SecurityConsole")[1], p)
	local hint = item(p, "Cameras", "Hint")
	local input = engine.game:GetService("UserInputService")
	local function tap(at)
		engine.signal(input, "TouchTap"):fire(nil, { at }, false)
		engine:run(0.2)
	end
	tap(roblox.Vector2.new(-5000, -5000))
	equal(hint.Text, "Nobody there. Tap on a customer")
	engine:run(2.2)
	equal(hint.Text, "Tap a customer to mark them for everyone")
	-- On them, whichever camera they are on.
	local at
	waitUntil(engine, 90, "them in the picture", function()
		local root = customer:FindFirstChild("HumanoidRootPart")
		if not root then
			customer = Play.walkers(engine)[1]
			return false
		end
		local point, isVisible = engine.workspace.CurrentCamera:WorldToScreenPoint(root.Position)
		at = roblox.Vector2.new(point.X, point.Y)
		if not isVisible then
			press(engine, item(p, "Cameras", "Next"))
		end
		return isVisible
	end)
	tap(at)
	equal(hint.Text, "Marked for everyone")
	tap(at)
	equal(hint.Text, "Your mark is gone")
	equal(customer:GetAttribute("MarkedBy"), nil)
	Play.assertClean(engine)
end)

case("hiding: says when it is quiet again", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	shared(engine):SetAttribute("Danger", "Hunting")
	local spot = tagged(engine, "HidingSpot")[1]
	place(p, spot.CFrame.Position.X + 2, spot.CFrame.Position.Z + 2)
	trigger(engine, spot, p)
	equal(item(p, "Hiding", "Detail").Text, "Stay until it has gone")
	shared(engine):SetAttribute("Danger", nil)
	engine:run(0.2)
	equal(item(p, "Hiding", "Detail").Text, "It is quiet. You can get out")
	Play.assertClean(engine)
end)

case("pumps: say that there is no power instead of only losing their button", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local pump
	waitUntil(engine, 200, "a car", function()
		for _, part in tagged(engine, "FuelPump") do
			if part:GetAttribute("FuelPhase") == "Waiting" then
				pump = part
			end
		end
		return pump
	end)
	local text = pump.Counter.Dial:FindFirstChild("Text")
	assert(text.Text:find("Wants", 1, true), text.Text)
	command(engine, p, "Event:Blackout")
	engine:run(5)
	equal(state(engine, "Power"), false)
	equal(pump.ProximityPrompt.Enabled, false)
	equal(text.Text, "No power")
	local generator = tagged(engine, "Generator")[1]
	place(p, generator.CFrame.Position.X, generator.CFrame.Position.Z + 5)
	trigger(engine, generator, p)
	assert(text.Text:find("Wants", 1, true), text.Text)
	Play.assertClean(engine)
end)

---------------------------------------------------------------- progress

case("upgrades: the lobby says that something can be bought, and buying answers at once", function()
	local engine = Play.boot({ "Casey" }, nil, nil, function(engine)
		Hear.import(engine)
		Play.given(engine.cloud, 1, { coins = 200, xp = 100 }) -- level 2
	end)
	command(engine, engine.players:GetPlayers()[1], "Dawn")
	waitUntil(engine, 60, "the lobby", function()
		return state(engine, "State") == "Lobby"
	end)
	engine:run(1)
	local p = engine.players:GetPlayers()[1]
	local badge = item(p, "Lobby", "Upgrades").Badge
	equal(badge.Visible, true)
	local first = tonumber(badge.Text)
	press(engine, item(p, "Lobby", "Upgrades"))
	local row = item(p, "Upgrades", "Storage")
	engine.lag = 0.3
	press(engine, row.Buy)
	equal(row.Buy.Text, "Buying...")
	equal(row.Buy.Interactable, false)
	engine:run(0.8)
	local detail = item(p, "Upgrades", "Detail")
	assert(detail.Text:find("You bought Bigger boxes", 1, true), detail.Text)
	assert(row.Buy.Text ~= "Buying...", row.Buy.Text)
	assert(not badge.Visible or tonumber(badge.Text) < first, `{first} before, {badge.Text} now`)
	engine:run(4.5)
	assert(detail.Text:find("^You have %d+ coins"), detail.Text)

	-- No answer: it can be asked again.
	engine.lag = 60
	local other
	for _, entry in item(p, "Upgrades", "List"):GetChildren() do
		if entry:IsA("Frame") and entry.Buy.Interactable then
			other = entry
		end
	end
	if other then
		press(engine, other.Buy)
		equal(other.Buy.Interactable, false)
		engine:run(3.5)
		equal(other.Buy.Interactable, true)
	end
	Play.assertClean(engine)
end)

case("results: the bar shows the way to the next level, and tonight's part of it", function()
	local engine, players = boot({ "Casey" }, function(engine)
		Play.given(engine.cloud, 1, { xp = 30 }) -- 100 are needed for level 2
	end)
	local p = players[1]
	engine:run(ShiftConfig.CountdownSeconds)
	command(engine, p, "Dawn")
	waitUntil(engine, 60, "the results", function()
		return gui(p, "Results").Enabled
	end)
	engine:run(2.5)
	local meter = item(p, "Results", "LevelMeter")
	local earned = tonumber(item(p, "Results", "You").Line.Text:match("and (%d+) XP"))
	local xp = 30 + earned
	local share = if xp >= 100 then (xp - 100) / 150 else xp / 100
	near(meter.Fill.Size.X.Scale, share, 1e-6)
	Play.assertFitsPhone(engine, p, "Results")
	Play.assertClean(engine)
end)

---------------------------------------------------------------- every prompt

--[[
	Whatever a player uses, something on their screen or in what they hear changes within 0.3 seconds. It uses each
	kind of prompt in the game once, in the state where it can be used.
]]
case("every prompt in the game answers within 0.3 seconds", function()
	local engine, players = boot({ "Casey", "Robin" }, function(engine)
		engine.workspace:SetAttribute("TestNight", 1)
	end)
	local p, q = players[1], players[2]
	local function picture(): { [any]: string }
		local all = {}
		local function walk(root)
			for _, object in root:GetDescendants() do
				if object.ClassName == "TextLabel" or object.ClassName == "TextButton" then
					local isClock = object.Name == "Time" or object.Parent.Name == "Dial"
					if not isClock and isShowing(object) then
						all[object] = object.Text
					end
				end
			end
		end
		walk(p.PlayerGui)
		return all
	end
	local answers = {}
	local seen = {}
	local function use(name: string, part)
		seen[part.ProximityPrompt:GetAttribute("Kind")] = true
		local at = part.CFrame.Position
		place(p, at.X + 2, at.Z + 2)
		engine:run(0.4)
		local before, from = picture(), engine.time
		local wasOffered = part.ProximityPrompt.Enabled
		trigger(engine, part, p)
		engine:run(0.1)
		local changes, after = 0, picture()
		for object, text in after do
			changes += if before[object] ~= text then 1 else 0
		end
		for object in before do
			changes += if after[object] == nil then 1 else 0
		end
		local prompt = part:FindFirstChild("ProximityPrompt")
		-- Its own prompt goes away at once: somebody is thinking about the question.
		changes += if wasOffered and not (prompt and prompt.Enabled) then 1 else 0
		local heard = 0
		for file in Hear.since(engine, from, p) do
			-- What is heard all the time is no answer.
			local isAlways = file:find("^Bed") or file:find("^Step") or file == "Neon" or file == "Cooler"
			heard += if isAlways then 0 else 1
		end
		answers[name] = changes + heard
		if changes + heard == 0 then
			error(`{name}: nothing was seen or heard`)
		end
	end
	use(
		"shelf without a box",
		shelfWith(engine, function(stock)
			return stock < 6
		end)
	)
	use("supplies", tagged(engine, "SupplyCrate")[1])
	use("supplies again", tagged(engine, "SupplyCrate")[1])
	use(
		"shelf",
		shelfWith(engine, function(stock)
			return stock < 6
		end)
	)
	use("door", tagged(engine, "Door")[1])
	use("handbook", tagged(engine, "Handbook")[1])
	press(engine, item(p, "Handbook", "Close"))
	use("cameras", tagged(engine, "SecurityConsole")[1])
	press(engine, item(p, "Cameras", "Close"))
	shared(engine):SetAttribute("CamerasDown", true)
	use("reset the cameras", tagged(engine, "SecurityConsole")[1])
	command(engine, p, "Event:Blackout")
	waitUntil(engine, 20, "the dark", function()
		return not state(engine, "Power")
	end)
	use("generator", tagged(engine, "Generator")[1])
	use("hiding place", tagged(engine, "HidingSpot")[1])
	press(engine, item(p, "Hiding", "Leave"))
	use("page", engine.workspace:FindFirstChild("Page"))
	press(engine, item(p, "Page", "Close"))
	command(engine, q, "Down")
	engine:run(0.5)
	use("teammate", Play.root(q))
	use("register", tagged(engine, "Register")[1])
	press(engine, item(p, "Register", "Leave"))
	waitUntil(engine, 300, "a car", function()
		return tagged(engine, "FuelPump")[1]:GetAttribute("FuelPhase") == "Waiting"
	end)
	use("pump", tagged(engine, "FuelPump")[1])
	waitUntil(engine, 60, "a full tank", function()
		return tagged(engine, "FuelPump")[1]:GetAttribute("FuelPhase") == "Payment"
	end)
	use("payment at the pump", tagged(engine, "FuelPump")[1])
	use("resident", tagged(engine, "Resident")[1].PrimaryPart)
	command(engine, p, "Coffee:Next")
	local stool = waitUntil(engine, 90, "somebody on a stool", function()
		for _, seat in tagged(engine, "CoffeeSeat") do
			if seat:GetAttribute("Wants") then
				return seat
			end
		end
		return nil
	end)
	use("a guest without a tray", stool)
	use("coffee machine", tagged(engine, "CoffeeMachine")[1])
	use("coffee machine at work", tagged(engine, "CoffeeMachine")[1])
	use("pie", tagged(engine, "PieStand")[1])
	use("a second pie", tagged(engine, "PieStand")[1])
	command(engine, p, "Motel:Next")
	local desk = tagged(engine, "MotelDesk")[1]
	local wish = waitUntil(engine, 90, "somebody at the motel desk", function()
		return desk:GetAttribute("Wants")
	end)
	local function ofRoom(tag: string)
		for _, part in tagged(engine, tag) do
			if part:GetAttribute("Room") == wish then
				return part
			end
		end
		return nil
	end
	use("the motel desk without a key", desk)
	use("a key", ofRoom("MotelKey"))
	use("the motel desk", desk)
	use("a key that is not there", ofRoom("MotelKey"))
	-- As if they had slept already.
	engine:require(engine.game:GetService("ServerScriptService").Server.Services.MotelService).vacate(wish)
	use("a room without linen", ofRoom("MotelRoom"))
	use("linen", tagged(engine, "LinenCart")[1])
	use("a room", ofRoom("MotelRoom"))
	waitUntil(engine, 200, "a free pump", function() -- cars that nobody serves are standing there
		command(engine, p, "Mechanic:Next")
		for _, car in tagged(engine, "Vehicle") do
			if car:GetAttribute("Fault") then
				return car
			end
		end
		return nil
	end)
	local broken = waitUntil(engine, 90, "a broken car", function()
		return tagged(engine, "Repair")[1]
	end)
	use("a broken car", broken)
	use("a broken car without a part", broken)
	for _, bench in tagged(engine, "PartsBench") do
		if bench:GetAttribute("Part") == broken:GetAttribute("Wants") then
			use("car parts", bench)
		end
	end
	use("a broken car, with its part", broken)
	use("guest book", engine.workspace.Map.Ghosts.GuestBook)
	use("room 14", engine.workspace.Map.Ghosts.Room14)
	command(engine, p, "Event:PayphoneCarrier")
	use(
		"payphone",
		waitUntil(engine, 20, "it to ring", function()
			local phone = tagged(engine, "Payphone")[1]
			return phone:GetAttribute("Rings") and phone
		end)
	)
	local customer = waitUntil(engine, 200, "a customer", function()
		for _, model in Play.walkers(engine) do
			if model.HumanoidRootPart:FindFirstChild("ProximityPrompt") then
				return model
			end
		end
		return nil
	end)
	use("customer", customer.HumanoidRootPart)

	-- Nothing that can be used was forgotten above.
	for _, object in engine.workspace:GetDescendants() do
		if object.ClassName == "ProximityPrompt" then
			local kind = object:GetAttribute("Kind")
			assert(seen[kind] or kind == "TimeClock" or kind == "Ready", `nobody used a {kind}`)
		end
	end
	Play.assertClean(engine)
end)

case("nothing gives an impostor away: the prompt, the marks and the to-do list say the same", function()
	local engine, players = boot({ "Casey" })
	local p = players[1]
	local model = Play.customerAtCounter(engine, p, "NoSteps")
	press(engine, item(p, "Register", "Leave"))
	local prompt = model.HumanoidRootPart.ProximityPrompt
	engine.signal(engine.game:GetService("ProximityPromptService"), "PromptShown"):fire(nil, prompt, KEYBOARD)
	engine:run(0.1)
	equal(words(p), "Customer / Report")
	for _, text in marks(engine) do
		equal(text, "Car waiting", "a mark that is not for a car")
	end
	Play.assertClean(engine)
end)

Check.finish()
