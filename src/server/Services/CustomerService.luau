-- Brings customers to the station and runs their behaviours.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Archetypes = require(Shared.Config.Customers)
local StationConfig = require(Shared.Config.StationConfig)
local ArrivalSchedule = require(Shared.Logic.ArrivalSchedule)
local Server = script.Parent.Parent
local Customer = require(Server.Customers.Customer)
local Rig = require(Server.Customers.Rig)
local Routes = require(Server.Customers.Routes)
local FuelService = require(script.Parent.FuelService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.5

local CustomerService = {}

local behaviours = {}
local live: { [any]: { behaviour: string, thread: thread? } } = {}

-- Picks an archetype for a behaviour, by weight. nil if none has a body yet.
local function chooseArchetype(behaviour: string): string?
	local choices, total = {}, 0
	for name, archetype in Archetypes do
		if archetype.Behaviour == behaviour and (not archetype.Look or Rig.isReady(name)) then
			table.insert(choices, name)
			total += archetype.Weight
		end
	end
	local roll = math.random() * total
	for _, name in choices do
		roll -= Archetypes[name].Weight
		if roll < 0 then
			return name
		end
	end
	return choices[#choices]
end

local function remove(customer)
	live[customer] = nil
	customer.cleanup:clean()
end

local function admit(behaviour: string)
	local name = chooseArchetype(behaviour)
	if not name then
		return
	end
	local customer = Customer.new(name, Archetypes[name])
	local entry = { behaviour = behaviour, thread = nil }
	live[customer] = entry
	entry.thread = task.spawn(function()
		-- One customer going wrong must not stop the shift.
		local ok, message = pcall(behaviours[behaviour].run, customer)
		if not ok then
			warn(`[CustomerService] {name} left early because of an error: {message}`)
		end
		remove(customer)
	end)
end

local function countShoppers(): number
	local count = 0
	for _, entry in live do
		if entry.behaviour ~= "Driver" then
			count += 1
		end
	end
	return count
end

function CustomerService.start()
	Routes.start()
	Rig.start()
	for _, module in Server.Behaviours:GetChildren() do
		behaviours[module.Name] = require(module)
	end

	ShiftService.onShift(function(cleanup)
		cleanup:add(function()
			for customer, entry in table.clone(live) do
				if entry.thread and coroutine.status(entry.thread) ~= "dead" then
					task.cancel(entry.thread)
				end
				remove(customer)
			end
		end)
		local schedule =
			ArrivalSchedule.new(StationConfig.Arrivals, workspace:GetServerTimeNow(), math.random)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				local now = workspace:GetServerTimeNow()
				local kind = schedule:poll(now, ShiftService.progress(now), {
					players = #Players:GetPlayers(),
					shoppers = countShoppers(),
					freePumps = FuelService.freePumps(),
				})
				if kind then
					admit(kind)
				end
			end
		end))
	end)
end

return CustomerService
