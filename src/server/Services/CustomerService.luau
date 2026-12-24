-- Brings customers to the station and runs their behaviours.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Archetypes = require(Shared.Config.Customers)
local StationConfig = require(Shared.Config.StationConfig)
local ArrivalSchedule = require(Shared.Logic.ArrivalSchedule)
local Server = script.Parent.Parent
local Customer = require(Server.Customers.Customer)
local Rig = require(Server.Customers.Rig)
local Routes = require(Server.Customers.Routes)
local Presence = require(Server.Presence)
local AnomalyService = require(script.Parent.AnomalyService)
local FuelService = require(script.Parent.FuelService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.5

local CustomerService = {}

local behaviours = {}
local live: { [any]: { behaviour: string, thread: thread?, isDismissed: boolean } } = {}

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
	customer.visit:clean()
	customer.cleanup:clean()
	AnomalyService.forget(customer)
end

local function stop(entry)
	if entry.thread and coroutine.status(entry.thread) ~= "dead" then
		task.cancel(entry.thread)
	end
end

-- Runs the rest of a customer's visit, then removes them.
local function perform(customer, script: (...any) -> (), ...)
	local entry = live[customer]
	entry.thread = task.spawn(function(...)
		-- One customer going wrong must not stop the shift.
		local ok, message = pcall(script, customer, ...)
		if not ok then
			warn(`[CustomerService] {customer.archetypeName} left early because of an error: {message}`)
		end
		remove(customer)
	end, ...)
end

local function admit(behaviour: string)
	local name = chooseArchetype(behaviour)
	if not name then
		return
	end
	local customer = Customer.new(name, Archetypes[name])
	local module = behaviours[behaviour]
	live[customer] = { behaviour = behaviour, thread = nil, isDismissed = false }
	if module.dismissed then
		AnomalyService.deal(customer)
	end
	-- A player refused or reported them: whatever they were doing stops, and they leave.
	customer.dismiss = function(player: Player)
		local entry = live[customer]
		if entry and not entry.isDismissed then
			entry.isDismissed = true
			stop(entry)
			customer.visit:clean()
			perform(customer, module.dismissed, player)
		end
	end
	perform(customer, module.run)
end

-- The walking customer with this VisitId, until their visit is settled.
function CustomerService.byVisit(visitId: number): any
	for customer, entry in live do
		if not entry.isDismissed and customer.model and customer.model:GetAttribute("VisitId") == visitId then
			return customer
		end
	end
	return nil
end

-- The closest walking customer whose visit is not settled, within `range` studs.
function CustomerService.nearest(position: Vector3, range: number): any
	local nearest, best = nil, range
	for customer, entry in live do
		local model = customer.model
		if not entry.isDismissed and model and model.Parent and model:GetAttribute("VisitId") then
			local distance = (model:GetPivot().Position - position).Magnitude
			if distance <= best then
				nearest, best = customer, distance
			end
		end
	end
	return nearest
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
				stop(entry)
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
					players = Presence.activeCount(),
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
