--[[
	Screens that shine in the dark: a faint glowing sheet just in front of the picture on a prop.
	At is measured from the prop's own origin, like everything in tools/props. They go out with the power.
	An entry with a Light is an unseen weak lamp instead. In front of the screens it brings out their pictures,
	and colours what is near them. Clear is how see-through a sheet is, if it is not as faint as the others.
]]
local PHOSPHOR = Color3.fromRGB(120, 176, 140)
local CREAM = Color3.fromRGB(255, 232, 190)
local WARM = Color3.fromRGB(236, 150, 120)
local LAMP = Color3.fromRGB(255, 176, 88)
local RED = Color3.fromRGB(255, 84, 52)

local tubes = {}
for _, x in { -1.08, 0.8 } do
	for _, y in { 0.72, -0.7 } do
		table.insert(
			tubes,
			{ At = Vector3.new(x, y, 0.72), Size = Vector3.new(1.26, 0.98, 0.02), Color = PHOSPHOR }
		)
	end
end
table.insert(tubes, {
	At = Vector3.new(0, 0.4, 2.4),
	Size = Vector3.new(0.2, 0.2, 0.2),
	Color = PHOSPHOR,
	Light = { Range = 8, Brightness = 0.5 },
})

return table.freeze({
	Monitors = tubes,
	Register = {
		{ At = Vector3.new(0.03, 0.42, 0.12), Size = Vector3.new(0.02, 0.56, 0.98), Color = PHOSPHOR },
	},
	CanopyBadge = {
		{ At = Vector3.new(0, 0, 0.22), Size = Vector3.new(8.7, 1.4, 0.02), Color = CREAM },
		{
			At = Vector3.new(0, -0.2, 2.4),
			Size = Vector3.new(0.2, 0.2, 0.2),
			Color = CREAM,
			Light = { Range = 11, Brightness = 0.7 },
		},
	},
	-- Room 12: somebody has not quite closed the curtain
	MotelCurtainParted = {
		{
			At = Vector3.new(-0.16, 0, -0.01),
			Size = Vector3.new(0.12, 3.6, 0.02),
			Color = LAMP,
			Clear = 0.25,
		},
		{ At = Vector3.new(0, 0, 0.04), Size = Vector3.new(2.2, 3.6, 0.02), Color = LAMP, Clear = 0.86 },
	},
	MotelSign = {
		{ At = Vector3.new(0.7, 8.2, 0.32), Size = Vector3.new(3.4, 0.7, 0.02), Color = RED, Clear = 0.94 },
		{ At = Vector3.new(-0.7, 8.2, -0.32), Size = Vector3.new(3.4, 0.7, 0.02), Color = RED, Clear = 0.94 },
		{ At = Vector3.new(0, 12.3, 0.45), Size = Vector3.new(8.1, 2.7, 0.02), Color = CREAM },
		{ At = Vector3.new(0, 12.3, -0.45), Size = Vector3.new(8.1, 2.7, 0.02), Color = CREAM },
	},
	SodaMachine = {
		{ At = Vector3.new(-0.35, 0.75, 1.47), Size = Vector3.new(2.5, 5.4, 0.02), Color = WARM },
		{
			At = Vector3.new(-0.2, 0.6, 2.6),
			Size = Vector3.new(0.2, 0.2, 0.2),
			Color = WARM,
			Light = { Range = 9, Brightness = 0.6 },
		},
	},
})
