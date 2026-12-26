-- Who of the eight people is there tonight, and what they have to say. See Config/ResidentConfig. Pure.
local Residents = {}

-- What everybody calls them: "Arthur" for "Arthur, night clerk".
function Residents.shortName(person: any): string
	return person.Called:match("^[^,]+")
end

--[[
	The names for a night. `random` returns a number from 0 to 1. It is only asked on nights without a list.
	Sorted, so that the same people are always in the same order. Whoever is in `absent` stays away, and nobody comes
	in their place on a night with a list.
]]
function Residents.tonight(
	config: any,
	night: number,
	random: () -> number,
	absent: { [string]: boolean }?
): { string }
	local isAbsent = absent or {}
	local list = config.Nights[night]
	local names = {}
	for _, name in list or {} do
		if not isAbsent[name] then
			table.insert(names, name)
		end
	end
	if list then
		return names
	end
	for name in config.People do
		if not isAbsent[name] then
			table.insert(names, name)
		end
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

-- How far through the night each of `count` people comes to the counter, one after another.
function Residents.errandTimes(config: any, count: number, random: () -> number): { number }
	local errands, times = config.Errands, {}
	for i = 1, count do
		local middle = errands.From + (errands.To - errands.From) * (i - 0.5) / count
		times[i] = middle + (random() * 2 - 1) * errands.Vary
	end
	return times
end

-- What somebody says in the store with this errand, if they are served.
function Residents.counterLines(person: any, errand: number, customer: any): { string }
	local lines = table.clone(person.Errands[errand].Say)
	return table.move(customer.Lines.Thanks, 1, #customer.Lines.Thanks, #lines + 1, lines)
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
