--[[
	What walls and doors do to a sound on its way to the ear. Pure.

	A sound takes the way on which the least is lost: straight through the walls, or through doors, one after
	another. So an open door lets the next room in, and when it shuts, that room sinks away.
]]
local Rooms = {}

export type Door = { a: string, b: string, isOpen: boolean }
export type Way = { Loss: number, Dull: number }
export type Walls = { OpenDoor: Way, ShutDoor: Way, Wall: Way }

local OUTSIDE = { Outside = true, Yard = true, Canopy = true }

-- The parts of the outside have no walls between them.
function Rooms.of(place: string): string
	return if OUTSIDE[place] then "Outside" else place
end

-- Returns how many dB are lost between two rooms, and how dull the sound gets, from 0 to 1.
function Rooms.between(from: string, to: string, doors: { Door }, walls: Walls): (number, number)
	if from == to then
		return 0, 0
	end
	local best: { [string]: Way } = { [from] = { Loss = 0, Dull = 0 } }
	local isBetter = true
	while isBetter do -- a few rooms with a few doors, so this ends after two or three rounds
		isBetter = false
		for _, door in doors do
			local way = if door.isOpen then walls.OpenDoor else walls.ShutDoor
			for _, pair in { { door.a, door.b }, { door.b, door.a } } do
				local here, there = best[pair[1]], best[pair[2]]
				if here and (not there or here.Loss + way.Loss < there.Loss) then
					best[pair[2]] =
						{ Loss = here.Loss + way.Loss, Dull = 1 - (1 - here.Dull) * (1 - way.Dull) }
					isBetter = true
				end
			end
		end
	end
	local way = best[to]
	if not way or way.Loss > walls.Wall.Loss then
		way = walls.Wall
	end
	return way.Loss, way.Dull
end

return Rooms
