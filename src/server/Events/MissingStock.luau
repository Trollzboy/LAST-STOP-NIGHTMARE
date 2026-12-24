-- Two shelves are suddenly empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local StockService = require(Server.Services.StockService)

local SHELVES = 2
local LASTS = 45 -- at most; it is over sooner if they are refilled

local MissingStock = {}

local function stocked(): { any }
	local products = {}
	for _, product in Products.List do
		if StockService.count(product.Id) > 0 then
			table.insert(products, product)
		end
	end
	return products
end

function MissingStock.canRun(): boolean
	return #stocked() >= SHELVES
end

function MissingStock.run()
	local products, taken = stocked(), {}
	while #taken < SHELVES and #products > 0 do
		local product = table.remove(products, math.random(#products))
		StockService.empty(product.Id)
		table.insert(taken, product)
	end
	local names = {}
	for i, product in taken do
		names[i] = product.Name
	end
	Notify.cue("Crash")
	Notify.everyone(`Gone from the shelves: {table.concat(names, " and ")}`, "Bad")

	local endsAt = os.clock() + LASTS
	while os.clock() < endsAt do
		task.wait(0.5)
		local isRefilled = true
		for _, product in taken do
			isRefilled = isRefilled and StockService.count(product.Id) > 0
		end
		if isRefilled then
			return
		end
	end
end

return MissingStock
