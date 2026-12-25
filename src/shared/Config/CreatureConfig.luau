--[[
	The three creatures. Each of them was told to wait at this station, and nobody ever came back for them. What waits
	long enough takes the shape of what it waits beside. See docs/CAST.md.

	Each hunts with one sense, and each can be beaten by knowing which:
	  Keykeeper        sees. He goes from door to door, and is blind while he tries a lock. A shut door holds him
	  MeterWatcher     sees only light: a flashlight that is on. Without one it goes to read the meter
	  PayphoneCarrier  hears running, and only out in the open. It follows the way somebody ran to its end

	Nobody is ever caught without a warning: before every chase it stops for NoticeSeconds (Logic/HunterBrain), and a
	visit ends with the first player it catches. Times are real seconds, distances studs, speeds studs a second.
	Players walk at 14.

	Kinds, by name (also the name of the body in CastManifest, of the movement in MotionConfig.Styles, of the module in
	server/Creatures and of the event in EventConfig):
	  Paint     the plain body while the detailed one is not imported
	  Sight     Range and Behind: how far it notices, in front of it and behind it
	  Reach     this near it catches somebody
	  Busy      shown to everybody while it is at a lock or a meter
	  Notice    shown to everybody while it is there, and Chase while it is after somebody
	  Seen, Do  shown to the player it is after
	  Hint      told to a player who wakes up after it
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

return table.freeze({
	Tick = 0.1, -- seconds between two thoughts
	Far = 60, -- studs from every player: from here on it only thinks this often:
	FarTick = 0.2,
	SpawnAway = 35, -- studs from every player when it comes
	LeaveSeconds = 30, -- gone by then, even if it could not get out
	Beside = 4.5, -- studs. It keeps this far from the regulars of the motel

	Kinds = {
		Keykeeper = {
			Paint = { Skin = rgb(120, 106, 90), Shirt = rgb(74, 28, 30), Pants = rgb(52, 48, 46) },
			WatchSeconds = 5,
			HuntSeconds = 85,
			NoticeSeconds = 1.6,
			LoseSeconds = 2.5,
			SearchSeconds = 4,
			RestSeconds = 4,
			LongestChase = 22,
			HuntSpeed = 6.5,
			ChaseSpeed = 10.5,
			LeaveSpeed = 8,
			Sight = { Range = 32, Behind = 5 },
			Eyes = 6, -- over its feet
			Reach = 4,
			TrySeconds = 5, -- at every door, blind. A better lock (UpgradeConfig, "Doors") adds to it
			LookSeconds = 2.2, -- into the room behind it
			MotelDoors = 2, -- of those of the motel, before he goes on to the store
			Notice = "He tries every door. Shut them",
			Busy = "He is at a lock, and sees nothing",
			Chase = "The Keykeeper is after someone",
			Seen = "He has seen you",
			Do = "Get out of sight. Shut a door",
			Hint = "He is blind while he tries a lock",
		},
		MeterWatcher = {
			Paint = { Skin = rgb(150, 144, 130), Shirt = rgb(84, 88, 82), Pants = rgb(78, 82, 76) },
			WatchSeconds = 5,
			HuntSeconds = 95,
			NoticeSeconds = 1.4,
			LoseSeconds = 1.5,
			SearchSeconds = 5,
			RestSeconds = 4,
			LongestChase = 26,
			HuntSpeed = 6,
			ChaseSpeed = 11.5,
			LeaveSpeed = 9,
			Sight = { Range = 46, Behind = 46 }, -- light is seen from every side
			Eyes = 6.6,
			Reach = 4,
			ReadSeconds = 16, -- at the generator. Then the power goes out
			DimsRadius = 26, -- lamps near it lose their light
			Dims = { Lowest = 0.28, PerSecond = 0.6 }, -- slowly: nothing in this game flashes
			-- Its lenses shine a little, like a dial. Somebody who does the right thing and keeps their flashlight
			-- off would see nothing of it otherwise. At: from the middle of its head
			Glow = {
				Color = rgb(190, 235, 205),
				Brightness = 0.8,
				Range = 11,
				At = Vector3.new(0, 0.1, -1.1),
				Seconds = 2.5, -- until it is there
			},
			Notice = "It is going to the generator",
			Busy = "It reads the meter. Lure it away with light",
			Chase = "It follows a flashlight",
			Seen = "It has seen your light",
			Do = "Turn off your flashlight",
			Hint = "It only sees light",
		},
		PayphoneCarrier = {
			Paint = { Skin = rgb(120, 108, 94), Shirt = rgb(66, 70, 58), Pants = rgb(52, 50, 46) },
			WatchSeconds = 6,
			HuntSeconds = 90,
			NoticeSeconds = 1.6,
			LoseSeconds = 0.6,
			SearchSeconds = 5, -- it listens where the trail ends
			RestSeconds = 4,
			LongestChase = 30,
			HuntSpeed = 4.5,
			ChaseSpeed = 11.5,
			LeaveSpeed = 7,
			Sight = { Range = 62, Behind = 62 }, -- of its ears
			Eyes = 3,
			Reach = 4.5,
			Listens = { 5, 9 }, -- at each place it goes to
			Trail = { Step = 3, Seconds = 24, Most = 60 }, -- how it remembers where somebody ran
			Rings = { For = 15, Again = 14 }, -- the telephone of the motel, for as long as it is here
			AnswerSeconds = 2.5,
			Notice = "Do not run outside. Answer the payphone",
			Chase = "It follows someone who ran",
			Seen = "It heard you running",
			Do = "Stop running, and walk away from here",
			Hint = "It only hears running",
		},
	},
})
