--[[
	The coffee counter's rules: the pot, what is on a tray, and one guest's order. Pure.
	A set of things is a table with the names from CoffeeConfig.Things as keys.
]]
local CoffeeJob = {}

export type Things = { [string]: boolean }

---------------------------------------------------------------- the pot

local Pot = {}
Pot.__index = Pot

function CoffeeJob.pot(config: { BrewSeconds: number, PotCups: number })
	return setmetatable({
		cups = 0,
		readyAt = nil :: number?, -- while it brews
		_left = nil :: number?, -- seconds that were left when the power went
		_config = config,
	}, Pot)
end

function Pot:isBrewing(): boolean
	return self.readyAt ~= nil or self._left ~= nil
end

function Pot:brew(now: number): boolean
	if self.cups > 0 or self:isBrewing() then
		return false
	end
	self.readyAt = now + self._config.BrewSeconds
	return true
end

function Pot:setPower(isOn: boolean, now: number)
	if isOn and self._left then
		self.readyAt, self._left = now + self._left, nil
	elseif not isOn and self.readyAt then
		self._left, self.readyAt = math.max(0, self.readyAt - now), nil
	end
end

-- Returns true on the update in which the pot becomes full.
function Pot:update(now: number): boolean
	if self.readyAt and now >= self.readyAt then
		self.readyAt = nil
		self.cups = self._config.PotCups
		return true
	end
	return false
end

function Pot:pour(): boolean
	if self.cups < 1 then
		return false
	end
	self.cups -= 1
	return true
end

---------------------------------------------------------------- one order

local Order = {}
Order.__index = Order

function CoffeeJob.order(config: any, wants: { string })
	local open, price = {}, 0
	for _, name in wants do
		open[name] = true
		price += config.Things[name].Price
	end
	return setmetatable({ open = open :: Things, price = price, _isSettled = false }, Order)
end

function Order:isDone(): boolean
	return next(self.open) == nil
end

-- Takes what is wanted off the tray. Returns the names, sorted, or an empty list.
function Order:serve(tray: Things): { string }
	local given = {}
	for name in self.open do
		if tray[name] then
			table.insert(given, name)
		end
	end
	for _, name in given do
		self.open[name], tray[name] = nil, nil
	end
	table.sort(given)
	return given
end

-- The price once everything is there, and only once.
function Order:settle(): number?
	if self._isSettled or not self:isDone() then
		return nil
	end
	self._isSettled = true
	return self.price
end

---------------------------------------------------------------- choosing, and words

function CoffeeJob.choose(config: any, random: () -> number): any
	local total = 0
	for _, order in config.Orders do
		total += order.Weight
	end
	local roll = random() * total
	for _, order in config.Orders do
		roll -= order.Weight
		if roll < 0 then
			return order
		end
	end
	return config.Orders[#config.Orders]
end

function CoffeeJob.crew(config: any, players: number): any
	return config.Crew[math.clamp(players, 1, #config.Crew)]
end

-- "coffee and pie", or nil for nothing.
function CoffeeJob.words(config: any, things: Things): string?
	local names = {}
	for _, name in config.Order do
		if things[name] then
			table.insert(names, config.Things[name].Name)
		end
	end
	return if #names > 0 then table.concat(names, " and ") else nil
end

-- An attribute can hold a text but not a set: "Cup,Pie", or nil for nothing.
function CoffeeJob.encode(config: any, things: Things): string?
	local names = {}
	for _, name in config.Order do
		if things[name] then
			table.insert(names, name)
		end
	end
	return if #names > 0 then table.concat(names, ",") else nil
end

function CoffeeJob.decode(text: string?): Things
	local things = {}
	for name in (text or ""):gmatch("[^,]+") do
		things[name] = true
	end
	return things
end

return CoffeeJob
