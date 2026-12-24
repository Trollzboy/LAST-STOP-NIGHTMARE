--[[
	Where stocked items sit on a display, relative to the display part. Pure.
	Low parts are shelf bases: items stand on the two boards above. Tall parts are refrigerators:
	items show behind the glass on the front face.
]]
local ShelfLayout = {}

export type Slot = { x: number, y: number, z: number, sizeX: number, sizeY: number, sizeZ: number }

local COLUMNS = 3

-- The map marks which side customers use as "East" (the part's +X) or "West" (-X).
local function direction(facing: string): number
	return if facing == "West" then -1 else 1
end

-- Where a customer stands, relative to the display. `random` returns a number in [0, 1).
function ShelfLayout.standing(
	sizeX: number,
	sizeZ: number,
	facing: string,
	random: () -> number
): (number, number)
	return direction(facing) * (sizeX / 2 + 2.4), (random() - 0.5) * sizeZ * 0.5
end

function ShelfLayout.slots(
	sizeX: number,
	sizeY: number,
	sizeZ: number,
	facing: string,
	count: number
): { Slot }
	local slots = {}
	local tall = sizeY > 4
	local spacing = sizeZ / COLUMNS
	for i = 0, count - 1 do
		local column, row = i % COLUMNS, i // COLUMNS
		local slot = {
			z = (column - (COLUMNS - 1) / 2) * spacing,
			sizeZ = math.min(1.6, spacing * 0.8),
			sizeY = 1.2,
			x = 0,
			y = 0,
			sizeX = 0,
		}
		if tall then
			slot.sizeX = 0.4
			slot.x = direction(facing) * (sizeX / 2 + 0.1)
			slot.y = 0.4 - row * 2.2
		else
			slot.sizeX = sizeX * 0.75
			slot.y = sizeY / 2 + 1.0 + row * 1.8
		end
		table.insert(slots, slot)
	end
	return slots
end

-- Where detailed products stand, `y` being the board under them. They face the same way as the display.
function ShelfLayout.places(
	sizeX: number,
	sizeY: number,
	sizeZ: number,
	facing: string,
	count: number
): { { x: number, y: number, z: number } }
	local places = {}
	if sizeY > 4 then -- two side by side on each of the refrigerator's three shelves, the top ones sold first
		for i = 0, count - 1 do
			local z = (i % 2 - 0.5) * sizeZ * 0.42
			table.insert(places, { x = direction(facing) * 0.55, y = -1.45 + i // 2 * 1.7, z = z })
		end
	else
		for _, slot in ShelfLayout.slots(sizeX, sizeY, sizeZ, facing, count) do
			table.insert(places, { x = slot.x, y = slot.y - slot.sizeY / 2, z = slot.z })
		end
	end
	return places
end

return ShelfLayout
