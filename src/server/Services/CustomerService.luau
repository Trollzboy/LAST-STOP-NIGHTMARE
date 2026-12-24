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
local TestMode = require(Server.TestMode)
local AnomalyService = require(script.Parent.AnomalyService)
local FuelService = require(script.Parent.FuelService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.5

local CustomerService = {}

local behaviours = {}
local live: { [any]: { behaviour: string, thread: thread?, isDismissed: boolean } } = {}

-- Picks an archetype for a behaviour, by weight. nil if none has a body yet. Guests are never picked.
local function chooseArchetype(behaviour: string): string?
	local choices, total = {}, 0
	for name, archetype in Archetypes do
		local isPossible = archetype.Behaviour == behaviour and not archetype.Case
		if isPossible and (not archetype.Look or Rig.isReady(name)) then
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

local function admit(name: string)
	local archetype = Archetypes[name]
	local customer = Customer.new(name, archetype)
	local module = behaviours[archetype.Behaviour]
	live[customer] = { behaviour = archetype.Behaviour, thread = nil, isDismissed = false }
	if module.dismissed then
		AnomalyService.deal(customer, archetype.Case)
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

-- Everyone is gone at once, without a word.
function CustomerService.clear()
	for customer, entry in table.clone(live) do
		stop(entry)
		remove(customer)
	end
end

-- Brings in a guest now. Returns false if their body has not loaded yet.
function CustomerService.invite(name: string): boolean
	local isReady = Rig.isReady(name)
	if isReady then
		admit(name)
	end
	return isReady
end

-- Tonight's guests, each at their own time, once there is room for them.
local function expectGuests(): (number) -> ()
	local coming = if TestMode.isCalm() then {} else table.clone(NightService.current().Guests or {})
	return function(progress: number)
		local guest = coming[1]
		local most = ArrivalSchedule.maxShoppers(StationConfig.Arrivals, Presence.activeCount())
		if
			guest
			and progress >= guest.At
			and countShoppers() < most
			and CustomerService.invite(guest.Name)
		then
			table.remove(coming, 1)
		end
	end
end

function CustomerService.start()
	Routes.start()
	Rig.start()
	for _, module in Server.Behaviours:GetChildren() do
		behaviours[module.Name] = require(module)
	end

	ShiftService.onShift(function(cleanup)
		cleanup:add(CustomerService.clear)
		local schedule =
			ArrivalSchedule.new(StationConfig.Arrivals, workspace:GetServerTimeNow(), math.random)
		local welcome = expectGuests()
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				local now = workspace:GetServerTimeNow()
				welcome(ShiftService.progress(now))
				local kind = schedule:poll(now, ShiftService.progress(now), {
					players = Presence.activeCount(),
					shoppers = countShoppers(),
					freePumps = FuelService.freePumps(),
				})
				local name = kind and chooseArchetype(kind)
				if name then
					admit(name)
				end
			end
		end))
	end)
end

return CustomerService
