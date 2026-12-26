-- Rolls up to a pump with something broken, waits for somebody who can repair it, pays and drives off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RepairConfig = require(Shared.Config.RepairConfig)
local RepairJob = require(Shared.Logic.RepairJob)
local Server = script.Parent.Parent
local Vehicle = require(Server.Customers.Vehicle)
local Presence = require(Server.Presence)
local Services = Server.Services
local EconomyService = require(Services.EconomyService)
local FuelService = require(Services.FuelService)
local RepairService = require(Services.RepairService)

local THANKS_SECONDS = 1.2

local Breakdown = {}

function Breakdown.run(customer)
	local pumpId = FuelService.reserve(customer)
	if not pumpId then
		return
	end
	customer.cleanup:add(function()
		RepairService.release(customer)
		FuelService.release(customer)
	end)
	local fault = RepairJob.pick(RepairConfig, math.random)
	local vehicle = Vehicle.new(pumpId)
	vehicle:breakDown(fault)
	customer:useBody(vehicle.model)
	vehicle:drive("Arriving")

	local patience = RepairJob.crew(RepairConfig, Presence.activeCount()).Patience
	customer.fullPatience *= patience
	customer.patience = customer.fullPatience
	local job = RepairService.request(customer, vehicle.model, fault)
	customer:say(RepairConfig.Faults[fault].Line)
	local isFixed = customer:waitFor(function()
		return job.state == "Fixed"
	end)
	RepairService.release(customer)

	if isFixed then
		vehicle:repair()
		customer:say("Repaired")
		task.wait(THANKS_SECONDS)
	else
		-- It gets them as far as the road. Dale is out there somewhere.
		customer:say("StillBroken")
		EconomyService.closeVisit(customer, "WalkedOut", 0)
		task.wait(0.4)
	end
	vehicle:startEngine()
	vehicle:drive("Leaving")
end

return Breakdown
