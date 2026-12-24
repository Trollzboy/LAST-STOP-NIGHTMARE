--[[
	How the story ends, and the words for it. Every text here can be rewritten without touching code.

	The endings, best first:
	  Truth    the last customer of Night 7 was served, and the crew had found PagesForTruth pages
	  Bad      this player let through at least BadFrom of everything that was not a person, over all seven nights
	  Escape   neither
]]
return table.freeze({
	LastNight = 7, -- of the story. Nights after it have no pages and do not count towards the ending
	PagesForTruth = 12, -- different pages, all the crew's put together
	-- Someone alone cannot catch those who only show on camera while they work: about 3 in 10 get through.
	BadFrom = 1 / 2,

	-- What the lobby says about the town: the first line whose share is not below what this player let through.
	Town = {
		{ Below = 0.1, Text = "Word from town: everyone is well." },
		{ Below = 0.3, Text = "Word from town: a few people seem unlike themselves." },
		{ Below = 1 / 2, Text = "Word from town: some people keep their backs turned." },
		{ Below = math.huge, Text = "Word from town: nobody has faced us all week." },
	},

	Endings = {
		Truth = {
			Title = "The truth",
			Lines = {
				"WALTER HALE. OUT: 6:00 AM.",
				"He thanks you by name. For once, you do not mind.",
				"Behind you the lights go off by themselves, one after another. They never come back on.",
				"There is no Highway 9 on any map. Nobody needs it now.",
			},
		},
		Bad = {
			Title = "Home",
			Lines = {
				"6:00 AM. You clock out and drive into town.",
				"The streets are full. Everyone is standing very still.",
				"Everyone is facing away from you.",
				"You let them in. You even gave them change.",
			},
		},
		Escape = {
			Title = "Escape",
			Lines = {
				"6:00 AM. You clock out. The card prints your name.",
				"You drive east until the sun is in your eyes. Nobody follows.",
				"Before you reach the new road, the job ad is up again.",
				"Someone will have to keep the counter tonight.",
			},
		},
	},

	-- The last customer of Night 7.
	Finale = table.freeze({
		DarkSeconds = 3, -- the power goes off once, and comes back with him at the counter
		LongestSeconds = 170, -- the night ends by then, whatever happens
		Notice = "It is 6 AM. Someone is at the register",
		Item = "A time card, 3 Nov 1989",
		Ask = "He holds out his time card",
		Button = "Clock him out",
		-- Said one after another while he waits.
		Lines = {
			"Is it six already?",
			"The clock will not take my card.",
			"It needs another clerk's hand.",
			"Please. I would like to go home.",
		},
		Thanks = { "Thank you.", "I can see the road from here." }, -- he was let go
		Unknown = "You do not know who I am.", -- served, but the crew has not found enough pages
		Refused = "Then I will see you tomorrow night.",
	}),
})
