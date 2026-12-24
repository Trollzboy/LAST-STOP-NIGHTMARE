--[[
	The fuel pumps. A player starts the pump, it stops by itself, then a player takes payment.

	Each pump part has the attributes FuelPhase, FuelGallons, FuelStartedAt and FuelDuration,
	which clients use to draw the counter.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local StationConfig = require(Shared.Config.StationConfig)
local FuelJob = require(Shared.Logic.FuelJob)
local Money = require(Shared.Logic.Money)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local PowerService = require(script.Parent.PowerService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.2

local FuelService = {}

type Pump = { id: number, part: BasePart, customer: any, job: any }
local pumps: { Pump } = {}

local function publish(pump: Pump)
	local job, part = pump.job, pump.part
	local phase = job and job.phase
	local isOn = PowerService.isOn() -- without power the pump cannot be started or paid
	part:SetAttribute("FuelPhase", phase)
	part:SetAttribute("FuelGallons", job and job.gallons)
	part:SetAttribute("FuelDuration", job and job.duration)
	part:SetAttribute("FuelStartedAt", job and job.startedAt)
	if phase == "Waiting" then
		InteractionService.update(part, {
			ActionText = "Start pumping",
			ObjectText = `{job.gallons} gallons`,
			Enabled = isOn,
		})
	elseif phase == "Payment" then
		InteractionService.update(part, {
			ActionText = "Take payment",
			ObjectText = Money.format(job.price),
			Enabled = isOn,
		})
	else
		InteractionService.update(part, { Enabled = false })
	end
end

local function onPump(player: Player, part: BasePart)
	for _, pump in pumps do
		if pump.part == part and pump.job then
			if not pump.job:start(workspace:GetServerTimeNow()) then
				local price = pump.job:collect()
				if price then
					EconomyService.closeVisit(pump.customer, "Refueled", price, player)
				end
			end
			publish(pump)
		end
	end
end

function FuelService.freePumps(): number
	local free = 0
	for _, pump in pumps do
		if not pump.customer then
			free += 1
		end
	end
	return free
end

-- Holds a free pump for a customer. Returns its id, or nil if both are taken.
function FuelService.reserve(customer: any): number?
	for _, pump in pumps do
		if not pump.customer then
			pump.customer = customer
			return pump.id
		end
	end
	return nil
end

function FuelService.release(customer: any)
	for _, pump in pumps do
		if pump.customer == customer then
			pump.customer = nil
			pump.job = nil
			publish(pump)
		end
	end
end

-- The car has stopped and the driver has asked for fuel.
function FuelService.request(customer: any, gallons: number)
	for _, pump in pumps do
		if pump.customer == customer then
			pump.job =
				FuelJob.new(gallons, StationConfig.FuelGallonsPerSecond, StationConfig.FuelPricePerGallon)
			publish(pump)
			return pump.job
		end
	end
	error("Customer has not reserved a pump")
end

-- The customer gave up: stop offering the prompt, but keep the pump until the car has gone.
function FuelService.cancel(customer: any)
	for _, pump in pumps do
		if pump.customer == customer then
			pump.job = nil
			publish(pump)
		end
	end
end

function FuelService.start()
	InteractionService.register("FuelPump", { states = { Shift = true }, action = onPump })
	for _, part in CollectionService:GetTagged(MapTags.FuelPump) do
		InteractionService.attach(part, { Kind = "FuelPump", HoldSeconds = 0.4, Range = 9, Enabled = false })
		table.insert(pumps, { id = part:GetAttribute("PumpId"), part = part, customer = nil, job = nil })
	end
	table.sort(pumps, function(a, b)
		return a.id < b.id
	end)
	PowerService.onChanged(function()
		for _, pump in pumps do
			publish(pump)
		end
	end)

	ShiftService.onShift(function(cleanup)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				for _, pump in pumps do
					if pump.job and pump.job:update(workspace:GetServerTimeNow()) then
						publish(pump)
					end
				end
			end
		end))
	end)
end

return FuelService
