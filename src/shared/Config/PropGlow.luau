--[[
	Screens that shine in the dark: a faint glowing sheet just in front of the picture on a prop.
	At is measured from the prop's own origin, like everything in tools/props. They go out with the power.
	An entry with a Light is an unseen weak lamp instead. In front of the screens it brings out their pictures,
	and colours what is near them.
]]
local PHOSPHOR = Color3.fromRGB(120, 176, 140)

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
})
