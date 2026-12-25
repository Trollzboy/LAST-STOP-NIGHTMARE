--[[
	Things the Night Director can do. The order does not matter.

	Cost        how much of the night's budget it uses
	FromHour    never before this in-game hour
	Weight      how often it is chosen, compared with the others
	Major       followed by a longer quiet spell
	MustHappenBy  the latest hour for it, unless something is in the way. A list: the first time, the second...
	MostTimes   how often it can happen in one night. Without it: any number
	Conflicts   never at the same time as these
	Warning     shown to everyone for Seconds before anything happens. Sound is what is heard with it: a name in
	            SoundConfig that fits the words
	Counterplay what players can do about it. The tests fail if either is missing.

	The code for each is the module of the same name in server/Events. NightConfig says which nights have which.
]]
return table.freeze({
	Events = {
		MissingStock = {
			Cost = 1,
			FromHour = 0.4,
			Weight = 3,
			Conflicts = {},
			Warning = { Text = "Something fell over in the store.", Sound = "Crash", Seconds = 3 },
			Counterplay = "Restock the empty shelves.",
		},
		CameraInterference = {
			Cost = 1,
			FromHour = 0.7,
			Weight = 3,
			Conflicts = { "Blackout" },
			Warning = { Text = "The cameras are losing signal.", Sound = "CamerasFail", Seconds = 4 },
			Counterplay = "Reset them at the security desk, or wait.",
		},
		UnlockedDoor = {
			Cost = 1.5,
			FromHour = 0.9,
			Weight = 3,
			Conflicts = {},
			Warning = { Text = "You hear a lock turn at the rear exit.", Sound = "Lock", Seconds = 3 },
			Counterplay = "Close the rear exit.",
		},
		DarkCar = {
			Cost = 1.5,
			FromHour = 1.2,
			Weight = 2,
			Conflicts = {},
			Warning = { Text = "A car is coming with its lights off.", Sound = "Warning", Seconds = 3 },
			Counterplay = "Do not fuel it. It will leave.",
		},
		Blackout = {
			Cost = 3,
			FromHour = 1.6,
			Weight = 2,
			Major = true,
			Conflicts = { "Attendant", "CameraInterference", "Keykeeper", "MeterWatcher", "PayphoneCarrier" },
			Warning = { Text = "The lights are failing.", Sound = "Warning", Seconds = 5 },
			Counterplay = "Reset the generator in the backroom.",
		},
		Attendant = {
			Cost = 4,
			FromHour = 2,
			Weight = 2,
			Major = true,
			MustHappenBy = 3.8, -- not later than this, unless a blackout is in the way
			Conflicts = { "Blackout", "Keykeeper", "MeterWatcher", "PayphoneCarrier" },
			Warning = { Text = "The birds outside have gone quiet.", Sound = "Hush", Seconds = 4 },
			Counterplay = "Hide before it sees you, or run out of its sight.",
		},
		-- The three creatures. Only one thing hunts at a time. See CreatureConfig
		PayphoneCarrier = {
			Cost = 2,
			FromHour = 1,
			Weight = 3,
			Major = true,
			MostTimes = 1,
			Conflicts = { "Attendant", "Blackout", "Keykeeper", "MeterWatcher" },
			Warning = { Text = "The payphone at the motel is ringing.", Sound = "PhoneRings", Seconds = 5 },
			Counterplay = "Do not run outside. Answer the payphone and he goes.",
		},
		Keykeeper = {
			Cost = 2.5,
			FromHour = 1.4,
			Weight = 3,
			Major = true,
			MostTimes = 1,
			Conflicts = { "Attendant", "Blackout", "MeterWatcher", "PayphoneCarrier" },
			Warning = { Text = "Keys are jingling over at the motel.", Sound = "KeyRing", Seconds = 5 },
			Counterplay = "Shut the doors, and slip past while he tries a lock.",
		},
		MeterWatcher = {
			Cost = 2.5,
			FromHour = 1.8,
			Weight = 3,
			Major = true,
			MostTimes = 1,
			Conflicts = { "Attendant", "Blackout", "CameraInterference", "Keykeeper", "PayphoneCarrier" },
			Warning = { Text = "Something hums in the wires.", Sound = "Warning", Seconds = 5 },
			Counterplay = "Flashlights off. Lure it away from the generator with a light.",
		},
	},

	Director = table.freeze({
		BudgetPerHourAtStart = 1.1, -- per in-game hour
		BudgetPerHourAtEnd = 3,
		ExtraPerPlayer = 0.13,
		ExtraPerThreat = 0.07,
		GapSeconds = 18, -- real seconds of quiet after any event
		MajorGapSeconds = 40,
		MostAtOnce = 2,
		LastHour = 5.6, -- nothing new after this
		ReplanSeconds = 25, -- picks something else if the plan is blocked this long
	}),
})
