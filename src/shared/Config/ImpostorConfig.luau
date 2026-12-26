--[[
	The false regulars: somebody who only looks like one of the eight people of ResidentConfig. It comes in from the road,
	buys something and wants to be served. Rule 5 of the Handbook is about them. See docs/IMPOSTORS.md.

	How players can tell, from the surest to the hardest:
	  the real one is at their own place at the same time, or has been to the counter already
	  it comes from the road, and regulars never do
	  exactly one thing about it is wrong: see Fakes. What is right is in Known, which the Handbook prints

	Fakes, by name of the person, by turns:
	  Wants, Say   what it buys and says at the counter, as in ResidentConfig.Errands
	  Wrong        what gave it away, for the results: "One was not Arthur. It ..."
	  Delay        seconds before it says anything, instead of the person's own
	  WalkSpeed    studs a second, instead of the person's own
	  Tips         holds the cup at a slant
	  Silent       its radio does not answer steps
]]
local Known = {
	Arthur = "Buys noodles, batteries, milk or candy. Room 14 is taken, he says. Always.",
	Tomasz = "Buys coffee, jerky, water or chips. Waits for the storm to end.",
	Maren = "Buys milk, coffee or candy. Calls everybody hon. Never spills a drop.",
	Ray = "Buys oil, batteries or soda. Bay 3 is sealed.",
	Elena = "Buys water, milk or candy. Small, slow steps. Never wakes a guest.",
	Briggs = "Buys candy or noodles. Is silent for five seconds before every answer.",
	Sienna = "Buys water, chips or batteries. Her tow truck is always ten minutes away.",
	Dale = "Buys oil, soda, jerky or coffee. His radio crackles when you walk.",
}

local Fakes = {
	Arthur = {
		{
			Wants = { "Noodles", "Batteries" },
			Say = { "Fourteen is empty. It always was.", "I gave the key away tonight." },
			Wrong = "said that Room 14 is empty",
		},
		{
			Wants = { "Soda", "Chips" },
			Say = { "Soda and chips. The guests are up late.", "All of them. You should come." },
			Wrong = "bought soda and chips",
		},
	},
	Tomasz = {
		{
			Wants = { "Milk", "Candy" },
			Say = { "Milk. I always take milk.", "You remember." },
			Wrong = "bought milk and candy",
		},
		{
			Wants = { "Coffee", "Jerky" },
			Say = { "The storm is over. I go home now.", "You can come with me." },
			Wrong = "said that the storm is over",
		},
	},
	Maren = {
		{
			Wants = { "Milk" },
			Say = { "Just milk, hon.", "Never mind the floor. I spill a little." },
			Wrong = "spilled from the cup",
			Tips = true,
		},
		{
			Wants = { "Coffee", "Candy" },
			Say = { "Good evening. One coffee, please.", "I do not think we have met." },
			Wrong = "did not call anybody hon",
		},
	},
	Ray = {
		{
			Wants = { "MotorOil" },
			Say = { "Oil. For Bay 3. I was in there just now.", "The door is open. Come and see." },
			Wrong = "said that Bay 3 is open",
		},
		{
			Wants = { "Milk", "Noodles" },
			Say = { "Milk. And noodles.", "My hands are clean now." },
			Wrong = "bought milk and noodles",
		},
	},
	Elena = {
		{
			Wants = { "Water" },
			Say = { "Water, for the mats.", "Quickly, please. Quickly." },
			Wrong = "hurried",
			WalkSpeed = 10,
		},
		{
			Wants = { "Milk", "Candy" },
			Say = { "Are the guests still asleep?", "I will wake them. Every one of them." },
			Wrong = "wanted to wake the guests",
		},
	},
	Briggs = {
		{
			Wants = { "Candy" },
			Say = { "This one, please. How much is it?", "I am in no hurry. Are you?" },
			Wrong = "answered at once",
			Delay = 0,
		},
		{
			Wants = { "Jerky", "Soda" },
			Say = { "Jerky and a soda.", "I am so hungry. I am always so hungry." },
			Wrong = "bought jerky and soda",
		},
	},
	Sienna = {
		{
			Wants = { "Water", "Chips" },
			Say = { "The truck came. I am home already.", "It is so warm here." },
			Wrong = "said that the tow truck came",
		},
		{
			Wants = { "Milk", "Candy" },
			Say = { "Milk and candy. I have so much time.", "I could stay all night." },
			Wrong = "bought milk and candy",
		},
	},
	Dale = {
		{
			Wants = { "MotorOil", "Soda" },
			Say = { "Listen. Not a sound.", "I turned it off. It was calling you." },
			Wrong = "had a silent radio",
			Silent = true,
		},
		{
			Wants = { "Milk", "Noodles" },
			Say = { "Milk and noodles. I sold the truck.", "I walk now. It is not far." },
			Wrong = "bought milk and noodles",
		},
	},
}

return table.freeze({
	Rule = "NotThem", -- its Id in AnomalyConfig.Rules
	FromNight = 4, -- before that, the Handbook does not mention them and none come

	-- Who only seems to come, by night, and in which part of it, 0 to 1. The first is easy: Mr. Briggs sits in plain
	-- sight. The last two are not: Maren is not here on Night 6. A night without a list, after the story, has some by
	-- chance. The last night of the story has none, because none of the real ones is there.
	Nights = {
		[4] = { { Name = "Briggs", From = 0.36, To = 0.62 } },
		[5] = { { Name = "Elena", From = 0.25, To = 0.8 } },
		[6] = { { Name = "Arthur", From = 0.12, To = 0.5 }, { Name = "Maren", From = 0.6, To = 0.8 } },
		[7] = {},
	},
	Endless = { Least = 1, Most = 2, From = 0.15, To = 0.8 },

	Fakes = Fakes,
	Known = Known,

	-- Served, it goes to the real one and stands beside them. As soon as nobody looks at the two, both are gone. While
	-- somebody keeps looking it can do nothing, and gives up after a while.
	Beside = 4, -- studs from them
	StandsSeconds = 40,
	UnseenSeconds = 1.5,
	NoticeSeconds = 12, -- until the crew hears that somebody is missing

	-- For how many of the next nights a regular stays away: after being refused or reported, and after being taken.
	Away = { Hurt = 2, Taken = 2 },

	Caught = { "Almost.", "I will practice.", "What was it? What did I do wrong?" }, -- refused or reported
	Served = {
		"You did not even look.",
		"Thank you. Now I know the way.",
		"Good. They will not need it now.",
	},
	Watched = { "You are still looking.", "Another night, then." }, -- it gives up
})
