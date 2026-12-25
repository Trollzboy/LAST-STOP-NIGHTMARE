-- What the player does in the trailer's first-person shots. Played in the real game by tools/motion/eyes:
--   FPS=24 SCENES=tools/trailer/takes.luau lune run tools/motion/eyes OUT.json TWalk TScan ...
return function(key)
	return {
		-- Along the rooms of the motel, light on
		TWalk = {
			{ 0.6, { at = { -53, 16.4 }, look = { 90, -5 }, run = key("F") } },
			{ 2.8, { walk = 5 } },
			{ 1.6, {} },
		},
		-- At the register: an item goes over the scanner
		TScan = {
			{ 0.4, { at = { 26, 8 }, look = { 90, -10 } } },
			{
				2.4,
				{
					run = function(film)
						film.done("Register")
					end,
				},
			},
		},
		-- Away from Room 14, past the doors
		TRun = {
			{ 0.5, { at = { -84, 15.8 }, look = { -90, -4 }, run = key("F") } },
			{ 0.4, { run = key("LeftShift") } },
			{ 1.8, { walk = 18 } },
		},
		-- Out of the store and into the backroom
		TDash = {
			{ 0.5, { at = { 3, 1 }, look = { 0, -4 }, run = key("F") } },
			{ 0.4, { run = key("LeftShift") } },
			{ 1.0, { walk = 18, turn = 14 } },
			{ 0.5, {} },
		},
		-- In the dark, and then the light goes on
		TLight = {
			{ 0.8, { at = { 2.4, -15.2 }, look = { -42, -3 } } },
			{ 2.6, { run = key("F") } },
		},
		-- Into the locker of the backroom
		THide = {
			{ 0.4, { at = { -5, -19 }, look = { 0, -4 }, run = key("F") } },
			{
				2.4,
				{
					run = function(film)
						film.done("HidingSpot")
					end,
				},
			},
		},
	}
end
