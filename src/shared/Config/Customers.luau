--[[
	Customer archetypes. Add an entry here to add a customer; no other code is needed
	unless it does something no existing Behaviour does.

	Behaviour  module name in server/Behaviours
	Weight     how common, compared with others using the same Behaviour
	Patience   seconds of waiting before walking out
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
local function skin(r, g, b)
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
		Look = {
			Skin = { skin(224, 182, 148), skin(158, 110, 78) },
			Shirt = { skin(134, 60, 48), skin(72, 84, 68) },
			Pants = skin(54, 62, 84),
			Height = 1.05,
			Width = 1.0,
			Build = 0.25,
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
		Look = {
			Skin = { skin(240, 200, 170), skin(120, 82, 58), skin(196, 146, 110) },
			Shirt = { skin(120, 130, 150), skin(150, 136, 96), skin(96, 120, 104) },
			Pants = skin(84, 74, 64),
			Height = 0.97,
			Width = 0.95,
			Build = 0.4,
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
		Look = {
			Skin = { skin(214, 164, 126), skin(98, 66, 48) },
			Shirt = { skin(206, 196, 172), skin(104, 128, 156) },
			Pants = skin(120, 110, 96),
			Height = 1.0,
			Width = 0.9,
			Build = 0.5,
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
		Look = {
			Skin = { skin(226, 190, 164) },
			Shirt = { skin(112, 96, 70) },
			Pants = skin(70, 66, 60),
			Height = 0.96,
			Width = 0.95,
			Build = 0.35,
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
		Look = {
			Skin = { skin(206, 186, 172) },
			Shirt = { skin(86, 92, 104) },
			Pants = skin(58, 60, 68),
			Height = 1.0,
			Width = 0.88,
			Build = 0.45,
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
		WalkSpeed = 9,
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
		},
	},
})
