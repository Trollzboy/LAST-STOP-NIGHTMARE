--[[
	Walks in, picks items off the shelves, queues, pays and leaves. This is where tells and habits show.
	See AnomalyConfig. WrongOnCamera shows only to someone watching the cameras (CCTVService).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnomalyConfig = require(ReplicatedStorage.Shared.Config.AnomalyConfig)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Routes = require(script.Parent.Parent.Customers.Routes)
local Services = script.Parent.Parent.Services
local AnomalyService = require(Services.AnomalyService)
local EconomyService = require(Services.EconomyService)
local RegisterService = require(Services.RegisterService)
local ReportService = require(Services.ReportService)
local ResidentService = require(Services.ResidentService)
local StockService = require(Services.StockService)

local TELL_SECONDS = 8 -- how often something said is repeated, so nobody misses it
local HABIT_SECONDS = 13
local STORY_SECONDS = 4.5 -- for each thing a guest says at the counter
local ITEM_HEIGHT = 2.6 -- studs above the floor marks, where a hand reaches
local TURN_SECONDS = 0.5
local REACH_SECONDS = 0.35 -- from starting to reach until the hand is there

local Shopper = {}

local function shoppingList(range: { number })
	local pool = table.clone(Products.List)
	local list = {}
	for _ = 1, math.random(range[1], range[2]) do
		table.insert(list, table.remove(pool, math.random(#pool)))
	end
	return list
end

local function browse(customer, list): { any }
	local basket = {}
	customer.visit:add(function()
		customer:busy(nil)
		if not customer.hasPaid then
			local ids = {}
			for _, product in basket do
				table.insert(ids, product.Id)
			end
			StockService.putBack(ids)
			customer:carry({})
		end
	end)
	local habit = customer.habit
	for i, product in list do
		local display = StockService.display(product.Id)
		local spot = Routes.browsingSpot(display, Routes.position("Entrance").Y)
		customer:travel(Routes.nearest(spot))
		customer:walkTo(spot)
		customer:face(display.Position)
		-- About chest height, right in front.
		local item = Vector3.new(display.Position.X, spot.Y + ITEM_HEIGHT, spot.Z)
		customer:busy("Browse", item)
		task.wait(1 - REACH_SECONDS + math.random())
		if habit and (i == 1 or habit.ExtraBrowseSeconds) then
			customer:speak(habit.Lines[math.random(#habit.Lines)])
			local extra = habit.ExtraBrowseSeconds
			task.wait(if extra then extra[1] + math.random() * (extra[2] - extra[1]) else 1)
		end
		customer:busy(nil)
		local isThere = StockService.count(product.Id) > 0
		customer:act(if isThere then "Reach" else "Shrug", item)
		task.wait(REACH_SECONDS)
		if StockService.take(product.Id) then
			table.insert(basket, product)
			customer:carry(basket)
		else
			customer:say("SoldOut", { product = product.Name })
			EconomyService.note("SoldOut", `Sold out of {product.Name}`)
			task.wait(1.5)
		end
	end
	return basket
end

-- Queues and pays. Returns whether they were served.
local function buy(customer, basket): boolean
	RegisterService.joinQueue(customer)
	customer.visit:add(function()
		RegisterService.leave(customer)
	end)

	-- Shuffle forward until at the front. Walking up does not use patience.
	local standingAt = nil
	local function moveUp(): boolean
		local place, position = RegisterService.place(customer)
		customer:walkTo(place)
		if standingAt ~= place then
			standingAt = place
			local register = RegisterService.position()
			customer:face(if customer.tell == "FacesAway" then place * 2 - register else register)
		end
		return position == 1 and RegisterService.place(customer) == place
	end
	local habit = customer.habit
	local mutter = habit and customer:chatter(habit.Lines, HABIT_SECONDS)
	if not customer:waitFor(moveUp, nil, mutter) then
		return false
	end

	-- A guest says what they came to say first, so that nobody serves them before hearing it.
	local story = customer.story
	task.wait(customer.delay)
	for i, line in story or {} do
		customer:speak(line)
		if i < #story then
			task.wait(STORY_SECONDS)
		end
	end

	local items = {}
	for _, product in basket do
		table.insert(items, { id = product.Id, name = product.Name, price = product.Price })
	end
	local method = if math.random() < customer.archetype.CardChance then "Card" else "Cash"
	local checkout = RegisterService.present(customer, items, method)
	local counter = RegisterService.counter(customer:position())
	customer:act("Put", counter)
	customer:carry(basket, counter)
	local talk = mutter
	if customer.tell == "KnowsName" then
		talk = customer:chatter(AnomalyConfig.KnowingLines, TELL_SECONDS, RegisterService.staffName)
		talk()
	elseif not story then
		customer:say("Greeting")
	end
	return customer:waitFor(function()
		return checkout.phase == "Done"
	end, function()
		return RegisterService.isBeingServed(customer)
	end, talk)
end

-- Comes from the road. Returns how they get away again.
local function comeFromRoad(customer): () -> ()
	local home = Routes.randomSpawn()
	customer:appear(home)
	ReportService.offer(customer)
	customer:travel("Entrance")
	return function()
		customer:travel(home)
	end
end

--[[
	A regular gets up and comes from their own place, and goes back there. Nobody can refuse them on the way: what
	is between their place and the paths of the map only they know.
]]
local function comeFromPlace(customer, person, place: CFrame, home: Vector3): () -> ()
	customer:appear(place)
	customer:follow(person.Way)
	-- Not simply to the nearest path: that can be on the other side of a wall.
	customer:walkTo(Routes.position(person.Joins))
	ReportService.offer(customer, person.Called)
	return function()
		customer:travel(person.Joins)
		customer:follow(person.Way, true)
		customer:walkTo(home)
		-- Whoever sits turns to the stool first.
		customer:face(ResidentService.placeOf(customer.archetypeName))
		task.wait(TURN_SECONDS)
		ResidentService.comeBack(customer.archetypeName, customer:position())
	end
end

function Shopper.run(customer)
	local archetype = customer.archetype
	customer.story, customer.delay = archetype.Story, 0
	local list, goHome
	if archetype.IsRegular then
		local person, number = ResidentService.errand(customer.archetypeName)
		local errand = person.Errands[number]
		customer.story, customer.delay = errand.Say, person.Delay or 0
		list = {}
		for i, id in errand.Wants do
			list[i] = Products.ById[id]
		end
		local place, home = ResidentService.sendOut(customer.archetypeName)
		goHome = if place and home
			then comeFromPlace(customer, person, place, home)
			else comeFromRoad(customer)
		customer.model:SetAttribute("Errand", number)
	else
		list = shoppingList(archetype.Items)
		goHome = comeFromRoad(customer)
	end

	local basket = browse(customer, list)
	if #basket > 0 then
		if buy(customer, basket) then
			customer.hasPaid = true
			customer:carry(basket)
			customer:say("Thanks")
		else
			customer:say("WalkOut")
			AnomalyService.decide(customer, "Ignore", nil, 0)
		end
	end
	customer.visit:clean()
	goHome()
end

-- Refused or reported by a player. A person complains; anything else just stares, then leaves. A regular leaves too,
-- by the road, and is not seen again that night. `getOut` brings them to the paths of the map first, if they are not.
function Shopper.dismissed(customer, player: Player, getOut: (() -> ())?)
	customer:halt()
	customer.model:SetAttribute("Patience", nil)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and customer.tell ~= "FacesAway" then
		customer:face(root.Position)
	end
	if customer.tell then
		customer:speak("...")
		task.wait(2)
	else
		customer:say("Refused")
		customer:act("Shrug")
		task.wait(1)
	end
	if getOut then
		getOut()
	end
	customer:travel(Routes.randomSpawn())
end

return Shopper
