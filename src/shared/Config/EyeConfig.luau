--[[
	How the player's own view moves. Studs and degrees. Everything under Comfort is for looks only: it is made
	smaller or left out with the option "Camera motion", and left out for players who ask Roblox for less motion.
	It has to stay small. Nothing here may shake all the time, and nothing may turn the view for the player.
]]
return table.freeze({
	Eyes = 1.5, -- studs above the middle of the root part, as Roblox's own camera
	-- Looking down, the eyes move in front of the chest, so that players see their body and not the inside of it.
	LeanFrom = 5, -- degrees down
	LeanTo = 45,
	Ahead = 0.16, -- studs in front of the chest
	-- Nothing solid may come closer to the eyes than this, or the picture would cut into it.
	Clear = 0.72,
	MostBack = 0.5, -- studs the eyes may move back for that. Behind them is only the own, unseen head
	CrouchSpeed = 9,

	Views = { 60, 70, 80 }, -- degrees up and down, for the choices of "View width". 70 is Roblox's own
	SprintView = 4, -- wider while sprinting

	-- For the choices of "Camera motion"
	Amounts = { 1, 0.45, 0 },
	Comfort = {
		-- With every step: down as the foot lands, and from side to side over two steps.
		Walk = { Up = 0.045, Side = 0.03, Roll = 0.18 },
		Sprint = { Up = 0.075, Side = 0.05, Roll = 0.32 },
		Crouch = { Up = 0.03, Side = 0.03, Roll = 0.12 },
		StrafeRoll = 0.55, -- into a step to the side
		StartPitch = 0.5, -- setting off and stopping
		LandDrop = 0.3, -- studs, after the highest fall that counts
		LandPitch = 1.6,
		HardFall = 40, -- studs a second
		-- Breathing, while standing
		BreathUp = 0.012,
		BreathPitch = 0.1,
		BreathSeconds = 4.4,
		WindedUp = 0.035,
		WindedPitch = 0.38,
		WindedSeconds = 1.35,
		-- With the hands
		ReachAhead = 0.42, -- of how far the chest leans forward
		ReachPitch = 0.12,
	},

	--[[
		Short reactions to something that happens: { up, tilt } in degrees, and how much narrower the view gets.
		They come once, are over within a second, and the eyes end where they were.
	]]
	Kicks = {
		PowerOff = { Turn = { -0.9, 0.5 }, View = -1.5 },
		Crash = { Turn = { 1.1, 0.7 }, View = -1.5 },
		DoorOpens = { Turn = { 0.5, 0.4 }, View = -1.5 },
		Seen = { Turn = { 1.0, 0.5 }, View = -5 }, -- it has seen you: the world narrows for a moment
		Caught = { Turn = { -2.6, 2.2 }, View = -3 },
		Glimpse = { Turn = { 0.12, 0 }, View = -1.4 }, -- somebody stands out there
		Ghost = { Turn = { -0.3, 0.9 }, View = -6 }, -- somebody stands there, and near
		HeavyStep = { Turn = { -0.16, 0.05 }, View = 0 }, -- his steps, close by
		Door = { Turn = { -0.35, 0.3 }, View = 0 },
		Lift = { Turn = { -0.6, 0.2 }, View = 0 },
		Press = { Turn = { -0.12, 0 }, View = 0 },
	},
	KickSpeed = 9,
	StepReach = 26, -- studs. Nearer heavy steps are felt
	ScareReach = 90, -- studs. How far away a crash is still felt
})
