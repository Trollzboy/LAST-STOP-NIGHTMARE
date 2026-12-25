-- Drives up to a pump, asks for fuel, pays and drives off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StationConfig = require(ReplicatedStorage.Shared.Config.StationConfig)
local Vehicle = require(script.Parent.Parent.Customers.Vehicle)
local Services = script.Parent.Parent.Services
local EconomyService = require(Services.EconomyService)
local FuelService = require(Services.FuelService)

local Driver = {}

function Driver.run(customer)
	local pumpId = FuelService.reserve(customer)
	if not pumpId then
		return
	end
	customer.cleanup:add(function()
		FuelService.release(customer)
	end)
	local vehicle = Vehicle.new(pumpId)
	customer:useBody(vehicle.model)
	vehicle:drive("Arriving")

	local gallons = math.random(StationConfig.FuelMinGallons, StationConfig.FuelMaxGallons)
	local job = FuelService.request(customer, gallons)
	customer:say("Greeting", { gallons = gallons })
	local served = customer:waitFor(function()
		return job.phase == "Done"
	end, function()
		return job.phase == "Fueling"
	end)

	if served then
		customer:say("Thanks")
	else
		customer:say("WalkOut")
		EconomyService.closeVisit(customer, "WalkedOut", 0)
	end
	FuelService.cancel(customer)
	task.wait(0.4)
	vehicle:startEngine()
	vehicle:drive("Leaving")
end

return Driver
