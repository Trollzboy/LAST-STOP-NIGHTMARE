--[[
	One customer's purchase at the register: scan every item, then take payment.
	Pure. It can only reach "Done" once, so a sale can never be counted twice.
]]
local Checkout = {}
Checkout.__index = Checkout

export type Item = { id: string, name: string, price: number }
export type Phase = "Scanning" | "Payment" | "Done"

local NOTES = { 500, 1000, 2000, 5000, 10000 }
-- Plausible slips, in cents. Wrong options are the right change plus or minus one of these.
local MISTAKES = { 100, 25, 200, 500, 50, 1000 }

local function shuffle(list: { any }, random: () -> number)
	for i = #list, 2, -1 do
		local j = math.floor(random() * i) + 1
		list[i], list[j] = list[j], list[i]
	end
end

-- `random` returns a number in [0, 1).
function Checkout.new(items: { Item }, method: "Card" | "Cash", random: () -> number)
	assert(#items > 0, "A checkout needs at least one item")
	local total = 0
	for _, item in items do
		total += item.price
	end

	local self = setmetatable({
		phase = "Scanning" :: Phase,
		items = items,
		scanned = {} :: { [number]: boolean },
		scannedTotal = 0,
		total = total,
		method = method,
		tendered = nil :: number?,
		options = nil :: { number }?,
		_left = #items,
	}, Checkout)

	if method == "Cash" then
		-- The smallest note that needs change; always more than the total.
		local tendered = NOTES[#NOTES]
		while tendered <= total do
			tendered += NOTES[#NOTES]
		end
		for i = #NOTES, 1, -1 do
			if NOTES[i] > total then
				tendered = NOTES[i]
			end
		end
		self.tendered = tendered

		local change = tendered - total
		local wrong = table.clone(MISTAKES)
		shuffle(wrong, random)
		local options = { change }
		for _, slip in wrong do
			local option = if random() < 0.5 and change > slip then change - slip else change + slip
			if #options < 3 and not table.find(options, option) then
				table.insert(options, option)
			end
		end
		shuffle(options, random)
		self.options = options
	end
	return self
end

-- Returns whether the scan counted.
function Checkout:scan(index: number): boolean
	if self.phase ~= "Scanning" or not self.items[index] or self.scanned[index] then
		return false
	end
	self.scanned[index] = true
	self.scannedTotal += self.items[index].price
	self._left -= 1
	if self._left == 0 then
		self.phase = "Payment"
	end
	return true
end

-- Card: pay(1). Cash: pay(n) hands over the nth change option. nil means the request made no sense.
function Checkout:pay(option: number): ("Paid" | "WrongChange")?
	if self.phase ~= "Payment" then
		return nil
	end
	if self.method == "Card" then
		if option ~= 1 then
			return nil
		end
	else
		local change = self.options[option]
		if not change then
			return nil
		end
		if change ~= self.tendered - self.total then
			return "WrongChange"
		end
	end
	self.phase = "Done"
	return "Paid"
end

return Checkout
