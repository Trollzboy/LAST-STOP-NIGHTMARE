--[[
	The coffee counter: the pot, the pie, the trays players carry, and the guests on the stools (Behaviours/Diner).

	A player pours a cup or takes a slice, and carries it to a guest who wants it. Two players can share one order.
	What clients need to see is on the parts: the machine has Cups (in the pot) and ReadyAt (while it brews, server
	time); a CoffeeSeat has Wants, such as "Cup,Pie"; a player has Tray, the same. Clients only read them.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CoffeeConfig = require(Shared.Config.CoffeeConfig)
local MapTags = require(Shared.Config.MapTags)
local MotionConfig = require(Shared.Config.MotionConfig)
local CoffeeJob = require(Shared.Logic.CoffeeJob)
local Server = script.Parent.Parent
local CoffeeThings = require(Server.Customers.CoffeeThings)
local Hands = require(Server.Hands)
local Notify = require(Server.Notify)
local Requests = require(Server.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local InteractionService = require(script.Parent.InteractionService)
local PowerService = require(script.Parent.PowerService)
local ResidentService = require(script.Parent.ResidentService)
local ShiftService = require(script.Parent.ShiftService)
local TeamService = require(script.Parent.TeamService)

local SHIFT_ONLY = { Shift = true }
local CHECK_SECONDS = 0.2
local HOLD = "Tray"
local NEAR_COUNTER = 12 -- studs: who works here, for somebody who knows names
-- On the counter, from the middle of the seat's part: the cup to the guest's right hand, the plate beside it.
local PLACES = { Cup = CFrame.new(0.38, -0.25, 0.02), Pie = CFrame.new(-0.3, -0.25, -0.05) }

local CoffeeService = {}

export type Seat = {
	id: number,
	part: BasePart,
	stool: Vector3, -- on the floor, under its middle
	height: number, -- of the seat over the floor
	customer: any,
	order: any,
	things: { [string]: BasePart }, -- what has been served
}

local machines: { BasePart } = {}
local seats: { Seat } = {}
local pot: any = nil
local trays: { [Player]: { part: BasePart, has: CoffeeJob.Things } } = {}

---------------------------------------------------------------- the tray

local function publishTray(player: Player)
	local tray = trays[player]
	player:SetAttribute("Tray", if tray then CoffeeJob.encode(CoffeeConfig, tray.has) else nil)
end

local function dropTray(player: Player)
	local tray = trays[player]
	if tray then
		trays[player] = nil
		Hands.free(player, HOLD)
		publishTray(player)
		tray.part:Destroy()
	end
end

-- Puts one more thing on the player's tray. They take a tray if they have none.
local function give(player: Player, name: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local tray = trays[player]
	if not tray then
		Hands.take(player, HOLD, function()
			dropTray(player)
		end)
		local part = CoffeeThings.tray()
		local weld = Instance.new("Weld") -- devices lift it into the hands. See CarryController
		weld.C0 = MotionConfig.TrayPlace
		weld.Part0, weld.Part1 = root, part
		weld.Parent = part
		part.Parent = character
		tray = { part = part, has = {} }
		trays[player] = tray
		-- Respawning or leaving destroys the character, and the tray with it.
		part.Destroying:Once(function()
			if trays[player] and trays[player].part == part then
				trays[player] = nil
				Hands.free(player, HOLD)
				publishTray(player)
			end
		end)
	end
	tray.has[name] = true
	CoffeeThings.fix(tray.part, CoffeeThings.make(name), CoffeeThings.OnTray[name])
	publishTray(player)
end

local function hasOnTray(player: Player, name: string): boolean
	local tray = trays[player]
	return tray ~= nil and tray.has[name] == true
end

---------------------------------------------------------------- the machine and the pie

local function publishPot()
	for _, machine in machines do
		machine:SetAttribute("Cups", pot and pot.cups)
		machine:SetAttribute("ReadyAt", pot and pot.readyAt)
		machine:SetAttribute("Brewing", if pot and pot:isBrewing() then true else nil)
		local cups = pot and pot.cups or 0
		InteractionService.update(machine, {
			ActionText = if cups > 0
				then "Pour a cup"
				elseif pot and pot:isBrewing() then "Brewing"
				else "Brew a pot",
			ObjectText = if cups > 0
				then `Coffee, {cups} {if cups == 1 then "cup" else "cups"} left`
				else "Coffee machine",
		})
	end
end

local function onMachine(player: Player)
	if pot.cups > 0 then
		if hasOnTray(player, "Cup") then
			Notify.player(player, "You already carry a coffee", "Info")
		elseif pot:pour() then
			give(player, "Cup")
			publishPot()
		end
	elseif not PowerService.isOn() then
		Notify.player(player, "No power, no coffee", "Bad")
	elseif pot:brew(workspace:GetServerTimeNow()) then
		publishPot()
	else
		Notify.player(player, "The coffee is not ready yet", "Info")
	end
end

local function onPie(player: Player)
	if hasOnTray(player, "Pie") then
		Notify.player(player, "You already carry a slice of pie", "Info")
	else
		give(player, "Pie")
	end
end

---------------------------------------------------------------- the guests

local function publishSeat(seat: Seat)
	local isOpen = seat.order ~= nil and not seat.order:isDone()
	local wants = if isOpen then CoffeeJob.words(CoffeeConfig, seat.order.open) else nil
	seat.part:SetAttribute("Wants", if isOpen then CoffeeJob.encode(CoffeeConfig, seat.order.open) else nil)
	InteractionService.update(seat.part, {
		ActionText = "Serve",
		ObjectText = if wants then `Wants {wants}` else "",
		Enabled = isOpen,
	})
end

local function onSeat(player: Player, part: BasePart)
	for _, seat in seats do
		if seat.part ~= part or not seat.order or seat.order:isDone() then
			continue
		end
		local tray = trays[player]
		local given = if tray then seat.order:serve(tray.has) else {}
		if #given == 0 then
			Notify.player(player, `They want {CoffeeJob.words(CoffeeConfig, seat.order.open)}`, "Info")
			return
		end
		for _, name in given do
			local thing = tray.part:FindFirstChild(name)
			if thing then
				thing:Destroy()
			end
			local served = CoffeeThings.make(name)
			seat.things[name] = served
			CoffeeThings.place(served, name, part.CFrame * PLACES[name], workspace)
		end
		publishTray(player)
		if next(tray.has) == nil then
			dropTray(player)
		end
		local price = seat.order:settle()
		publishSeat(seat)
		if price then
			-- Like at the register: it says the same for everybody, whatever they are.
			AnomalyService.decide(seat.customer, "Serve", nil, price, player)
			TeamService.credit(player, "Poured")
		end
	end
end

-- Stools that belong to somebody who lives here tonight are theirs, also while they are away.
local function isTaken(seat: Seat): boolean
	return seat.customer ~= nil or ResidentService.ownsPlace(seat.stool)
end

function CoffeeService.freeSeats(): number
	local free = 0
	for _, seat in seats do
		free += if isTaken(seat) then 0 else 1
	end
	return free
end

function CoffeeService.guests(): number
	local count = 0
	for _, seat in seats do
		count += if seat.customer then 1 else 0
	end
	return count
end

-- Holds a free stool for a guest, or returns nil.
function CoffeeService.reserve(customer: any): Seat?
	local free = {}
	for _, seat in seats do
		if not isTaken(seat) then
			table.insert(free, seat)
		end
	end
	local seat = if #free > 0 then free[math.random(#free)] else nil
	if seat then
		seat.customer = customer
	end
	return seat
end

-- They sit, and say what they want. Returns the order.
function CoffeeService.order(seat: Seat, wants: { string }): any
	seat.order = CoffeeJob.order(CoffeeConfig, wants)
	publishSeat(seat)
	return seat.order
end

-- Nobody can serve them any more, but they still sit there. Does nothing if the stool is somebody else's by now.
function CoffeeService.cancel(seat: Seat, customer: any)
	if seat.customer ~= customer then
		return
	end
	seat.order = nil
	publishSeat(seat)
end

-- The stool is free again, and the counter in front of it is empty.
function CoffeeService.release(seat: Seat, customer: any)
	if seat.customer ~= customer then
		return
	end
	for name, thing in seat.things do
		thing:Destroy()
		seat.things[name] = nil
	end
	CoffeeService.cancel(seat, customer)
	seat.customer = nil
end

-- The name of somebody who works here, for a guest who should not know it.
function CoffeeService.staffName(): string
	local nearest, best = nil, NEAR_COUNTER
	for _, player in Players:GetPlayers() do
		for _, machine in machines do
			local distance = Requests.reach(player, machine)
			if distance and distance < best then
				nearest, best = player, distance
			end
		end
	end
	nearest = nearest or Players:GetPlayers()[1]
	return if nearest then nearest.DisplayName else ""
end

function CoffeeService.start()
	InteractionService.register("CoffeeMachine", { states = SHIFT_ONLY, action = onMachine })
	InteractionService.register("PieStand", { states = SHIFT_ONLY, action = onPie })
	InteractionService.register("CoffeeSeat", { states = SHIFT_ONLY, action = onSeat })
	for _, part in CollectionService:GetTagged(MapTags.CoffeeMachine) do
		InteractionService.attach(part, {
			Kind = "CoffeeMachine",
			ActionText = "Brew a pot",
			ObjectText = "Coffee machine",
			HoldSeconds = 0.5,
			Range = CoffeeConfig.Range,
		})
		table.insert(machines, part)
	end
	for _, part in CollectionService:GetTagged(MapTags.PieStand) do
		InteractionService.attach(part, {
			Kind = "PieStand",
			ActionText = "Take a slice",
			ObjectText = "Pie",
			HoldSeconds = 0.4,
			Range = CoffeeConfig.Range,
		})
	end
	for _, part in CollectionService:GetTagged(MapTags.CoffeeSeat) do
		InteractionService.attach(part, {
			Kind = "CoffeeSeat",
			ActionText = "Serve",
			Range = CoffeeConfig.Range,
			Enabled = false,
		})
		table.insert(seats, {
			id = part:GetAttribute("SeatId"),
			part = part,
			stool = part:GetAttribute("Stool"),
			height = part:GetAttribute("Seat"),
			customer = nil,
			order = nil,
			things = {},
		})
	end
	PowerService.onChanged(function()
		if pot then
			pot:setPower(PowerService.isOn(), workspace:GetServerTimeNow())
			publishPot()
		end
	end)

	ShiftService.onShift(function(cleanup)
		pot = CoffeeJob.pot(CoffeeConfig)
		publishPot()
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				if pot:update(workspace:GetServerTimeNow()) then
					publishPot()
				end
			end
		end))
		cleanup:add(function()
			for player in table.clone(trays) do
				dropTray(player)
			end
			pot = nil
			publishPot()
		end)
	end)
end

return CoffeeService
