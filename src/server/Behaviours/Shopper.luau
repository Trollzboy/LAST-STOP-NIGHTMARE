-- Walks in, picks items off the shelves, queues, pays and leaves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Routes = require(script.Parent.Parent.Customers.Routes)
local Services = script.Parent.Parent.Services
local EconomyService = require(Services.EconomyService)
local RegisterService = require(Services.RegisterService)
local StockService = require(Services.StockService)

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
	for _, product in list do
		local display = StockService.display(product.Id)
		local spot = Routes.browsingSpot(display, Routes.position("Entrance").Y)
		customer:travel(Routes.nearest(spot))
		customer:walkTo(spot)
		customer:face(display.Position)
		task.wait(1 + math.random())
		if StockService.take(product.Id) then
			table.insert(basket, product)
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
	customer.cleanup:add(function()
		RegisterService.leave(customer)
	end)

	-- Shuffle forward until at the front. Walking up does not use patience.
	local function moveUp(): boolean
		local place, position = RegisterService.place(customer)
		customer:walkTo(place)
		return position == 1 and RegisterService.place(customer) == place
	end
	if not customer:waitFor(moveUp) then
		return false
	end

	local items = {}
	for _, product in basket do
		table.insert(items, { id = product.Id, name = product.Name, price = product.Price })
	end
	local method = if math.random() < customer.archetype.CardChance then "Card" else "Cash"
	local checkout = RegisterService.present(customer, items, method)
	customer:say("Greeting")
	return customer:waitFor(function()
		return checkout.phase == "Done"
	end, function()
		return RegisterService.isBeingServed(customer)
	end)
end

function Shopper.run(customer)
	local home = Routes.randomSpawn()
	customer:appear(home)
	customer:travel("Entrance")

	local basket = browse(customer, shoppingList(customer.archetype.Items))
	if #basket > 0 then
		if buy(customer, basket) then
			customer:say("Thanks")
		else
			customer:say("WalkOut")
			local ids = {}
			for _, product in basket do
				table.insert(ids, product.Id)
			end
			StockService.putBack(ids)
			EconomyService.closeVisit(customer, "WalkedOut", 0)
		end
		RegisterService.leave(customer)
	end
	customer:travel(home)
end

return Shopper
