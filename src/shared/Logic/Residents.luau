-- Who of the eight people is there tonight, and what they have to say. See Config/ResidentConfig. Pure.
local Residents = {}

--[[
	The names for a night. `random` returns a number from 0 to 1. It is only asked on nights without a list.
	Sorted, so that the same people are always in the same order.
]]
function Residents.tonight(config: any, night: number, random: () -> number): { string }
	local list = config.Nights[night]
	if list then
		return table.clone(list)
	end
	local names = {}
	for name in config.People do
		table.insert(names, name)
	end
	table.sort(names)
	while #names > config.Most do
		table.remove(names, 1 + math.floor(random() * #names) % #names)
	end
	return names
end

-- What a player can ask this person tonight, in order.
function Residents.topics(person: any, night: number): { any }
	local topics = {}
	for _, topic in person.Topics do
		if night >= (topic.FromNight or 1) then
			table.insert(topics, topic)
		end
	end
	return topics
end

-- How long one bubble needs to be read, or spoken.
function Residents.seconds(config: any, text: string): number
	return config.LineSeconds + #text * config.SecondsPerLetter
end

--[[
	Whether somebody at `distance` has just come back. Returns that, and whether they count as gone now.
	`isGone` is what it returned the last time, or true for somebody who was never there.
]]
function Residents.comesBack(greeting: any, isGone: boolean, distance: number): (boolean, boolean)
	if distance > greeting.Away then
		return false, true
	elseif isGone and distance < greeting.Near then
		return true, false
	end
	return false, isGone
end

-- How far along a leg of a walk somebody is, from 0 to 1.
function Residents.along(startedAt: number, seconds: number, now: number): number
	return math.clamp((now - startedAt) / math.max(seconds, 1e-3), 0, 1)
end

return Residents
