--[[
	The nights, in order. Surviving one unlocks the next. The last entry is the endless night, for after the story.

	Title     shown in the lobby and when the night begins
	Minutes   real minutes from midnight to 6 AM. A night pays its share of a full 18 minutes
	Blurb     what is new, in one line
	Rules     how many of AnomalyConfig.Rules are in force, counted from the first
	Events    which events can happen, each with changes to its entry in EventConfig. Without it: all of them
	Budget    how much the Night Director may do, compared with a full night. Shorter nights need less
	Casting   changes to AnomalyConfig.Casting
	Doubles   the cameras can show the person watching them, somewhere they are not:
	          Chance each time they switch camera; First: this camera shows it the first time
	Guests    customers who come once: a name in Config/Customers, and how far through the night, 0 to 1
	Finale    the night does not end at 6 AM until the last customer has been dealt with. See StoryConfig

	docs/STORY.md says what each night is for.
]]
return table.freeze({
	{
		Title = "Training",
		Minutes = 10,
		Blurb = "Two rules to learn. Take your time",
		Rules = 2,
		Events = {},
	},
	{
		Title = "Small things",
		Minutes = 10,
		Blurb = "Two more rules. Watch the rear exit",
		Rules = 4,
		Events = { MissingStock = {}, UnlockedDoor = {} },
		Budget = 0.45,
	},
	{
		Title = "Camera four",
		Minutes = 12,
		Blurb = "Do not trust everything on the cameras",
		Rules = 4,
		Events = {
			MissingStock = {},
			UnlockedDoor = {},
			CameraInterference = {},
			DarkCar = {},
			Attendant = { FromHour = 4, MustHappenBy = 4.4, MostTimes = 1 },
		},
		Budget = 0.6,
		Doubles = { Chance = 0.3, First = 4 },
	},
	{
		Title = "Old customers",
		Minutes = 14,
		Blurb = "Someone remembers 1989. Someone only pretends",
		Rules = 5,
		Events = {
			MissingStock = {},
			UnlockedDoor = {},
			CameraInterference = {},
			DarkCar = {},
			Blackout = { MustHappenBy = 2.4 },
			Attendant = { MostTimes = 1 },
			PayphoneCarrier = { MustHappenBy = 4.8 },
		},
		Budget = 0.8,
		Doubles = { Chance = 0.12 },
		Guests = { { Name = "Earl", At = 0.3 } },
	},
	{
		Title = "He comes in",
		Minutes = 16,
		Blurb = "He is early tonight, and he will be back",
		Rules = 5,
		Events = {
			MissingStock = {},
			UnlockedDoor = {},
			CameraInterference = {},
			DarkCar = {},
			Blackout = {},
			Attendant = { FromHour = 1.2, MustHappenBy = { 1.7, 4.2 }, MostTimes = 2 },
			Keykeeper = { MustHappenBy = 3 },
			PayphoneCarrier = {},
		},
		Budget = 1,
		Doubles = { Chance = 0.12 },
	},
	{
		Title = "The last page",
		Minutes = 18,
		Blurb = "Listen to what they ask you for",
		Rules = 5,
		Events = {
			MissingStock = {},
			UnlockedDoor = {},
			CameraInterference = {},
			DarkCar = {},
			Blackout = {},
			Attendant = {},
			PayphoneCarrier = {},
			Keykeeper = {},
			MeterWatcher = { MustHappenBy = 2.6 },
		},
		Budget = 1.1,
		Doubles = { Chance = 0.12 },
		Guests = { { Name = "Stranger", At = 0.55 } },
	},
	{
		Title = "Last stop",
		Minutes = 18,
		Blurb = "Everything at once. Someone wants to clock out",
		Rules = 5,
		Events = {
			MissingStock = {},
			UnlockedDoor = {},
			CameraInterference = {},
			DarkCar = {},
			Blackout = { MustHappenBy = 2.6 },
			Attendant = { FromHour = 1.4, MustHappenBy = { 1.9, 4.4 } },
			PayphoneCarrier = {},
			Keykeeper = { MustHappenBy = 3.3 },
			MeterWatcher = {},
		},
		Budget = 1.2,
		Casting = { AnomalousAtStart = 0.24, AnomalousAtEnd = 0.38 },
		Doubles = { Chance = 0.12 },
		Finale = true,
	},
	{
		Title = "Endless night",
		Minutes = 18,
		Blurb = "The night shift goes on. Everything can happen",
		Rules = 5,
		Doubles = { Chance = 0.12 },
	},
})
