--[[
	Customer archetypes. Add an entry here to add a customer; no other code is needed
	unless it does something no existing Behaviour does.

	Behaviour  module name in server/Behaviours
	Weight     how common, compared with others using the same Behaviour
	Patience   seconds of waiting before walking out
	People     who they can be: one of these is picked for each visit. The names are bodies in CastManifest, modelled in
	           tools/props/customers.py. The colours are those of the plain limbs, for players who see no detailed bodies
	Lines      one is picked at random. {product} is replaced where noted. Order...: at the coffee counter.
	           Room...: at the motel; {room} is a number as a word

	Shoppers who are not guests of the story sometimes go to the coffee counter (Behaviours/Diner) or take a room at
	the motel (Behaviours/Lodger) instead.

	Guests come only when NightConfig says so, never by chance. They also have
	Case       what they are: { category = "Normal" } or { category = "Anomalous" }, which then breaks no rule
	Story      what they say at the counter, in order, before they put anything on it

	Regulars are guests who live here (IsRegular): each comes once every night they are there, from their own place.
	What they buy and say there is in ResidentConfig.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function regular(customer: any): any
	customer.Behaviour = "Shopper"
	customer.Weight = 0
	customer.Case = { category = "Normal" }
	customer.IsRegular = true
	return customer
end

return table.freeze({
	Trucker = {
		Behaviour = "Shopper",
		Weight = 3,
		Patience = 75,
		WalkSpeed = 10,
		Items = { 2, 4 },
		CardChance = 0.3,
		People = {
			TruckerA = { Skin = rgb(106, 72, 52), Shirt = rgb(150, 112, 70), Pants = rgb(52, 62, 84) },
			TruckerB = { Skin = rgb(216, 166, 142), Shirt = rgb(74, 86, 72), Pants = rgb(70, 84, 106) },
			TruckerC = { Skin = rgb(186, 136, 106), Shirt = rgb(82, 104, 134), Pants = rgb(112, 92, 66) },
		},
		Lines = {
			Greeting = { "Long haul tonight.", "Just these.", "Still nine hours to go." },
			OrderCup = { "Coffee. Black." },
			OrderPie = { "Slice of that pie." },
			OrderBoth = { "Coffee and a slice. Long way yet." },
			RoomAsk = { "A bed. {room}, if it is free.", "{room} again. Just till it clears." },
			RoomAny = { "A bed. Any door you got." },
			RoomWrong = { "I said {room}." },
			Towels = { "Good. The others were damp." },
			RoomOut = { "Key is on the bed. Back to it." },
			SoldOut = { "No {product}? Figures.", "Out of {product}, huh." },
			Thanks = { "Drive safe. Well, you know.", "Appreciate it." },
			WalkOut = { "I got a schedule to keep.", "Forget it." },
			Refused = { "You serious? I just wanted a coffee.", "What did I do?" },
		},
	},
	Local = {
		Behaviour = "Shopper",
		Weight = 4,
		Patience = 90,
		WalkSpeed = 9,
		Items = { 1, 3 },
		CardChance = 0.4,
		People = {
			LocalA = { Skin = rgb(222, 180, 158), Shirt = rgb(176, 134, 58), Pants = rgb(92, 72, 62) },
			LocalB = { Skin = rgb(206, 160, 126), Shirt = rgb(122, 126, 132), Pants = rgb(132, 112, 82) },
			LocalC = { Skin = rgb(124, 84, 62), Shirt = rgb(62, 58, 68), Pants = rgb(62, 116, 118) },
			LocalD = { Skin = rgb(222, 172, 146), Shirt = rgb(64, 86, 70), Pants = rgb(84, 74, 62) },
		},
		Lines = {
			Greeting = { "Evening.", "You're new here.", "Couldn't sleep." },
			OrderCup = { "Just a coffee, please." },
			OrderPie = { "I'll have the pie." },
			OrderBoth = { "The usual. Coffee and pie." },
			RoomAsk = { "{room}, please. Mine has no heat.", "Is {room} free tonight?" },
			RoomAny = { "Any room. It is late." },
			RoomWrong = { "No, {room}. I always have {room}." },
			Towels = { "Oh, thank you, dear." },
			RoomOut = { "I could not sleep there either." },
			SoldOut = { "You're out of {product}.", "They always had {product} before." },
			Thanks = { "Night, then.", "Same time tomorrow." },
			WalkOut = { "I'll come back in daylight.", "Nobody's working here." },
			Refused = { "I've been coming here for years!", "Well. I never." },
		},
	},
	Traveler = {
		Behaviour = "Shopper",
		Weight = 3,
		Patience = 65,
		WalkSpeed = 11,
		Items = { 2, 3 },
		CardChance = 0.8,
		People = {
			TravelerA = { Skin = rgb(232, 190, 168), Shirt = rgb(126, 156, 178), Pants = rgb(46, 48, 58) },
			TravelerB = { Skin = rgb(134, 92, 66), Shirt = rgb(206, 192, 160), Pants = rgb(44, 48, 60) },
			TravelerC = { Skin = rgb(168, 116, 84), Shirt = rgb(88, 88, 98), Pants = rgb(60, 60, 70) },
		},
		Lines = {
			Greeting = {
				"Is there a town near here?",
				"Hi. Just passing through.",
				"My phone lost signal miles ago.",
			},
			OrderCup = { "Could I get a coffee?" },
			OrderPie = { "Is that pie? One slice, please." },
			OrderBoth = { "Coffee and pie, please. I'm starving." },
			RoomAsk = { "Hi. Could we have room {room}?", "A room, please. Is {room} free?" },
			RoomAny = { "Any room at all, please." },
			RoomWrong = { "Sorry, I asked for {room}." },
			Towels = { "Thank you. You're a lifesaver." },
			RoomOut = { "Thanks. The bed was fine." },
			SoldOut = { "No {product} at all?", "Oh. I really wanted {product}." },
			Thanks = { "Thank you so much.", "Great. Back to it." },
			WalkOut = { "We have to get going.", "Is anyone even here?" },
			Refused = { "Excuse me? What did I do wrong?", "Okay, wow. We're leaving." },
		},
	},
	-- Night 4. An ordinary old man who has not noticed how much time has passed.
	Earl = {
		Behaviour = "Shopper",
		Weight = 0,
		Patience = 150,
		WalkSpeed = 7,
		Items = { 2, 3 },
		CardChance = 0,
		Case = { category = "Normal" },
		People = {
			Earl = { Skin = rgb(224, 184, 160), Shirt = rgb(112, 94, 66), Pants = rgb(74, 68, 58) },
		},
		Story = {
			"Evening. Walt not in tonight?",
			"They are closing the highway, did you hear?",
			"I asked him, Walt, who will stop here then?",
			"The lost ones, Earl, he said. The lost ones will.",
		},
		Lines = {
			SoldOut = { "No {product}? Walt always has {product}." },
			Thanks = { "Tell Walt that Earl came by." },
			WalkOut = { "I will come back when Walt is in." },
			Refused = { "Walt will hear about this." },
		},
	},
	-- Night 6. Breaks no rule, and asks not to be served. Refusing is right.
	Stranger = {
		Behaviour = "Shopper",
		Weight = 0,
		Patience = 150,
		WalkSpeed = 8,
		Items = { 1, 2 },
		CardChance = 0,
		Case = { category = "Anomalous" },
		People = {
			Stranger = { Skin = rgb(202, 170, 152), Shirt = rgb(88, 94, 106), Pants = rgb(56, 58, 66) },
		},
		Story = {
			"I am going to put these on the counter.",
			"Please do not sell them to me.",
			"If you do, I can drive on to the town.",
			"Please.",
		},
		Lines = {
			SoldOut = { "Good. That is good." },
			Thanks = { "Oh. Oh no." },
			WalkOut = { "Good. Nobody came." },
			Refused = { "Thank you." },
		},
	},
	-- The regulars. Who they are, where they come from and what they want is in ResidentConfig.
	Arthur = regular({
		WalkSpeed = 7,
		Patience = 130,
		CardChance = 0,
		Lines = {
			SoldOut = { "No {product}. The guests will ask." },
			Thanks = { "Good night. Call if you need a room." },
			WalkOut = { "I have to be at the desk." },
			Refused = { "Nineteen years, and now this." },
		},
	}),
	Tomasz = regular({
		WalkSpeed = 8,
		Patience = 140,
		CardChance = 0.2,
		Lines = {
			SoldOut = { "No {product}. It is the storm." },
			Thanks = { "Good. Now I wait." },
			WalkOut = { "I will wait at the counter." },
			Refused = { "I only wait here. I do nothing." },
		},
	}),
	Maren = regular({
		WalkSpeed = 6.5,
		Patience = 120,
		CardChance = 0,
		Lines = {
			SoldOut = { "Out of {product}, hon? Since when?" },
			Thanks = { "Thanks, hon." },
			WalkOut = { "I cannot leave the pot on, hon." },
			Refused = { "You know me, hon. You know me." },
		},
	}),
	Ray = regular({
		WalkSpeed = 9,
		Patience = 120,
		CardChance = 0,
		Lines = {
			SoldOut = { "No {product}. I had some. Somewhere." },
			Thanks = { "Put it in the book." },
			WalkOut = { "Something is running out there." },
			Refused = { "Then fix it yourself." },
		},
	}),
	Elena = regular({
		WalkSpeed = 4.2,
		Patience = 150,
		CardChance = 0,
		Lines = {
			SoldOut = { "No {product}? They will notice." },
			Thanks = { "Quietly now." },
			WalkOut = { "I hear a door." },
			Refused = { "Please. Not so loud." },
		},
	}),
	Briggs = regular({
		WalkSpeed = 6,
		Patience = 160,
		CardChance = 0,
		Lines = {
			SoldOut = { "No {product}. It is all right." },
			Thanks = { "Thank you. Keep the light on." },
			WalkOut = { "Another night, then." },
			Refused = { "That is what they said to him." },
		},
	}),
	Sienna = regular({
		WalkSpeed = 10,
		Patience = 110,
		CardChance = 0.9,
		Lines = {
			SoldOut = { "No {product}? Of course not." },
			Thanks = { "Okay. Thanks. Ten minutes." },
			WalkOut = { "I think that's my truck." },
			Refused = { "I just want to go home." },
		},
	}),
	Dale = regular({
		WalkSpeed = 8,
		Patience = 120,
		CardChance = 0.3,
		Lines = {
			SoldOut = { "No {product}. Long night, then." },
			Thanks = { "Watch the lot for me." },
			WalkOut = { "Got a call. Maybe." },
			Refused = { "I'm on your side, you know." },
		},
	}),
	Motorist = {
		Behaviour = "Driver",
		Weight = 1,
		Patience = 80,
		Lines = {
			Greeting = {
				"{gallons} gallons, please.",
				"Give me {gallons} gallons.",
				"{gallons} gallons should do it.",
			},
			Thanks = { "Thanks.", "Have a quiet night." },
			WalkOut = { "I'll try the next one.", "Hello? Forget it." },
			-- With a broken car. See RepairConfig
			FaultBattery = { "My lights are going. Can you look?", "It barely turned over. Can you look?" },
			FaultTyre = { "It pulls to one side. Can you look?", "I hit something back there. Can you look?" },
			FaultOil = { "The red light came on. Can you look?", "It smells hot. Can you look?" },
			Repaired = {
				"You saved my night.",
				"Listen to that. Thank you.",
				"I did not want to walk. Thanks.",
			},
			StillBroken = { "I'll try to make it to town.", "I'll risk it. Hello? Anyone?" },
		},
	},
})
