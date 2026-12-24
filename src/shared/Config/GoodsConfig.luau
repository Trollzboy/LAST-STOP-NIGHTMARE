--[[
	One of each product, as a customer holds it or puts it on the counter. The shelves have their own look.
	Size is in studs. Round ones are upright cylinders. `Top` is a second piece: { height, width, colour }.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE = rgb(226, 224, 216)

return table.freeze({
	Chips = { Size = Vector3.new(0.6, 0.78, 0.24), Top = { 0.1, 1.06, rgb(168, 104, 34) } },
	Jerky = { Size = Vector3.new(0.48, 0.62, 0.14), Top = { 0.08, 1.05, rgb(88, 34, 30) } },
	Candy = { Size = Vector3.new(0.52, 0.18, 0.2), Top = nil },
	Noodles = { Size = Vector3.new(0.44, 0.5, 0.44), IsRound = true, Top = { 0.06, 1.12, WHITE } },
	Batteries = { Size = Vector3.new(0.42, 0.56, 0.12), Top = { 0.14, 0.7, rgb(40, 58, 52) } },
	MotorOil = { Size = Vector3.new(0.5, 0.7, 0.28), Top = { 0.14, 0.4, rgb(196, 150, 42) } },
	Water = { Size = Vector3.new(0.3, 0.82, 0.3), IsRound = true, Top = { 0.1, 0.5, WHITE } },
	Soda = { Size = Vector3.new(0.34, 0.56, 0.34), IsRound = true, Top = { 0.05, 0.86, rgb(170, 172, 176) } },
	Coffee = { Size = Vector3.new(0.36, 0.62, 0.36), IsRound = true, Top = { 0.08, 1.08, rgb(52, 38, 30) } },
	Milk = { Size = Vector3.new(0.42, 0.74, 0.42), Top = { 0.14, 0.5, rgb(86, 120, 168) } },
})
