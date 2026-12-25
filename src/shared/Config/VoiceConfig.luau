--[[
	The voices of customers and residents. Roblox speaks the words of the speech bubbles while the game runs
	(AudioTextToSpeech), so there is nothing to record or to upload. See docs/SOUND.md.

	A voice:
	  Id      one of Roblox's voices: create.roblox.com/docs/audio/objects, "List of artificial voices"
	  Pitch   semitones higher or lower, -12 to 12
	  Speed   1 is normal, 0.5 to 2
	Every different line, voice, Pitch or Speed is made anew by Roblox and counts against PerMinute.
]]
return table.freeze({
	-- Kinds of people. Each customer keeps one voice for the whole visit. Few voices for each kind, so that a line
	-- that was made once can be used again.
	Kinds = table.freeze({
		Trucker = { Man = { { Id = 5 }, { Id = 3 } }, Woman = { { Id = 4 } } },
		Local = { Man = { { Id = 3 } }, Woman = { { Id = 4 } } },
		Traveler = { Man = { { Id = 1 } }, Woman = { { Id = 6 } } },
		Motorist = { Man = { { Id = 3 } }, Woman = { { Id = 4 } } },
	}),
	-- How much the same voice differs from one customer to the next. This is free: it is only played differently.
	Differs = { 0.95, 1.06 },
	-- Whoever wears one of these has a woman's voice. A driver cannot be seen, so it is one or the other.
	WomansHair = table.freeze({ BunHair = true, LongHair = true }),
	-- The same for the detailed bodies (People in Customers).
	Women = table.freeze({ TruckerC = true, LocalA = true, LocalC = true, TravelerA = true }),

	-- Characters of the story, who always sound the same.
	Characters = table.freeze({
		Earl = { Id = 3, Pitch = -2, Speed = 0.88 },
		Stranger = { Id = 1, Speed = 0.86 },
		Attendant = { Id = 5, Pitch = -5, Speed = 0.78 },
		Freed = { Id = 5, Pitch = -1, Speed = 0.9 }, -- the same man, when he is himself again
		-- The people of the motel and the coffee counter. See ResidentConfig.
		Arthur = { Id = 3, Pitch = -1, Speed = 0.84 },
		Tomasz = { Id = 5, Pitch = -3, Speed = 0.82 },
		Maren = { Id = 4, Pitch = -2, Speed = 0.92 },
		Ray = { Id = 3, Pitch = 1, Speed = 0.96 },
		Elena = { Id = 6, Pitch = -2, Speed = 0.82 },
		Briggs = { Id = 3, Pitch = -4, Speed = 0.76 },
		Sienna = { Id = 6, Pitch = 1, Speed = 0.94 },
		Dale = { Id = 5, Pitch = 0, Speed = 0.96 },
	}),

	Level = 3, -- dB. Louder or softer for all voices. At most 9
	Near = 9, -- studs with full loudness...
	Far = 48, -- ...and silent from here on
	MostLoss = 14, -- dB. Behind more wall than this nobody understands a word, so nothing is said

	--[[
		Each minute Roblox makes 6 lines for every player in the whole game, and one more. So each device may ask for 6. A line
		that could not be made is only shown, as before.
	]]
	PerMinute = 6,
	Close = 16, -- studs. Whoever is this close may use all of PerMinute...
	KeepForClose = 1, -- ...somebody further away has to leave this many...
	KeepForStory = 2, -- ...the regulars of the motel and the counter this many, because guests come first...
	KeepForNow = 3, -- ...and making common lines ready, while nobody speaks, has to leave this many
	Common = { "Greeting", "Thanks" }, -- in this order, after what tonight's guests will say
	MostKept = 80, -- lines in memory
	MostReady = 60, -- common lines are made only while fewer than this are in memory
	LateSeconds = 2.5, -- a voice that arrives later than this after its bubble stays silent
	GiveUpSeconds = 15, -- without an answer from Roblox
	RestSeconds = 60, -- after three failures in a row, and twice as long each time after that
	LongestRest = 600,
})
