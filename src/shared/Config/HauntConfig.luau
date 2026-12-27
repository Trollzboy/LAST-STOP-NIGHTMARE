--[[
	The jumpscares of an ordinary night, from Night 1 on: somebody is suddenly there, screams, and is gone. They are only on
	one player's screen, hurt nobody and change nothing. Players switch them off with the option "Jumpscares".
	See client/Controllers/HauntController. The face when a player is caught is another matter: see ScareConfig.

	Like that one: a cut into the dark at the end and one fade out of it, so nothing flashes. No blood, and no wounds.
	Who he is stays unsaid: he looks like the Attendant, whom players only meet on Night 3.

	Nights has when each may come, in hours after midnight: by chance between the two. From then on the first that fits
	happens. Hours that are far apart keep it a surprise.
]]
return table.freeze({
	Nights = {
		{ { 1, 1.7 }, { 3.6, 4.6 } },
		{ { 0.8, 1.7 }, { 3, 4.2 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
		{ { 0.7, 1.6 }, { 2.4, 3.2 }, { 4.2, 5 } },
	},
	LastHour = 5.4, -- none after it
	Gap = 45, -- seconds between two, at least
	AfterAlert = 8, -- seconds after any warning
	AfterDanger = 25, -- and after a blackout or anybody who hunts

	-- After: seconds of quiet since it was due before this kind is tried. The best moments get the first chance.
	Kinds = {
		Door = { After = 0 }, -- somebody opens a door, and he stands behind it
		Camera = { After = 0 }, -- his face in the picture of a security camera
		Window = { After = 12 }, -- he looks in from outside
		Behind = { After = 26 }, -- he stands behind the player. Fits almost anywhere, so every night has one
	} :: { [string]: { After: number } },

	Door = { Reach = 9, Angle = 55, Behind = 4.4, Opens = 0.4, Waits = 2.5 },
	Camera = { Looks = { 2, 4.5 } }, -- seconds somebody has watched
	Window = { Near = 6, Far = 34, Hidden = 62, Seen = 26, Waits = 22 },
	-- Step: seconds until one step is heard behind them. Most players turn round then.
	Behind = { Far = 6, Near = 4, Seen = 48, Step = 1.6, Waits = 9, Leaves = 13 },
	Room = 1.3, -- studs he needs around him
	Company = 7, -- studs. Nobody else may be so near to where he stands

	-- The moment itself. The face comes to Near studs from the eyes in Rush seconds.
	Seconds = 0.85,
	Rush = 0.2,
	Near = 1.75,
	Below = 0.05,
	Shake = 0.035,
	Fade = 0.7,
	Sound = "Scream",
	Voice = { 0.8, 0.94 },
	Lamp = { Range = 9, Brightness = 1.5, Angle = 75, Color = Color3.fromRGB(255, 226, 196) }, -- on his face
	Body = "AttendantBody", -- in ReplicatedStorage
	Pose = "Scare",
})
