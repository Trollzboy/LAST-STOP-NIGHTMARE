--[[
	Everything the store sells. Prices are in cents, so sums are exact.
	DisplayId matches the DisplayId attribute on a map part tagged "Shelf".
]]
local Products = {
	{ Id = "Chips", Name = "Ridge Chips", Price = 225, DisplayId = 1, Color = Color3.fromRGB(214, 142, 52) },
	{ Id = "Jerky", Name = "Beef Jerky", Price = 550, DisplayId = 2, Color = Color3.fromRGB(130, 52, 44) },
	{ Id = "Candy", Name = "Candy Bar", Price = 150, DisplayId = 3, Color = Color3.fromRGB(196, 72, 120) },
	{
		Id = "Noodles",
		Name = "Cup Noodles",
		Price = 275,
		DisplayId = 4,
		Color = Color3.fromRGB(226, 208, 150),
	},
	{ Id = "Batteries", Name = "Batteries", Price = 675, DisplayId = 5, Color = Color3.fromRGB(70, 104, 92) },
	{ Id = "MotorOil", Name = "Motor Oil", Price = 850, DisplayId = 6, Color = Color3.fromRGB(64, 74, 96) },
	{
		Id = "Water",
		Name = "Spring Water",
		Price = 175,
		DisplayId = 7,
		Color = Color3.fromRGB(128, 184, 212),
	},
	{ Id = "Soda", Name = "Cherry Soda", Price = 200, DisplayId = 8, Color = Color3.fromRGB(184, 44, 56) },
	{ Id = "Coffee", Name = "Iced Coffee", Price = 325, DisplayId = 9, Color = Color3.fromRGB(150, 112, 80) },
	{ Id = "Milk", Name = "Milk", Price = 300, DisplayId = 10, Color = Color3.fromRGB(232, 232, 226) },
}

local byId, byDisplay = {}, {}
for _, product in Products do
	table.freeze(product)
	byId[product.Id] = product
	byDisplay[product.DisplayId] = product
end

return table.freeze({
	List = table.freeze(Products),
	ById = table.freeze(byId),
	ByDisplay = table.freeze(byDisplay),
})
