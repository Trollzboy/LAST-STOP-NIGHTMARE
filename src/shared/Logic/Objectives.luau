--[[
	What needs doing at the station right now, most urgent first. The crew list, the alert under the clock and the
	marks in the world all show this one list, so they never disagree. Pure.
]]
local Objectives = {}

export type Facts = {
	hasPower: boolean,
	isRearDoorOpen: boolean,
	queue: number, -- customers at the register
	hasCashier: boolean,
	guests: number?, -- waiting at the coffee counter
	lodgers: number?, -- waiting at the motel desk
	calls: { number }?, -- rooms that ask for towels
	used: { number }?, -- rooms that need clean linen
	cars: number, -- waiting for a player, not for the pump
	areCamerasDown: boolean,
	emptyShelves: number,
	lowShelves: number, -- not empty, but nearly
	pagesLeft: number, -- of tonight, that this player has not found
	pages: number, -- of tonight
}
export type Objective = {
	id: string,
	text: string,
	value: string?, -- how much, or where
	icon: string,
	isUrgent: boolean,
	alert: string?, -- for the bar under the clock: something is wrong
	mark: string?, -- what is written over it in the world
}

local function roomsOf(numbers: { number }): string
	return if #numbers == 1 then `room {numbers[1]}` else `rooms {table.concat(numbers, ", ")}`
end

function Objectives.list(facts: Facts): { Objective }
	local list: { Objective } = {}
	if not facts.hasPower then
		table.insert(list, {
			id = "Power",
			text = "Reset the generator",
			value = "backroom",
			icon = "Bolt",
			isUrgent = true,
			alert = "No power. Reset the generator",
			mark = "Generator",
		})
	end
	if facts.isRearDoorOpen then
		table.insert(list, {
			id = "RearDoor",
			text = "Close the rear exit",
			value = "backroom",
			icon = "Warning",
			isUrgent = true,
			alert = "The rear exit is open. Close it",
			mark = "Rear exit",
		})
	end
	if facts.queue > 0 then
		table.insert(list, {
			id = "Register",
			text = "Register",
			value = `{facts.queue} waiting`,
			icon = "Barcode",
			isUrgent = not facts.hasCashier,
		})
	end
	local guests = facts.guests or 0
	if guests > 0 then
		table.insert(list, {
			id = "Coffee",
			text = "Coffee counter",
			value = `{guests} waiting`,
			icon = "Cup",
			isUrgent = true,
		})
	end
	if (facts.lodgers or 0) > 0 then
		table.insert(list, {
			id = "Motel",
			text = "Motel desk",
			value = `{facts.lodgers} waiting`,
			icon = "Bed",
			isUrgent = true,
			mark = "Motel desk",
		})
	end
	if facts.cars > 0 then
		table.insert(list, {
			id = "Pumps",
			text = "Pumps",
			value = `{facts.cars} waiting`,
			icon = "Cash",
			isUrgent = true,
			mark = "Car waiting",
		})
	end
	local calls, used = facts.calls or {}, facts.used or {}
	if #calls > 0 then
		table.insert(list, {
			id = "Towels",
			text = "Bring clean towels",
			value = roomsOf(calls),
			icon = "Bed",
			isUrgent = true,
		})
	end
	if facts.areCamerasDown then
		table.insert(list, {
			id = "Cameras",
			text = "Reset the cameras",
			value = "security",
			icon = "Camera",
			isUrgent = false,
			mark = "Cameras",
		})
	end
	if facts.emptyShelves > 0 then
		local count = facts.emptyShelves
		table.insert(list, {
			id = "Shelves",
			text = if count == 1 then "1 empty shelf" else `{count} empty shelves`,
			icon = "Box",
			isUrgent = false,
		})
	elseif facts.lowShelves > 0 then
		local count = facts.lowShelves
		table.insert(list, {
			id = "Shelves",
			text = if count == 1 then "1 shelf is nearly empty" else `{count} shelves nearly empty`,
			icon = "Box",
			isUrgent = false,
		})
	end
	if #used > 0 then
		table.insert(list, {
			id = "Rooms",
			text = "Change the linen",
			value = roomsOf(used),
			icon = "Bed",
			isUrgent = false,
		})
	end
	if facts.pagesLeft > 0 then
		table.insert(list, {
			id = "Pages",
			text = "Find tonight's pages",
			value = `{facts.pages - facts.pagesLeft} of {facts.pages}`,
			icon = "Page",
			isUrgent = false,
		})
	end
	return list
end

function Objectives.countUrgent(list: { Objective }): number
	local count = 0
	for _, objective in list do
		count += if objective.isUrgent then 1 else 0
	end
	return count
end

return Objectives
