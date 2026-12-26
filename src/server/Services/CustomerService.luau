-- Brings customers to the station and runs their behaviours.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CoffeeConfig = require(Shared.Config.CoffeeConfig)
local Archetypes = require(Shared.Config.Customers)
local MotelConfig = require(Shared.Config.MotelConfig)
local RepairConfig = require(Shared.Config.RepairConfig)
local StationConfig = require(Shared.Config.StationConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local ArrivalSchedule = require(Shared.Logic.ArrivalSchedule)
local CoffeeJob = require(Shared.Logic.CoffeeJob)
local MotelJob = require(Shared.Logic.MotelJob)
local RepairJob = require(Shared.Logic.RepairJob)
local Residents = require(Shared.Logic.Residents)
local Server = script.Parent.Parent
local Customer = require(Server.Customers.Customer)
local Rig = require(Server.Customers.Rig)
local Routes = require(Server.Customers.Routes)
local Presence = require(Server.Presence)
local TestMode = require(Server.TestMode)
local AnomalyService = require(script.Parent.AnomalyService)
local CoffeeService = require(script.Parent.CoffeeService)
local FuelService = require(script.Parent.FuelService)
local ImpostorService = require(script.Parent.ImpostorService)
local MotelService = require(script.Parent.MotelService)
local NightService = require(script.Parent.NightService)
local ResidentService = require(script.Parent.ResidentService)
local ShiftService = require(script.Parent.ShiftService)

local CHECK_SECONDS = 0.5
-- The same people as in the store, who want something else tonight.
local DINER, LODGER = "Diner", "Lodger"
local BREAKDOWN = "Breakdown" -- one of those who come by car, but something is broken

local CustomerService = {}

local behaviours = {}
local live: { [any]: { behaviour: string, thread: thread?, isDismissed: boolean } } = {}

-- Picks an archetype for a behaviour, by weight. nil if none has a body yet. Guests of the story are never picked.
local function chooseArchetype(behaviour: string): string?
	if behaviour == DINER or behaviour == LODGER then
		behaviour = "Shopper"
	elseif behaviour == BREAKDOWN then
		behaviour = "Driver"
	end
	local choices, total = {}, 0
	for name, archetype in Archetypes do
		local isPossible = archetype.Behaviour == behaviour and not archetype.Case
		if isPossible and (not archetype.People or Rig.isReady(name)) then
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

-- `behaviour`: only if it is another one than in their entry. `fake`: they only look like this regular.
local function admit(name: string, behaviour: string?, fake: any?)
	local archetype = Archetypes[name]
	if fake and fake.WalkSpeed then
		archetype = table.clone(archetype)
		archetype.WalkSpeed = fake.WalkSpeed
	end
	local customer = Customer.new(name, archetype)
	customer.fake = fake
	local does = behaviour or archetype.Behaviour
	local module = behaviours[does]
	live[customer] = { behaviour = does, thread = nil, isDismissed = false }
	if module.dismissed then
		AnomalyService.deal(customer, if fake then ImpostorService.case(name, fake) else archetype.Case)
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
		local isThere = model and model.Parent and not customer.isAway
		if not entry.isDismissed and isThere and model:GetAttribute("VisitId") then
			local distance = (model:GetPivot().Position - position).Magnitude
			if distance <= best then
				nearest, best = customer, distance
			end
		end
	end
	return nearest
end

-- Those who are in a room of the motel need nobody, and nobody sees them.
local function countShoppers(): number
	local count = 0
	for customer, entry in live do
		local isInCar = entry.behaviour == "Driver" or entry.behaviour == BREAKDOWN
		if not isInCar and not customer.isAway then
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

local function isHere(name: string): boolean
	for customer in live do
		if customer.archetypeName == name then
			return true
		end
	end
	return false
end

local function isDoing(behaviour: string): boolean
	for _, entry in live do
		if entry.behaviour == behaviour then
			return true
		end
	end
	return false
end

-- Brings in a guest now. Returns false if their body has not loaded yet, or if they are in the store already.
function CustomerService.invite(name: string): boolean
	local isReady = Rig.isReady(name) and not isHere(name)
	if isReady then
		admit(name)
	end
	return isReady
end

--[[
	Brings in somebody who only looks like this regular. Not while the real one is on their feet: they would meet on the
	way. While it is here the real one stays where they are. Returns false if it cannot come now.
]]
function CustomerService.impersonate(name: string): boolean
	local isAtHome = ResidentService.feetOf(name) ~= nil
	local isPossible = Rig.isReady(name)
		and not isHere(name)
		and (not isAtHome or ResidentService.isReady(name))
	if isPossible then
		admit(name, nil, ImpostorService.fake(name))
	end
	return isPossible
end

-- How many more may sit down at the coffee counter now.
local function stoolsFor(crew: any): number
	if TestMode.isCalm() or NightService.number() < CoffeeConfig.FromNight then
		return 0
	end
	return math.min(CoffeeService.freeSeats(), crew.Most - CoffeeService.guests())
end

-- Brings somebody to the coffee counter now, for the test menu. Returns false if no stool is free.
function CustomerService.seat(): boolean
	local name = chooseArchetype(DINER)
	local isPossible = name ~= nil and CoffeeService.freeSeats() > 0
	if name and isPossible then
		admit(name, DINER)
	end
	return isPossible
end

local function isMotelOpen(): boolean
	return not TestMode.isCalm() and NightService.number() >= MotelConfig.FromNight and MotelService.hasRoom()
end

-- Brings somebody to the motel desk now, for the test menu. Returns false if there is no room for them.
function CustomerService.lodge(): boolean
	local name = chooseArchetype(LODGER)
	local isPossible = name ~= nil and MotelService.hasRoom()
	if name and isPossible then
		admit(name, LODGER)
	end
	return isPossible
end

-- Another broken car may come now.
local function canBreak(): boolean
	return not TestMode.isCalm()
		and NightService.number() >= RepairConfig.FromNight
		and not isDoing(BREAKDOWN)
end

-- Brings a broken car now, for the test menu. Returns false if both pumps are taken.
function CustomerService.breakDown(): boolean
	local name = chooseArchetype(BREAKDOWN)
	local isPossible = name ~= nil and FuelService.freePumps() > 0
	if name and isPossible then
		admit(name, BREAKDOWN)
	end
	return isPossible
end

-- Returns whether they are on their way now.
local function letIn(guest: any): boolean
	if guest.IsFake then
		return CustomerService.impersonate(guest.Name)
	elseif Archetypes[guest.Name].IsRegular and not ResidentService.isReady(guest.Name) then
		return false
	end
	return CustomerService.invite(guest.Name)
end

-- Tonight's guests, regulars and false regulars, each at their own time, once there is room for them.
local function expectGuests(schedule: any): (number) -> ()
	local coming: { any }? = nil
	return function(progress: number)
		if not coming then
			-- Not before the first time: by then it is known which regulars are here.
			coming = if TestMode.isCalm() then {} else table.clone(NightService.current().Guests or {})
			local regulars = if TestMode.isCalm() then {} else ResidentService.tonight()
			for i, at in Residents.errandTimes(ResidentConfig, #regulars, math.random) do
				table.insert(coming :: any, { Name = regulars[i], At = at })
			end
			for _, visit in ImpostorService.tonight() do
				table.insert(coming :: any, { Name = visit.Name, At = visit.At, IsFake = true })
			end
		end
		local most = ArrivalSchedule.maxShoppers(StationConfig.Arrivals, Presence.activeCount())
		if progress >= StationConfig.Arrivals.LastCall or countShoppers() >= most then
			return
		end
		for i, guest in coming :: any do
			-- One regular who cannot get up now keeps nobody else waiting.
			if progress >= guest.At and letIn(guest) then
				table.remove(coming :: any, i)
				if Archetypes[guest.Name].IsRegular then
					schedule:giveWay(progress, Presence.activeCount())
				end
				break
			end
		end
	end
end

function CustomerService.start()
	Routes.start()
	for _, module in Server.Behaviours:GetChildren() do
		behaviours[module.Name] = require(module)
	end

	ShiftService.onShift(function(cleanup)
		cleanup:add(CustomerService.clear)
		local schedule =
			ArrivalSchedule.new(StationConfig.Arrivals, workspace:GetServerTimeNow(), math.random)
		local welcome = expectGuests(schedule)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				local now = workspace:GetServerTimeNow()
				welcome(ShiftService.progress(now))
				local crew = CoffeeJob.crew(CoffeeConfig, Presence.activeCount())
				local kind = schedule:poll(now, ShiftService.progress(now), {
					players = Presence.activeCount(),
					shoppers = countShoppers(),
					freePumps = FuelService.freePumps(),
					stools = stoolsFor(crew),
					coffeeShare = crew.Share,
					hasRoom = isMotelOpen(),
					motelShare = MotelJob.crew(MotelConfig, Presence.activeCount()).Share,
					repairShare = if canBreak()
						then RepairJob.crew(RepairConfig, Presence.activeCount()).Share
						else 0,
				})
				local name = kind and chooseArchetype(kind)
				if name then
					admit(name, kind)
				end
			end
		end))
	end)
end

return CustomerService
