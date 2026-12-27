--[[
	Quiet scares: small things that may have been nothing. They are only on one player's screen, never touch the
	work, and never look or sound like a rule in AnomalyConfig, an event or the Attendant. A crew may see
	different things, and argue about it. docs/ATMOSPHERE.md explains each kind.

	When one may happen:
	  FirstAfter   seconds of quiet work before the first one
	  Gap          seconds between two, by chance. Shorter as the night goes on (Later) and alone (Alone)
	  AfterAlert   seconds without one after any warning, and AfterDanger after a blackout or the Attendant
	  LastHour     none after it: the dawn belongs to the end of the shift
	Nights has the most there can be in one night, and which kinds. With Most = 0 there are none.
]]
return table.freeze({
	FirstAfter = 40,
	Gap = { 80, 165 },
	Later = 0.7,
	Alone = 0.8,
	TryAgain = 12, -- when nothing fits, or nobody noticed
	AfterAlert = 14,
	AfterDanger = 45,
	LastHour = 5.6,

	Nights = {
		{ Most = 6, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure" } },
		{ Most = 6, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved" } },
		{ Most = 7, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer" } },
		{ Most = 7, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer" } },
		{ Most = 8, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer", "Follower" } },
		{ Most = 9, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer", "Follower" } },
		{ Most = 9, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer", "Follower" } },
		{ Most = 9, Kinds = { "Sound", "Steps", "Lamp", "Door", "Figure", "Moved", "Passer", "Follower" } },
	},

	-- Weight: how likely, compared with the others. Again: seconds before the same kind may come back.
	Kinds = {
		Sound = { Weight = 2, Again = 130 },
		Steps = { Weight = 2, Again = 190 },
		Lamp = { Weight = 1.5, Again = 200 },
		Door = { Weight = 2, Again = 210 },
		Figure = { Weight = 3.5, Again = 150 },
		Moved = { Weight = 2, Again = 140 },
		Passer = { Weight = 2, Again = 260 },
		Follower = { Weight = 1, Again = 300 },
	},

	--[[
		Somebody stands out there, with their back to the station. Never closer than Near, never on a camera.
		Whoever looks away finds nobody there; whoever keeps looking sees the fog close over them.
	]]
	Figure = {
		Count = { 1, 1, 1, 2, 2, 3, 4, 4 }, -- the most at once, by night. There were four of them
		Near = 38, -- studs from the player; they are gone before anyone gets this close
		Far = 150,
		Hidden = 62, -- degrees from the middle of the view: they come where nobody looks
		Seen = 24, -- degrees: looked at
		Notice = 0.35, -- seconds until it counts as seen
		Stare = { 1.6, 3 }, -- seconds until they fade while looked at
		Fade = 1.1,
		Waits = 50, -- seconds. Then they leave without having been seen
		Color = Color3.fromRGB(9, 10, 13),
	},

	-- Something dark goes past a window at the edge of the view.
	Passer = {
		Edge = { 24, 62 }, -- degrees from the middle of the view
		Reach = 46, -- studs
		Speed = 10, -- studs a second
		Fades = 4, -- studs at each end where it comes out of the dark
		Alone = 20, -- studs. Nobody may be so near to it, or it could be taken for them
	},

	-- One of the lamps out there goes out, slowly, and comes back.
	Lamp = { Fade = 1.6, Dark = { 7, 16 }, Near = 24, Far = 160 },

	-- A door that was shut stands open a hand's breadth. Never the rear exit: that one means something.
	Door = { Degrees = { 4, 7.5 }, Seconds = { 14, 30 }, Near = 9, Far = 48, Unseen = 40 },

	-- Somebody walks where nobody is: a few steps, and then none.
	Steps = { Count = { 3, 5 }, Every = { 0.62, 0.8 }, Alone = 40, Near = 8, Far = 60 },

	-- One step too many, behind a player who has stopped.
	Follower = { Walked = 4, Waits = 40, Later = 0.38, Behind = 7, Alone = 45 },

	-- Something small lies somewhere else than before. Only while nobody can see either place.
	Moved = { Near = 13, Unseen = 55 },

	-- Metal in the yard, a knock on a wall.
	Sound = { Near = 14, Far = 110 },
})
