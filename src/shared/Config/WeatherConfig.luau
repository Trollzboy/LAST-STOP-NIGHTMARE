--[[
	The weather. It is only for the eyes and ears: it changes nothing about the work, the customers or the
	Attendant, and it never tells anything about them. docs/ATMOSPHERE.md explains how it is drawn.

	Every value goes from 0 to 1:
	  Rain   how hard it rains
	  Fog    fog on top of what every night has. MoodConfig has the hours, LookConfig what these do to the picture
	  Wind   how hard it blows
	  Wet    how wet the ground is. It gets wet while it rains and dries slowly
	Between two entries everything changes smoothly. An hour lasts from 1.7 to 3 minutes, depending on the night.
]]
return table.freeze({
	Plans = {
		-- Clear and cold; the fog only creeps in towards the end.
		Clear = {
			{ Hour = 0, Rain = 0, Fog = 0.1, Wind = 0.35, Wet = 0.15 },
			{ Hour = 2.5, Rain = 0, Fog = 0.25, Wind = 0.2, Wet = 0.15 },
			{ Hour = 4, Rain = 0, Fog = 0.6, Wind = 0.1, Wet = 0.2 },
			{ Hour = 6, Rain = 0, Fog = 0.35, Wind = 0.1, Wet = 0.2 },
		},
		-- Around 3 it starts to drizzle, and does not stop.
		Drizzle = {
			{ Hour = 0, Rain = 0, Fog = 0.2, Wind = 0.35, Wet = 0.1 },
			{ Hour = 2.4, Rain = 0, Fog = 0.3, Wind = 0.55, Wet = 0.1 },
			{ Hour = 3.2, Rain = 0.4, Fog = 0.3, Wind = 0.5, Wet = 0.6 },
			{ Hour = 4.4, Rain = 0.5, Fog = 0.35, Wind = 0.35, Wet = 0.9 },
			{ Hour = 6, Rain = 0.2, Fog = 0.45, Wind = 0.25, Wet = 0.85 },
		},
		-- The fog comes from the road and stays.
		Fog = {
			{ Hour = 0, Rain = 0, Fog = 0.4, Wind = 0.15, Wet = 0.3 },
			{ Hour = 1.8, Rain = 0, Fog = 1, Wind = 0.05, Wet = 0.4 },
			{ Hour = 4.6, Rain = 0, Fog = 0.9, Wind = 0.08, Wet = 0.45 },
			{ Hour = 6, Rain = 0, Fog = 0.5, Wind = 0.15, Wet = 0.4 },
		},
		-- Heavy rain and wind nearly all night. No wonder that the power fails.
		Storm = {
			{ Hour = 0, Rain = 0.3, Fog = 0.1, Wind = 0.6, Wet = 0.5 },
			{ Hour = 1.2, Rain = 1, Fog = 0.2, Wind = 0.9, Wet = 1 },
			{ Hour = 3.8, Rain = 0.85, Fog = 0.25, Wind = 1, Wet = 1 },
			{ Hour = 5, Rain = 0.5, Fog = 0.3, Wind = 0.6, Wet = 1 },
			{ Hour = 6, Rain = 0.2, Fog = 0.4, Wind = 0.35, Wet = 0.95 },
		},
		-- It has just stopped raining. Everything drips, and nothing else moves.
		After = {
			{ Hour = 0, Rain = 0, Fog = 0.3, Wind = 0.05, Wet = 1 },
			{ Hour = 3, Rain = 0, Fog = 0.6, Wind = 0.02, Wet = 0.85 },
			{ Hour = 6, Rain = 0, Fog = 0.5, Wind = 0.1, Wet = 0.7 },
		},
		-- Thick, and not a breath of wind.
		Still = {
			{ Hour = 0, Rain = 0, Fog = 0.7, Wind = 0, Wet = 0.4 },
			{ Hour = 2.6, Rain = 0, Fog = 1, Wind = 0, Wet = 0.45 },
			{ Hour = 6, Rain = 0, Fog = 0.8, Wind = 0.05, Wet = 0.45 },
		},
		-- A storm that ends before dawn, as if it had been waiting for something.
		Clearing = {
			{ Hour = 0, Rain = 0.8, Fog = 0.2, Wind = 0.8, Wet = 1 },
			{ Hour = 3.4, Rain = 1, Fog = 0.25, Wind = 1, Wet = 1 },
			{ Hour = 4.6, Rain = 0.35, Fog = 0.3, Wind = 0.4, Wet = 1 },
			{ Hour = 5.1, Rain = 0, Fog = 0.4, Wind = 0.12, Wet = 0.95 },
			{ Hour = 6, Rain = 0, Fog = 0.2, Wind = 0.1, Wet = 0.85 },
		},
	},

	-- Which plan each night of NightConfig has. With several, the night's own number chooses one.
	Nights = {
		{ "Clear" },
		{ "Drizzle" },
		{ "Fog" },
		{ "Storm" },
		{ "After" },
		{ "Still" },
		{ "Clearing" },
		{ "Clear", "Drizzle", "Fog", "Storm", "After", "Still", "Clearing" },
	},
	EarlierOrLater = 0.35, -- hours. No two nights change at the same minute

	TestHour = 3, -- the hour of a plan that the test menu shows

	-- On the title screen and in the lobby.
	Idle = { Rain = 0, Fog = 0.35, Wind = 0.3, Wet = 0.6 },
	-- How fast it may change on a screen, for every second: a night may begin in another weather than the last.
	PerSecond = 0.09,

	-------------------------------------------------------------------------------------------------- rain
	Rain = {
		-- It falls in a square around the camera, further to where the camera looks, and never under a roof.
		Window = { Size = 56, Ahead = 13, Grid = 4 },
		Phone = { Size = 40, Ahead = 9, Grid = 4 },
		Top = 24, -- studs above the ground
		Drops = 0.075, -- in the air above each square stud, in the heaviest rain
		Splashes = 0.012,
		Slant = 13, -- how far the wind pushes them, studs for every second and second
		-- What one emitter may make in a second. Roblox allows 400, and 100 on phones.
		MostPerEmitter = 380,
		MostPerEmitterPhone = 95,
		-- What drips from the edges of roofs, for each stud of the edge and second. Also after the rain.
		Drips = 0.09,
		DripsNear = 60, -- studs from the camera
		-- What runs down the big windows, for each square stud and second.
		OnGlass = 0.11,
		OnGlassNear = 26,
	},

	-------------------------------------------------------------------------------------------------- the ground
	Ground = {
		Darkest = 0.5, -- of its dry colour
		Shine = 0.1, -- Reflectance
		-- Puddles: their size at Wet 0 and at Wet 1.
		Puddle = { 0.35, 1.25 },
		-- Lamps mirrored in the wet ground: one long smear of light for each of the nearest lamps.
		Mirrors = 6,
		MirrorNear = 130, -- studs from the camera to the lamp
		MirrorWidth = 2.6,
		MirrorLength = { 5, 30 },
		MirrorTransparency = 0.62,
	},

	-------------------------------------------------------------------------------------------------- the wind
	Wind = {
		-- Along the road and the yard, so that fog never blows into the house.
		Toward = Vector3.new(1, 0, 0.12),
		Clouds = { 4, 34 }, -- studs a second for Workspace.GlobalWind, which moves the clouds
		Mist = 0.16, -- how hard it pushes the fog
		GustTravels = 34, -- studs a second. A gust is seen running through the trees
		-- Degrees that a prop bends at full wind, and how often it swings in a second.
		Sway = {
			PineA = { Bend = 1.9, Often = 0.24 },
			PineB = { Bend = 1.9, Often = 0.21 },
			Weeds = { Bend = 4, Often = 0.62, Near = 70 },
			WeedsDry = { Bend = 5, Often = 0.74, Near = 80 },
			Bush = { Bend = 2.2, Often = 0.5, Near = 70 },
			BushBare = { Bend = 2.6, Often = 0.56, Near = 70 },
			Fern = { Bend = 3, Often = 0.66, Near = 45 },
		},
		SwayNear = 260, -- studs from the camera, unless Near says something else
		StepsPerSecond = 20,
		StepsPerSecondPhone = 12,
	},

	-------------------------------------------------------------------------------------------------- the sky
	-- Clouds hide the stars and pass in front of the moon's light. Their colour is dark, or they glow at night.
	Clouds = {
		Cover = { 0.52, 0.93 }, -- with a clear sky, and with the heaviest rain or fog
		Density = { 0.22, 0.62 },
		Color = Color3.fromRGB(58, 66, 84),
	},
})
