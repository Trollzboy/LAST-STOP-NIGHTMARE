--[[
	What the station itself tells players: things left behind that are not pages and cannot be picked up. The
	objects are in the map, in the folder Story. This is what changes about them. docs/CLUES.md has the whole
	list, with what each means at first and what it means later.

	Rules for anything added here:
	  Loose paper is always a page to pick up, so nothing else may look like it. Other words are written on the
	  thing itself. Red pen is only ever the first clerk's.
	  Never a hint about who is an anomaly, or about where one is.
]]
return table.freeze({
	-- The backroom's whiteboard, by night. One line each, short enough to read while walking past.
	Board = {
		"First night? Go slow. They will wait.",
		"I checked the back door. Twice.",
		"That is not me on camera four.",
		"Some of them remember me. Be kind.",
		"I have to come inside tonight. I am sorry.",
		"One page left. I hoped you would stop looking.",
		"Is it six yet?",
		"Someone has to keep the counter.",
	},

	-- The town sign. Four never came home in 1989. Everything a player lets through costs one more.
	Town = { People = 2140, Lost = 4 },

	-- The lantern at the shed is put out while he is out, and lit again when he is back.
	Lantern = { FadeSeconds = 1.6 },
})
