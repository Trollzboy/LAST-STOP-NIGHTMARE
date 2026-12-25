--[[
	The three ghosts. They stood at the counter the night nobody was behind it. They were never served, so they never
	got home. See docs/CAST.md.

	One rule holds for all of them, and players can learn it: they only move while nobody looks at them. They cannot
	hurt anybody, they never come inside, and they are gone as soon as something real happens.

	Kinds, by name (also the name of the body in CastManifest and of the movement in MotionConfig.Styles):
	  Paint     the plain body while the detailed one is not imported: only a dark shape
	  Rain      only while it rains at least this hard (LateCheckout)
	  First, Again   seconds until the first visit once there may be one, and between two
	  Visits    the most in one night
	  Stays     seconds. Then it goes at the next moment nobody looks
	  From      studs from the nearest player when it comes
	  Speed     studs a second while nobody looks
	  StopsAt   and never nearer to a player than this
	  Closest   studs. Whoever comes nearer finds nobody there; WhenClose is how it goes
	  LitFor    seconds in the light of a flashlight until it backs away
	  LitEnough the same, but it only goes once nobody looks
	  SeenFor   seconds of being looked at until it backs away
	  Faces     "Player", or "Aside": it stands sideways to them
	How they go: "Back" backs away and fades, "Mist" is gone in a cloud of it, "Hiss" the same with a hiss of air,
	"Fade" for when something real happens, "Unseen" when nobody looks.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local DARK = table.freeze({ Skin = rgb(38, 40, 42), Shirt = rgb(20, 20, 22), Pants = rgb(15, 15, 17) })

return table.freeze({
	Most = 2, -- at once, whatever happens
	HoldsStill = 0.8, -- seconds after the last look until it moves again

	-- Which of them there can be, by night. A night that is not in the list has all three.
	Nights = {
		{},
		{ "LateCheckout" },
		{ "Vacancy" },
		{ "LateCheckout", "BayThree" },
		{ "Vacancy", "BayThree" },
		{ "Vacancy", "BayThree" },
	},

	Kinds = {
		-- The salesman. He waited to pay for his room.
		LateCheckout = {
			Paint = DARK,
			Rain = 0.3,
			First = { 20, 45 },
			Again = { 60, 120 },
			Visits = 3,
			Stays = { 75, 100 },
			From = { 42, 90 },
			Speed = 2.4,
			StopsAt = 16.5,
			Closest = 14,
			WhenClose = "Mist",
			LitFor = 2.2,
			Faces = "Player",
		},
		-- The guest who had Room 14 before it was given away. She follows whoever asked about it.
		Vacancy = {
			Paint = DARK,
			First = { 12, 25 }, -- after she was woken
			Again = { 8, 20 },
			Visits = 6,
			Wakes = 2, -- times a night
			WakesFor = 150, -- seconds
			RestsFor = 90,
			Stays = { 60, 90 },
			From = { 22, 48 },
			Speed = 9,
			StopsAt = 22,
			Follows = 25, -- studs behind, along the way the player went
			LostAfter = 6, -- seconds indoors, and she stops following
			Closest = 19,
			WhenClose = "Mist",
			LitFor = 0.7,
			SeenFor = { 2.5, 4 },
			Faces = "Aside",
		},
		-- The mechanic. He only knows his way in the dark.
		BayThree = {
			Paint = DARK,
			First = { 3, 7 }, -- after the power has gone out
			Again = { 12, 20 },
			Visits = 4,
			Stays = { 120, 180 },
			From = { 18, 70 },
			Speed = 4.5,
			Pause = { 3, 6 }, -- seconds behind each pillar
			StopsAt = 16,
			Closest = 14,
			WhenClose = "Hiss",
			LitEnough = 5,
			Restless = { Times = 3, Seconds = 4, Reach = 34 }, -- a flashlight switched so often makes him move
			Faces = "Player",
		},
	},

	-- What counts as looking. The camera's real angle is never sent, so this is a little wider than any screen.
	Sight = { Angle = math.rad(62), Far = 110, Eyes = 1.5 }, -- Eyes: studs above the middle of a player's body
	Camera = { Angle = math.rad(44), Far = 80 }, -- the same through a security camera
	Light = { Angle = math.rad(27), Far = 46 }, -- in the beam of a flashlight
	Heights = { 4.6, 2.4 }, -- studs above the ground that must be hidden for it to be unseen
	HalfWidth = 0.9, -- and this far to both sides of them

	Tick = { Near = 45, Fast = 0.1, Slow = 0.2 }, -- how often each of them thinks: faster when somebody is near
	Alone = 7, -- studs. A customer this near, or a moving car within CarReach, and it is gone
	CarReach = 16,
	Beside = 3, -- the same for the regulars, who hardly move

	LeaveSeconds = 3, -- until the server takes the body away. Longer than any fade
	BackSpeed = 1.9, -- studs a second
	Fades = { Back = 2, Mist = 0.55, Hiss = 0.55, Fade = 0.7, Unseen = 0.3 },
	Appears = 1.2,

	-- What only the player's own device does.
	Hold = 6, -- studs. While it is looked at it stays where it is drawn, even if the server's word comes late
	Close = { Studs = 30, Heart = { 0, 0.95, 1.9 } }, -- found this near: the view narrows once, and the heart is heard
	StepDelay = 0.4, -- seconds between the step of a player and hers
})
