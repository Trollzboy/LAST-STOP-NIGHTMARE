-- Who only looks like a regular tonight, and what is wrong with them. See Config/ImpostorConfig. Pure.
local Impostors = {}

export type Visit = { Name: string, At: number } -- At: how far through the night, 0 to 1

--[[
	Tonight's false regulars, in the order in which they come. `names` are all eight people. `random` returns a number
	from 0 to 1.
]]
function Impostors.tonight(config: any, night: number, names: { string }, random: () -> number): { Visit }
	if night < config.FromNight then
		return {}
	end
	local visits = {}
	local function add(name: string, from: number, to: number)
		table.insert(visits, { Name = name, At = from + (to - from) * random() })
	end
	local list = config.Nights[night]
	if list then
		for _, entry in list do
			add(entry.Name, entry.From, entry.To)
		end
	else
		local endless, left = config.Endless, table.clone(names)
		table.sort(left)
		local count = endless.Least + math.floor(random() * (endless.Most - endless.Least + 1))
		for _ = 1, math.min(count, endless.Most, #left) do
			local name = table.remove(left, 1 + math.floor(random() * #left) % #left) :: string
			add(name, endless.From, endless.To)
		end
	end
	table.sort(visits, function(a, b)
		return a.At < b.At
	end)
	return visits
end

-- What is wrong this time with whoever looks like this person. `times`: how often one has come before.
function Impostors.fake(config: any, name: string, times: number): any
	local fakes = config.Fakes[name]
	return fakes[times % #fakes + 1]
end

-- What each false regular of a night of the story may say at the counter, so that clients can have the voices ready.
function Impostors.lines(config: any, night: number): { { Name: string, Say: { string } } }
	local lines = {}
	for _, entry in config.Nights[night] or {} do
		for _, fake in config.Fakes[entry.Name] do
			table.insert(lines, { Name = entry.Name, Say = fake.Say })
		end
	end
	return lines
end

-- Takes one night off everybody's absence, at the start of a night. Returns who is not here tonight.
function Impostors.passNight(away: { [string]: number }): { [string]: boolean }
	local absent = {}
	for name, nights in table.clone(away) do
		if nights > 0 then
			absent[name] = true
		end
		away[name] = if nights > 1 then nights - 1 else nil
	end
	return absent
end

return Impostors
