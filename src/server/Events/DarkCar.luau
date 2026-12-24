-- A car with its lights off waits at a pump. Fuelling it is a mistake; ignored, it leaves.
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Threat = require(Server.Threat)
local Customer = require(Server.Customers.Customer)
local Vehicle = require(Server.Customers.Vehicle)
local FuelService = require(Server.Services.FuelService)

local GALLONS = 13
local WAITS = 35

local DarkCar = {}

function DarkCar.canRun(): boolean
	return FuelService.freePumps() > 0
end

function DarkCar.run(cleanup)
	local driver = Customer.new("DarkCar", { Patience = WAITS, Lines = {} })
	cleanup:add(function()
		driver.cleanup:clean()
	end)
	local pumpId = FuelService.reserve(driver)
	if not pumpId then
		return -- someone drove up during the warning
	end
	driver.cleanup:add(function()
		FuelService.release(driver)
	end)
	local vehicle = Vehicle.new(pumpId, true)
	driver:useBody(vehicle.model)
	vehicle:drive("Arriving")

	local job = FuelService.request(driver, GALLONS)
	driver:speak("...")
	local wasFueled = driver:waitFor(function()
		return job.phase ~= "Waiting"
	end)
	FuelService.cancel(driver)
	if wasFueled then
		Threat.add("FueledDarkCar")
		driver:speak("Thank you. We will remember.")
		Notify.everyone("Nobody was in that car", "Bad")
		task.wait(2)
	else
		Notify.everyone("The dark car is leaving", "Good")
	end
	vehicle:drive("Leaving")
end

return DarkCar
