--[[
	The Handbook's rules of normal behaviour, and the customers who break them.

	A customer is Normal, Suspicious or Anomalous. Which one is known only to the server.
	  Anomalous   breaks exactly one rule. The rule's Id is also the name of the "tell".
	  Suspicious  has an odd habit but breaks no rule. Reporting them is a mistake.
	Players report a rule by its position in Rules, so the order here is the order they see.
	A rule with Regulars is broken only by the false regulars (ImpostorConfig), never by strangers.
]]
return table.freeze({
	Rules = {
		{
			Id = "NoSteps",
			Title = "Customers walk",
			Detail = "You can see their legs move. Nobody slides across the floor.",
			Missed = "slid across the floor without taking a step",
		},
		{
			Id = "FacesAway",
			Title = "Customers face you at the counter",
			Detail = "People look at the person serving them. They never wait with their back to you.",
			Missed = "waited with its back to you",
		},
		{
			Id = "KnowsName",
			Title = "Customers do not know your name",
			Detail = "You wear no name tag. Nobody who walks in should say your name.",
			Missed = "knew your name",
		},
		{
			Id = "WrongOnCamera",
			Title = "Customers look the same on camera",
			Detail = "Compare them with the monitors in the security room. A person is never just a black shape.",
			Missed = "was a black shape on the cameras",
			CameraOnly = true, -- harder, so it is never the first one of a shift
		},
		{
			Id = "NotThem",
			Title = "People you know do not change",
			Detail = "The regulars have their habits, every night. And nobody is in two places at once.",
			Missed = "only looked like somebody you know",
			Regulars = true,
		},
	},

	-- What a KnowsName anomaly says. {name} is a player's name.
	KnowingLines = {
		"Good evening, {name}.",
		"You look tired, {name}.",
		"{name}. They said you'd be here.",
		"Don't work too late, {name}.",
	},

	Habits = {
		{ Id = "Lingers", ExtraBrowseSeconds = { 6, 11 }, Lines = { "Hmm.", "I'm just looking.", "..." } },
		{
			Id = "Mutters",
			Lines = {
				"Is the back door locked?",
				"You didn't see me here.",
				"Keep the lights on tonight.",
				"I don't like the trees out there.",
			},
		},
	},

	Casting = table.freeze({
		OpeningNormals = 3, -- the first customers are always normal, to show what normal looks like
		AnomalousAtStart = 0.2, -- chance per customer at midnight...
		AnomalousAtEnd = 0.34, -- ...and at 6 AM
		Suspicious = 0.16,
		MostInARow = 2, -- anomalies back to back
		LongestQuiet = 6, -- after this many others in a row, the next is an anomaly
	}),

	-- Threat is hidden. The Night Director turns it into more and worse events. 0 to Max.
	Threat = table.freeze({
		Max = 10,
		ServedAnomaly = 2,
		WrongRule = 1,
		Reported = -1,
		OpenDoorIgnored = 2,
		FueledDarkCar = 3,
	}),
})
