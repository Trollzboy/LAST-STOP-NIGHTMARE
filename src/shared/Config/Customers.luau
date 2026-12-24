--[[
	Customer archetypes. Add an entry here to add a customer; no other code is needed
	unless it does something no existing Behaviour does.

	Behaviour  module name in server/Behaviours
	Weight     how common, compared with others using the same Behaviour
	Patience   seconds of waiting before walking out
	Lines      one is picked at random. {product} is replaced where noted.
]]
local function skin(r, g, b)
	return Color3.fromRGB(r, g, b)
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
		},
		Lines = {
			Greeting = { "Long haul tonight.", "Just these.", "Still nine hours to go." },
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
		},
		Lines = {
			Greeting = { "Evening.", "You're new here.", "Couldn't sleep." },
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
		},
		Lines = {
			Greeting = {
				"Is there a town near here?",
				"Hi. Just passing through.",
				"My phone lost signal miles ago.",
			},
			SoldOut = { "No {product} at all?", "Oh. I really wanted {product}." },
			Thanks = { "Thank you so much.", "Great. Back to it." },
			WalkOut = { "We have to get going.", "Is anyone even here?" },
			Refused = { "Excuse me? What did I do wrong?", "Okay, wow. We're leaving." },
		},
	},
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
