--[[
	The queue and the cash register. One player works the register at a time.
	The player only ever sends "scan item n" or "choose option n"; prices, totals and
	whether the change was right are all decided here.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Checkout = require(Shared.Logic.Checkout)
local QueueLine = require(Shared.Logic.QueueLine)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Acts = require(script.Parent.Parent.Acts)
local Notify = require(script.Parent.Parent.Notify)
local Requests = require(script.Parent.Parent.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local PowerService = require(script.Parent.PowerService)
local ShiftService = require(script.Parent.ShiftService)

local SHIFT_ONLY = { Shift = true }
local PROMPT_RANGE = 8
local COUNTER_EDGE = 0.35 -- studs from the register to where things are put down
local WORKING_RANGE = 13 -- further than this and you have left the register
local CHECK_SECONDS = 0.3
local TAKEOVER_SECONDS = 12 -- someone who has not touched the register for this long can be relieved
local BUSY_SECONDS = 6 -- a customer being served does not lose patience for this long after each action

local RegisterService = {}

local registerPart: BasePart
local slots: { Vector3 } = {}
local queue = QueueLine.new()
local isOpen = false -- during a shift
local operator: Player? = nil
local operatedAt = 0 -- when the operator last pressed something
-- `wrong` lists the change options tried for nothing, so that the screen can cross them out.
local sale: { customer: any, checkout: any, lastActionAt: number, words: any, wrong: { number } }? = nil

-- `paid` is what the sale that just ended was worth.
local function sendView(paid: number?)
	SharedState.set("Queue", if isOpen then queue:length() else nil)
	if not operator then
		return
	end
	local view = { waiting = queue:length(), power = PowerService.isOn(), paid = paid }
	if sale then
		local checkout = sale.checkout
		view.phase = checkout.phase
		view.words = sale.words
		view.method = checkout.method
		view.total = checkout.scannedTotal
		view.items = {}
		for i, item in checkout.items do
			view.items[i] = { name = item.name, price = item.price, scanned = checkout.scanned[i] == true }
		end
		if checkout.phase == "Payment" then
			view.tendered = checkout.tendered
			view.options = checkout.options
			view.wrong = sale.wrong
		end
	end
	Net.remote(Net.Names.RegisterView):FireClient(operator, view)
end

local function release()
	local player = operator
	operator = nil
	if player then
		player:SetAttribute("Job", nil)
	end
	if player and player.Parent then
		Net.remote(Net.Names.RegisterView):FireClient(player, nil)
	end
end

local function isWorking(player: Player): boolean
	local distance = player.Parent and Requests.reach(player, registerPart)
	return distance ~= nil and distance <= WORKING_RANGE
end

local function onPrompt(player: Player)
	local other = operator
	if other and other ~= player and isWorking(other) then
		if os.clock() - operatedAt < TAKEOVER_SECONDS then
			Notify.player(player, `{other.DisplayName} is using the register`, "Info")
			return
		end
		Notify.player(other, `{player.DisplayName} took over the register`, "Info")
	end
	if other ~= player then
		release()
		operator = player
		player:SetAttribute("Job", "Register")
	end
	operatedAt = os.clock()
	sendView()
end

local function onScan(player: Player, index: number)
	if player == operator and sale and PowerService.isOn() and sale.checkout:scan(index) then
		sale.lastActionAt = os.clock()
		operatedAt = os.clock()
		Acts.play(player, "Key", registerPart.Position)
		if sale.checkout.phase == "Payment" then
			sale.customer:act("Pay", registerPart.Position)
		end
		sendView()
	end
end

local function onPay(player: Player, option: number)
	if player ~= operator or not sale or not PowerService.isOn() then
		return
	end
	local result = sale.checkout:pay(option)
	if not result then
		return
	end
	sale.lastActionAt = os.clock()
	operatedAt = os.clock()
	local hands = if result ~= "Paid" then "Key" elseif sale.checkout.method == "Cash" then "Till" else "Card"
	Acts.play(player, hands, registerPart.Position)
	local paid = nil
	if result == "Paid" then
		paid = if sale.words then nil else sale.checkout.total
		AnomalyService.decide(sale.customer, "Serve", nil, sale.checkout.total, player)
	else
		if not table.find(sale.wrong, option) then
			table.insert(sale.wrong, option)
		end
		sale.customer:speak("That's not the right change.")
		EconomyService.note("WrongChange", "Wrong change")
	end
	sendView(paid)
end

---------------------------------------------------------------- used by customers

function RegisterService.joinQueue(customer: any)
	queue:join(customer)
	sendView()
end

-- Leaves the queue and abandons any sale in progress. Safe to call at any time.
function RegisterService.leave(customer: any)
	queue:leave(customer)
	if sale and sale.customer == customer then
		sale = nil
	end
	sendView()
end

-- The customer this player is serving, if they have not paid yet.
function RegisterService.customerOf(player: Player): any
	if player == operator and sale and sale.checkout.phase ~= "Done" then
		return sale.customer
	end
	return nil
end

-- Who works the register, or anyone if nobody does.
function RegisterService.staffName(): string
	local player = operator or Players:GetPlayers()[1]
	return if player then player.DisplayName else ""
end

-- Where the register is, for customers to look at.
function RegisterService.position(): Vector3
	return registerPart.Position
end

-- The edge of the counter nearest to someone, at the height of its top.
function RegisterService.counter(from: Vector3): Vector3
	local middle, size = registerPart.Position, registerPart.Size
	local way = Vector3.new(from.X - middle.X, 0, from.Z - middle.Z)
	return middle + way.Unit * (size.X / 2 + COUNTER_EDGE) - Vector3.new(0, size.Y / 2, 0)
end

-- Where this customer should stand, and their position in the queue.
function RegisterService.place(customer: any): (Vector3, number)
	local position = assert(queue:positionOf(customer), "Customer is not in the queue")
	if position <= #slots then
		return slots[position], position
	end
	-- The line is full: bunch up behind the last slot.
	local back = slots[#slots]
	return back + Vector3.new(-1.5, 0, (position - #slots) * 2 - 3), position
end

--[[
	Puts a customer's items on the counter. Only the customer at the front may do this.
	`words` is for something that is not really a sale: the title and button shown instead of the payment.
]]
function RegisterService.present(
	customer: any,
	items: { Checkout.Item },
	method: "Card" | "Cash",
	words: { title: string, button: string }?
)
	assert(queue:first() == customer, "Only the first customer in line can be served")
	local checkout = Checkout.new(items, method, math.random)
	sale = { customer = customer, checkout = checkout, lastActionAt = -math.huge, words = words, wrong = {} }
	sendView()
	return checkout
end

function RegisterService.isBeingServed(customer: any): boolean
	return sale ~= nil and sale.customer == customer and os.clock() - sale.lastActionAt < BUSY_SECONDS
end

function RegisterService.start()
	registerPart = assert(CollectionService:GetTagged(MapTags.Register)[1], "The map has no register")
	local markers = CollectionService:GetTagged(MapTags.QueueSlot)
	table.sort(markers, function(a, b)
		return a:GetAttribute("Slot") < b:GetAttribute("Slot")
	end)
	for i, marker in markers do
		slots[i] = marker.Position
	end

	InteractionService.register("Register", { states = SHIFT_ONLY, action = onPrompt })
	InteractionService.attach(registerPart, {
		Kind = "Register",
		ActionText = "Work the register",
		ObjectText = "Register",
		Range = PROMPT_RANGE,
	})

	PowerService.onChanged(function()
		sendView()
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player == operator then
			release()
		end
	end)

	local near = { states = SHIFT_ONLY, needsAlive = true, maxDistance = WORKING_RANGE + 2 }
	local press = table.clone(near)
	press.args = { "number" }
	press.burst = 8
	press.perSecond = 8
	Requests.listen(Net.Names.RegisterScan, press, onScan, registerPart)
	Requests.listen(Net.Names.RegisterPay, press, onPay, registerPart)
	Requests.listen(Net.Names.RegisterClose, {}, function(player)
		if player == operator then
			release()
		end
	end)

	ShiftService.onShift(function(cleanup)
		queue = QueueLine.new()
		sale = nil
		isOpen = true
		sendView()
		cleanup:add(function()
			release()
			isOpen = false
			sendView()
		end)
		cleanup:add(task.spawn(function()
			while true do
				task.wait(CHECK_SECONDS)
				if operator and not isWorking(operator) then
					release()
				end
			end
		end))
	end)
end

return RegisterService
