-- Stock on each display, and moving items onto it from a box. Pure.
local Inventory = {}
Inventory.__index = Inventory

function Inventory.new(ids: { any }, capacity: number, start: number)
	local stock = {}
	for _, id in ids do
		stock[id] = math.clamp(start, 0, capacity)
	end
	return setmetatable({ capacity = capacity, stock = stock }, Inventory)
end

function Inventory:count(id: any): number
	return self.stock[id] or 0
end

-- Takes one item. Returns false if there is none.
function Inventory:take(id: any): boolean
	if self:count(id) < 1 then
		return false
	end
	self.stock[id] -= 1
	return true
end

-- Adds up to `available` items without going over capacity. Returns how many were used.
function Inventory:add(id: any, available: number): number
	if not self.stock[id] then
		return 0
	end
	local used = math.clamp(available, 0, self.capacity - self.stock[id])
	self.stock[id] += used
	return used
end

return Inventory
