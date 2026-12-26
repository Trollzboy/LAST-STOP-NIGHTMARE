--[[
	Which voice a customer has: one that fits what they look like, and the same for everybody who hears it.
	It knows nothing about anomalies, so a voice cannot give one away. Pure.
]]
local VoiceCast = {}

export type Voice = {
	id: string,
	pitch: number,
	speed: number,
	differs: number, -- how fast it is played, which makes this customer's voice a little their own
}

local function make(voice: any, differs: number): Voice
	return { id = tostring(voice.Id), pitch = voice.Pitch or 0, speed = voice.Speed or 1, differs = differs }
end

local function isWoman(config: any, pieces: { string }?, seed: number): boolean
	if not pieces then
		return seed % 2 == 0
	end
	for _, name in pieces do
		if config.WomansHair[name] or config.Women[name] then
			return true
		end
	end
	return false
end

--[[
	  style    a name in Kinds or Characters
	  pieces   what they wear, or whose body they have, or nil if they cannot be seen
	  seed     a whole number that is different for each customer
	Returns nil for somebody without a voice.
]]
function VoiceCast.of(config: any, style: string, pieces: { string }?, seed: number): Voice?
	local character = config.Characters[style]
	if character then
		return make(character, 1)
	end
	local kind = config.Kinds[style]
	if not kind then
		return nil
	end
	local list = isWoman(config, pieces, seed) and kind.Woman or kind.Man
	local from, to = config.Differs[1], config.Differs[2]
	return make(list[seed // 2 % #list + 1], from + (to - from) * (seed * 37 % 100) / 100)
end

-- What makes one spoken line different from another for Roblox.
function VoiceCast.key(voice: Voice, text: string): string
	return `{voice.id}|{voice.pitch}|{voice.speed}|{text}`
end

type Line = { voice: Voice, text: string }

-- A list that leaves out what is in it already, and texts with a gap such as {product}.
local function newList(): ({ Line }, (any, { string }?) -> ())
	local list, isIn = {}, {}
	return list,
		function(voice: any, texts: { string }?)
			local made = make(voice, 1)
			for _, text in texts or {} do
				local key = VoiceCast.key(made, text)
				if not isIn[key] and not text:find("{", 1, true) then
					isIn[key] = true
					table.insert(list, { voice = made, text = text })
				end
			end
		end
end

--[[
	The lines worth making before anybody says them: those that many customers say, in every voice they could have.
	The most frequent customers come first.
]]
function VoiceCast.common(config: any, customers: any): { Line }
	local list, add = newList()
	local styles = {}
	for style in config.Kinds do
		table.insert(styles, style)
	end
	table.sort(styles, function(a, b)
		local often, other = customers[a].Weight, customers[b].Weight
		return if often == other then a < b else often > other
	end)
	for _, name in config.Common do
		for _, style in styles do
			local kind = config.Kinds[style]
			for _, voices in { kind.Man or {}, kind.Woman or {} } do
				for _, voice in voices do
					add(voice, customers[style].Lines[name])
				end
			end
		end
	end
	return list
end

-- What the guests of a night will say, and the false regulars (`fakes`: Impostors.lines). It is part of the story, so it
-- has to be ready.
function VoiceCast.story(
	config: any,
	customers: any,
	night: any,
	finale: any,
	fakes: { { Name: string, Say: { string } } }?
): { Line }
	local list, add = newList()
	local characters = config.Characters
	for _, guest in night.Guests or {} do
		local customer, voice = customers[guest.Name], characters[guest.Name]
		add(voice, customer.Story)
		add(voice, customer.Lines.Thanks)
		add(voice, customer.Lines.Refused)
	end
	for _, fake in fakes or {} do
		add(characters[fake.Name], fake.Say)
	end
	if night.Finale then
		add(characters.Attendant, finale.Lines)
		add(characters.Freed, finale.Thanks)
		add(characters.Attendant, { finale.Unknown, finale.Refused })
	end
	return list
end

--[[
	What the people of the motel and the counter may say tonight. First what they say without being asked, then what
	they will say at the counter, which is certain, then the first question to each of them, then the second...
	  people   ResidentConfig.People
	  names    who is there
	  topics   Residents.topics
	  counter  what each of them says at the counter tonight, by name
]]
function VoiceCast.residents(
	config: any,
	people: any,
	names: { string },
	night: number,
	topics: any,
	counter: { [string]: { string } }?
): { Line }
	local list, add = newList()
	local most = 0
	local asks = {}
	for i, name in names do
		add(config.Characters[name], { people[name].Greets })
		asks[i] = topics(people[name], night)
		most = math.max(most, #asks[i])
	end
	for _, name in names do
		add(config.Characters[name], counter and counter[name])
	end
	for number = 1, most do
		for i, name in names do
			local topic = asks[i][number]
			add(config.Characters[name], topic and topic.Say)
		end
	end
	return list
end

return VoiceCast
