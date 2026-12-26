--[[
	How everybody moves. Looks only: speeds, reach and all rules are elsewhere, and nothing here changes them.
	Angles are in degrees here and turned into radians at the end. Lengths are in leg or arm lengths, so the
	same numbers fit a small old man and the Attendant.

	Styles     how a kind of person walks, stands and looks around. "Base" fills in what a style leaves out
	Poses      what arms, chest and head do. A pose with Seconds plays once; the others stay until released
	  Order    a pose with a higher number goes over one with a lower number
	  Right, Left  where the hand goes: { outward, up, forward } from the shoulder in arm lengths,
	           "At" for the thing being used, "Box" for the sides of a carried box
	  RightOut, LeftOut  how far the elbow points to the side
	  RightLevel, LeftLevel  true: the wrist keeps what is in the fist upright
	  Chest, Head  { up, left, tilt } on top of everything else
	  Crouch   how far the body goes down, in leg lengths
	  Sway     moves a hand or the head back and forth: { What, By = { outward, up, forward }, Every = seconds }
	  Faces    the chest turns to the thing being used
	  Low      stays in place when there is less to do with the hands: legs may walk on
	  Eye      for the player's own hands, as they see them: { aside, up, ahead } from the eyes in arm lengths.
	           Without it they are where everybody else sees them, which is often below the own view
	Seat       how somebody sits on a stool. Lengths in studs
]]
local function radians(list: { [string]: any }, keys: { string })
	for _, key in keys do
		local value = list[key]
		if type(value) == "number" then
			list[key] = math.rad(value)
		elseif type(value) == "table" then
			list[key] = Vector3.new(math.rad(value[1]), math.rad(value[2]), math.rad(value[3]))
		end
	end
end

local Styles = {
	Base = {
		-- Legs
		Stride = 1, -- longer or shorter steps than normal
		StepHeight = 0.17,
		Stance = 1.08, -- width between the feet, compared with the hips
		WalkWidth = 0.62, -- narrower while walking
		Splay = 9, -- toes point outward
		Stagger = 0.05, -- one foot in front while standing
		Near = 0.1, -- how far from its place a foot may stand, in leg lengths
		Bend = 0.035, -- how soft the knees are
		Reach = 0.985, -- how straight a leg can get, as a share of its length. LegEase: see ease in Logic/Limb
		-- Hips and chest
		Sway = 0.3, -- how much the weight goes over the standing foot
		HipTurn = 9,
		HipRoll = 4,
		Counter = 0.8, -- how much the chest turns against the hips
		Hunch = 2,
		Lean = 5, -- forward, at full speed
		Breath = 4.2, -- seconds
		BreathSize = 1.4,
		-- Holds: seconds it holds its breath now and then, if it does. Lit: the pose it takes in a flashlight's beam
		-- Limp: from 0 to 1. The left foot drags, and the right one comes down late
		-- Ticks: the head turns so far at once, and waits so many seconds between: { Turn, Seconds }
		-- Paws: it walks on its hands as well. Like Stride, Stance and so on for the hands, and Ahead: how far in
		-- front of the feet, in leg lengths; Wrist: how high over the floor, in studs; ElbowsOut
		Slip = 0, -- how uneven it is: from 0 to 0.9
		Torso = 0.22, -- how much of a look to the side the chest turns along. Follow: how fast, if not with the head
		Shift = { 5, 11 }, -- seconds between leaning on one leg and on the other
		ShiftSize = 0.34,
		-- Arms
		ArmSwing = 27,
		ArmOut = 5,
		Elbow = 12,
		-- Head
		Head = { 0, 0, 0 },
		LookRange = 16, -- studs. Closer people are looked at
		LookUp = 0.75, -- how much of the time someone near is looked at
		Glance = 1, -- how far it looks around when there is nobody to look at
		LookSpeed = 7,
		MostLook = 72, -- degrees to the side. Nobody turns their head round
		-- What they do while they wait
		-- Keeps: a pose the right hand never leaves, whatever the rest of them does. The left hand does its work
		Rests = { "Hang", "Pockets" },
		RestSeconds = { 7, 15 },
		Fidgets = { "Watch", "Neck" },
		FidgetSeconds = { 9, 20 },
		Talks = { "TalkRight", "TalkLeft" }, -- by turns, while they say something
		RunsAt = { 9.5, 13 }, -- studs a second: from walking to running
	},
	-- Heavy and slow to get going: wide feet, rolling shoulders, thumbs in his belt.
	Trucker = {
		Stride = 1.06,
		Stance = 1.22,
		WalkWidth = 0.85,
		Splay = 15,
		Sway = 0.46,
		HipRoll = 5,
		ArmSwing = 22,
		ArmOut = 11,
		Elbow = 18,
		Hunch = 3,
		Rests = { "Hips", "Belt", "Hang" },
		Fidgets = { "Stretch", "Neck" },
		ShiftSize = 0.42,
	},
	-- At home here, in no hurry.
	Local = {
		Stride = 1.0,
		ArmSwing = 20,
		Lean = 3,
		Rests = { "Pockets", "Hang", "Crossed" },
		Fidgets = { "Neck", "Yawn" },
		Shift = { 4, 8 },
	},
	-- Wants to be on the road again: quick, upright, looks at everything.
	Traveler = {
		Stride = 1.05,
		StepHeight = 0.19,
		Hunch = 0,
		Lean = 7,
		ArmSwing = 34,
		Elbow = 22,
		LookSpeed = 9,
		LookUp = 0.55,
		Rests = { "Straps", "Hang" },
		RestSeconds = { 5, 9 },
		Fidgets = { "Watch", "Watch", "Neck" },
		FidgetSeconds = { 7, 13 },
		Shift = { 3, 6 },
	},
	-- Old: short steps, feet hardly leave the floor, bent back, hands behind it.
	Earl = {
		Stride = 0.74,
		StepHeight = 0.075,
		Stance = 1.12,
		WalkWidth = 0.95,
		Splay = 17,
		Bend = 0.075,
		Sway = 0.4,
		HipTurn = 5,
		Counter = 0.4,
		Hunch = 17,
		Lean = 2,
		ArmSwing = 9,
		ArmOut = 7,
		Elbow = 24,
		Head = { -4, 0, 2 },
		Breath = 3.2,
		BreathSize = 2.2,
		LookSpeed = 3.5,
		LookUp = 0.95,
		Rests = { "Behind", "Hang" },
		RestSeconds = { 12, 24 },
		Fidgets = { "Neck" },
	},
	-- Holds itself very still and does not know what to do with its arms.
	Stranger = {
		Stride = 0.95,
		StepHeight = 0.13,
		Stance = 0.95,
		Splay = 3,
		Sway = 0.12,
		HipTurn = 5,
		HipRoll = 1.5,
		Counter = 0.3,
		Hunch = 6,
		ArmSwing = 7,
		ArmOut = 2,
		Elbow = 6,
		Head = { -14, 0, 0 },
		BreathSize = 0.7,
		Shift = { 14, 26 },
		ShiftSize = 0.1,
		LookSpeed = 3,
		LookUp = 0.35,
		Rests = { "Clasped" },
		Fidgets = {},
	},
	-- Bent forward with hanging arms, and a head that never moves away from you.
	Attendant = {
		Stride = 1.12,
		StepHeight = 0.13,
		Stance = 0.95,
		WalkWidth = 0.4,
		Splay = 2,
		Bend = 0.1,
		Sway = 0.2,
		HipTurn = 12,
		HipRoll = 6,
		Counter = 1.1,
		Hunch = 21,
		Lean = 9,
		ArmSwing = 15,
		ArmOut = 3,
		Elbow = 7,
		Head = { -3, 0, 11 },
		Breath = 6,
		BreathSize = 2.6,
		LookRange = 60,
		LookUp = 1,
		LookSpeed = 4,
		MostLook = 84,
		Shift = { 9, 17 },
		ShiftSize = 0.16,
		Rests = { "Reaching" },
		Fidgets = {},
		RunsAt = { 9, 12.5 },
	},
	-- When he may go home: only a tired man.
	Freed = {
		Stride = 0.92,
		StepHeight = 0.12,
		Hunch = 7,
		ArmSwing = 15,
		Head = { -5, 0, 0 },
		LookSpeed = 4,
		LookUp = 0.9,
		Rests = { "Hang" },
		Fidgets = {},
	},

	-- The people of the motel and the coffee counter. See ResidentConfig. What each holds is part of their hands,
	-- so each has one pose and hardly leaves it.
	-- Nineteen years of leaning on the same desk.
	Arthur = {
		Stance = 1,
		Hunch = 11,
		Head = { 5, 0, 3 },
		Shift = { 9, 17 },
		ShiftSize = 0.24,
		LookRange = 24,
		LookUp = 0.85,
		LookSpeed = 4,
		Rests = { "Desk" },
		Fidgets = {},
		Talks = { "TalkRight" },
	},
	-- His breath keeps no time, and his chest follows his head too late.
	Tomasz = {
		Hunch = 15,
		Head = { 3, 0, 0 },
		Breath = 5.2,
		BreathSize = 3,
		Slip = 0.85,
		Torso = 0.62,
		Follow = 1.5,
		LookUp = 0.55,
		LookSpeed = 6,
		ShiftSize = 0,
		Rests = { "Flat" },
		Fidgets = {},
		Talks = {},
	},
	-- As upright as on her first night, and always looking at whoever is there.
	Maren = {
		Hunch = -1,
		Stance = 0.95,
		-- Straight knees and short steps: her skirt is one stiff piece, and leaves little room for them.
		Bend = 0.022,
		Reach = 0.998,
		Stagger = 0.02,
		Stride = 0.6,
		StepHeight = 0.06,
		Splay = 6,
		BreathSize = 1,
		ShiftSize = 0.14,
		LookRange = 26,
		LookUp = 1,
		LookSpeed = 5,
		Rests = { "Mug" },
		Keeps = "Mug",
		Fidgets = {},
		Talks = { "TalkLeft" },
	},
	-- Never looks at what his hands do.
	Ray = {
		Stance = 1.25,
		Splay = 14,
		Hunch = 5,
		LookRange = 22,
		LookUp = 0.9,
		Rests = { "Wipe" },
		Fidgets = {},
		Talks = {},
	},
	-- Half steps, so that nobody wakes up.
	Elena = {
		Stride = 0.46,
		StepHeight = 0.05,
		WalkWidth = 0.9,
		Splay = 5,
		Sway = 0.14,
		HipTurn = 3,
		HipRoll = 1.5,
		Hunch = 5,
		Lean = 0,
		ArmSwing = 5,
		ArmOut = 3,
		Head = { -5, 0, 0 },
		ShiftSize = 0.08,
		LookRange = 9,
		LookUp = 0.2,
		LookSpeed = 2.6,
		Rests = { "Towel" },
		Fidgets = {},
		Talks = {},
	},
	Briggs = {
		Hunch = 17,
		Head = { 7, 0, 0 },
		Breath = 3.6,
		BreathSize = 2,
		LookRange = 10,
		LookUp = 0.12,
		LookSpeed = 1.8,
		ShiftSize = 0,
		Rests = { "FoldedHands" },
		Fidgets = {},
		Talks = {},
	},
	Sienna = {
		Hunch = 4,
		Stance = 0.92,
		Splay = 5,
		Shift = { 3, 7 },
		LookRange = 20,
		LookUp = 0.6,
		LookSpeed = 8,
		Rests = { "PhoneDown" },
		Fidgets = {},
		Talks = {},
	},
	-- Watches who goes in.
	Dale = {
		Stance = 1.25,
		Splay = 14,
		Hunch = 3,
		Shift = { 10, 20 },
		LookRange = 60,
		LookUp = 0.95,
		LookSpeed = 2.4,
		Rests = { "Folded" },
		RestSeconds = { 30, 60 },
		Fidgets = {},
		Talks = { "TalkRight" },
	},

	-- The three ghosts. See GhostConfig. They hold still far too well, and each is wrong in its own way.
	-- Straight up, head back, and it tilts from one side to the other as slowly as a clock.
	LateCheckout = {
		Stride = 0.8,
		StepHeight = 0.03,
		Stance = 0.95,
		WalkWidth = 0.7,
		Stagger = 0.012,
		Near = 0.025,
		Bend = 0.002, -- knees would come through the cloth
		Reach = 0.996,
		LegEase = 0.004,
		Splay = 6,
		Hunch = -2,
		Lean = 0,
		Sway = 0.1,
		HipRoll = 1,
		ArmSwing = 3,
		ArmOut = 7,
		Head = { 9, 0, 0 },
		Breath = 5.5,
		BreathSize = 1.1,
		Holds = { 1.8, 3.2 },
		Torso = 0.3,
		Follow = 2.2,
		ShiftSize = 0,
		LookRange = 90,
		LookUp = 1,
		LookSpeed = 1.1,
		MostLook = 40,
		Glance = 0,
		Rests = { "Tilting" },
		Fidgets = {},
		Talks = {},
	},
	-- Her head hangs, and her hair with it. It was modelled for 34 degrees: then it falls straight down.
	Vacancy = {
		Stride = 0.6,
		StepHeight = 0.02,
		Stance = 0.78,
		WalkWidth = 0.4,
		Stagger = 0.012,
		Near = 0.025,
		Bend = 0.002, -- knees would come through the cloth
		Reach = 0.996,
		LegEase = 0.004,
		Splay = -4,
		Hunch = 9,
		Lean = 0,
		Sway = 0.36,
		HipRoll = 6,
		ArmSwing = 4,
		ArmOut = 7,
		Elbow = 4,
		Head = { -34, 0, 0 },
		Breath = 6.5,
		BreathSize = 1.8,
		Slip = 0.5,
		Holds = { 1.8, 3.2 },
		Shift = { 11, 19 },
		ShiftSize = 0.3,
		LookUp = 0,
		LookSpeed = 5,
		Glance = 0,
		Lit = "Snap",
		Rests = { "Hang" },
		Fidgets = {},
		Talks = {},
	},
	-- Low on his heels beside a pillar, hands between his knees. He goes on working.
	BayThree = {
		Stride = 0.5,
		StepHeight = 0.08,
		Stance = 1.5,
		WalkWidth = 1.35,
		Splay = 24,
		Hunch = 14,
		Lean = 0,
		Sway = 0.3,
		HipRoll = 5,
		ArmSwing = 4,
		Head = { 16, 0, 0 },
		Breath = 2.6,
		BreathSize = 3,
		Slip = 0.4,
		Holds = { 1.8, 3.2 },
		ShiftSize = 0.12,
		LookRange = 60,
		LookUp = 0.7,
		LookSpeed = 1.6,
		MostLook = 58,
		Glance = 0.4,
		Lit = "Floor",
		Rests = { "Crouched" },
		Fidgets = {},
		Talks = {},
	},

	-- The three creatures. See CreatureConfig. What hangs from the chests of the first and the last was modelled
	-- for this Hunch (STOOP in tools/props/creatures.py): then it falls straight down.
	-- Bent over by what he carries, his head far in front of him. One leg does not do what it should.
	Keykeeper = {
		Stride = 0.82,
		StepHeight = 0.15,
		Stance = 1.3,
		WalkWidth = 0.95,
		Splay = 14,
		Limp = 0.85,
		Bend = 0.07,
		Hunch = 36,
		Lean = 3,
		Sway = 0.55,
		HipTurn = 7,
		HipRoll = 8,
		Counter = 0.5,
		ArmSwing = 13,
		ArmOut = 9,
		Elbow = 20,
		Head = { -3, 0, 7 },
		Breath = 4.8,
		BreathSize = 2.2,
		Slip = 0.4,
		Holds = { 1.8, 3.2 },
		Shift = { 5, 9 },
		LookRange = 34,
		LookUp = 0.5,
		LookSpeed = 3,
		MostLook = 74,
		Glance = 1.3,
		Torso = 0.25,
		Follow = 1.8,
		Rests = { "Hang" },
		Fidgets = {},
		Talks = {},
	},
	-- Upright and narrow, arms close, and its head goes round like the hand of a clock.
	MeterWatcher = {
		Stride = 1.12,
		StepHeight = 0.13,
		Stance = 0.95,
		WalkWidth = 0.35,
		Splay = 3,
		Hunch = 17,
		Lean = 1,
		Sway = 0.16,
		HipTurn = 6,
		HipRoll = 2,
		Counter = 0.2,
		ArmSwing = 6,
		ArmOut = 4,
		Elbow = 15,
		Head = { 2, 0, -5 },
		Breath = 6,
		BreathSize = 0.7,
		Holds = { 1.8, 3.2 },
		ShiftSize = 0.1,
		LookRange = 60,
		LookUp = 0.15, -- it does not see people
		LookSpeed = 34,
		MostLook = 88,
		Glance = 2.4,
		Ticks = { Turn = 24, Seconds = { 0.42, 0.8 } },
		Torso = 0.3,
		Follow = 1.4,
		Rests = { "Hang" },
		Fidgets = {},
		Talks = {},
	},
	-- Low under the box on its back, on its feet and its knuckles.
	PayphoneCarrier = {
		Stride = 0.6,
		StepHeight = 0.12,
		Stance = 1.7,
		WalkWidth = 1.5,
		Splay = 26,
		Limp = 0.4,
		Bend = 0.36,
		Hunch = 58,
		Lean = 2,
		Sway = 0.35,
		HipTurn = 9,
		HipRoll = 5,
		Counter = 0.5,
		Head = { -46, 0, 6 },
		Breath = 3.8,
		BreathSize = 2.6,
		Slip = 0.5,
		Holds = { 1.8, 3.2 },
		ShiftSize = 0.2,
		LookRange = 0,
		LookUp = 0,
		LookSpeed = 1.8,
		MostLook = 50,
		Glance = 1.5,
		Torso = 0.15,
		Paws = {
			Stride = 0.6,
			StepHeight = 0.16,
			Stance = 1.35,
			WalkWidth = 1.25,
			Splay = 14,
			Stagger = 0.1,
			Near = 0.16,
			Limp = -0.5,
			Ahead = 0.5,
			Wrist = 0.24,
			ElbowsOut = 38,
		},
		Rests = { "Hang" },
		Fidgets = {},
		Talks = {},
	},
}

local Poses = {
	-- Standing around
	Hang = { Order = 1, In = 0.5, Out = 0.4 },
	Pockets = {
		Order = 1,
		In = 0.6,
		Out = 0.35,
		Right = { -0.06, -0.86, 0.14 },
		Left = { -0.06, -0.86, 0.14 },
		RightOut = 24,
		LeftOut = 24,
	},
	Belt = {
		Order = 1,
		In = 0.6,
		Out = 0.35,
		Right = { -0.2, -0.76, 0.32 },
		Left = { -0.2, -0.76, 0.32 },
		RightOut = 34,
		LeftOut = 34,
	},
	Hips = {
		Order = 1,
		In = 0.6,
		Out = 0.35,
		Right = { 0.04, -0.62, 0.06 },
		Left = { 0.04, -0.62, 0.06 },
		RightOut = 84,
		LeftOut = 84,
		Chest = { 3, 0, 0 },
	},
	Straps = { -- hands on the straps of a bag
		Order = 1,
		In = 0.5,
		Out = 0.35,
		Right = { -0.26, -0.34, 0.42 },
		Left = { -0.26, -0.34, 0.42 },
		RightOut = 8,
		LeftOut = 8,
	},
	Crossed = {
		Order = 1,
		In = 0.6,
		Out = 0.4,
		Right = { -0.62, -0.42, 0.45 },
		Left = { -0.56, -0.5, 0.36 },
		RightOut = 30,
		LeftOut = 30,
		Chest = { 2, 0, 0 },
	},
	Clasped = { -- hands together in front
		Order = 1,
		In = 0.8,
		Out = 0.5,
		Right = { -0.5, -0.72, 0.3 },
		Left = { -0.5, -0.72, 0.3 },
		RightOut = 25,
		LeftOut = 25,
	},
	Behind = {
		Order = 1,
		In = 0.8,
		Out = 0.5,
		Low = true,
		Right = { -0.42, -0.7, -0.34 },
		Left = { -0.42, -0.74, -0.32 },
		RightOut = 40,
		LeftOut = 40,
	},
	Reaching = { -- arms that hang too far forward
		Order = 1,
		In = 1.2,
		Out = 0.6,
		Low = true,
		Right = { 0.05, -0.93, 0.35 },
		Left = { 0.05, -0.95, 0.26 },
		RightOut = 5,
		LeftOut = 5,
	},

	-- The people of the motel and the coffee counter
	Desk = { -- leaning on it with both hands
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { 0.06, -0.27, 0.76 },
		Left = { 0.12, -0.27, 0.72 },
		RightOut = 34,
		LeftOut = 40,
	},
	Flat = { -- fingers straight on the counter, not round the cup
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.1, 0.01, 0.8 },
		Left = { -0.06, 0.02, 0.82 },
		RightOut = 62,
		LeftOut = 62,
	},
	Folded = { -- arms, high on the chest
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.52, -0.36, 0.36 },
		Left = { -0.46, -0.45, 0.27 },
		RightOut = 40,
		LeftOut = 40,
		Chest = { 2, 0, 0 },
	},
	FoldedHands = {
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.3, 0.02, 0.74 },
		Left = { -0.27, 0.03, 0.71 },
		RightOut = 48,
		LeftOut = 48,
	},
	Mug = { -- in front of her, and always level
		RightLevel = true,
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.2, -0.36, 0.42 },
		Left = { -0.2, -0.5, 0.26 },
		RightOut = 16,
		LeftOut = 30,
	},
	Wipe = {
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.24, -0.46, 0.46 },
		Left = { -0.22, -0.32, 0.5 },
		RightOut = 20,
		LeftOut = 34,
		Sway = { What = "Left", By = { 0, 0.09, 0 }, Every = 1.3 },
	},
	Towel = { -- held against her with one arm, the other hand on it
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Left = { -0.34, -0.4, 0.3 },
		Right = { -0.42, -0.44, 0.36 },
		LeftOut = 18,
		RightOut = 18,
	},
	PhoneDown = { -- the other hand has the bag
		Order = 1,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Left = { -0.12, -0.46, 0.42 },
		LeftOut = 20,
	},
	Bowed = { -- quiet: not looking at anything
		Order = 9,
		In = 1.4,
		Out = 1.8,
		Chest = { -4, 0, 0 },
		Head = { -27, 0, 0 },
	},

	-- The ghosts
	Tilting = {
		Order = 1,
		In = 2,
		Out = 2,
		Low = true,
		Sway = { What = "Head", By = { 0, 0, 13 }, Every = 11 },
	},
	Snap = { -- all at once, and only sideways
		Order = 6,
		In = 0.09,
		Out = 1.6,
		Head = { 0, 18, 0 },
	},
	Crouched = {
		Order = 1,
		In = 0.5,
		Out = 0.8,
		Low = true,
		Right = { -0.2, -0.66, 0.66 },
		Left = { -0.16, -0.72, 0.58 },
		RightOut = 20,
		LeftOut = 20,
		Crouch = 0.5,
		Chest = { -24, 0, 0 },
		Head = { 8, 0, 0 },
	},
	-- Creatures
	TryKey = { -- bent over a lock, and blind for anything else
		Order = 6,
		In = 0.7,
		Out = 1.1,
		Right = "At",
		Left = { 0.12, 0.22, 0.78 }, -- flat on the door
		RightOut = 34,
		LeftOut = 40,
		Chest = { -6, 0, 0 },
		Head = { -20, 12, 14 },
		Sway = { What = "Right", By = { 0.05, 0.03, -0.05 }, Every = 0.74 },
	},
	ReadMeter = { -- its glasses go down the dials
		Order = 6,
		In = 0.8,
		Out = 0.6,
		Right = { -0.06, -0.1, 0.72 },
		RightOut = 16,
		Chest = { -16, 0, 0 },
		Head = { -10, 0, -14 },
		Sway = { What = "Head", By = { 8, 0, 0 }, Every = 5.2 },
	},
	Grab = {
		Order = 8,
		Seconds = 1.5,
		In = 0.16,
		Out = 0.7,
		Right = "At",
		Left = "At",
		RightOut = 20,
		LeftOut = 20,
		Chest = { -12, 0, 0 },
		Faces = true,
	},
	Scare = { -- the face in ScareController: both hands beside it, coming at the camera
		Order = 9,
		In = 0.16,
		Out = 0.3,
		Right = { 0.12, 0.4, 0.34 },
		Left = { 0.2, 0.3, 0.42 },
		RightOut = 58,
		LeftOut = 50,
		Chest = { -10, 0, 0 },
		Head = { 0, 0, 9 },
	},
	Floor = { -- he cannot bear the light
		Order = 6,
		In = 0.7,
		Out = 1.8,
		Chest = { -7, 0, 0 },
		Head = { -76, 0, 0 },
	},

	-- Now and then
	Watch = {
		Order = 3,
		Seconds = 1.9,
		In = 0.4,
		Out = 0.4,
		Left = { -0.34, -0.22, 0.52 },
		LeftOut = 45,
		Head = { -24, 14, 0 },
	},
	Neck = {
		Order = 3,
		Seconds = 2.0,
		In = 0.45,
		Out = 0.45,
		Right = { -0.24, 0.24, -0.05 },
		RightOut = 85,
		Head = { -10, -8, -6 },
		Sway = { What = "Right", By = { 0, 0.05, 0 }, Every = 0.5 },
	},
	Yawn = {
		Order = 3,
		Seconds = 2.6,
		In = 0.6,
		Out = 0.6,
		Right = { -0.46, 0.12, 0.42 },
		RightOut = 40,
		Head = { 13, 0, 4 },
		Chest = { 5, 0, 0 },
	},
	Stretch = {
		Order = 3,
		Seconds = 2.8,
		In = 0.7,
		Out = 0.7,
		Right = { 0.0, -0.6, -0.12 },
		Left = { 0.0, -0.6, -0.12 },
		RightOut = 88,
		LeftOut = 88,
		Chest = { 13, 0, 0 },
		Head = { 8, 0, 0 },
	},
	Tap = { -- impatient: arms crossed, looking at the time
		Order = 2,
		In = 0.5,
		Out = 0.4,
		Right = { -0.62, -0.42, 0.45 },
		Left = { -0.56, -0.5, 0.36 },
		RightOut = 30,
		LeftOut = 30,
		Head = { 4, 0, 6 },
		Sway = { What = "Head", By = { 3, 0, 0 }, Every = 0.7 },
	},

	-- Talking: one hand, then the other. Chosen by turns.
	TalkRight = {
		Order = 5,
		Seconds = 1.5,
		In = 0.3,
		Out = 0.4,
		Right = { 0.1, -0.42, 0.55 },
		RightOut = 25,
		Head = { -3, 0, 0 },
		Sway = { What = "Right", By = { 0.06, 0.09, 0.05 }, Every = 0.6 },
	},
	TalkLeft = {
		Order = 5,
		Seconds = 1.5,
		In = 0.3,
		Out = 0.4,
		Left = { 0.12, -0.46, 0.5 },
		LeftOut = 25,
		Head = { 0, 0, 4 },
		Sway = { What = "Left", By = { 0.07, 0.07, 0.05 }, Every = 0.7 },
	},
	Shrug = {
		Order = 6,
		Seconds = 1.3,
		In = 0.22,
		Out = 0.4,
		Right = { 0.34, -0.4, 0.5 },
		Left = { 0.34, -0.4, 0.5 },
		RightOut = 10,
		LeftOut = 10,
		Head = { 3, 0, 9 },
	},

	-- With things in the store
	Cradle = { -- what a customer has picked, held against the chest
		Order = 4,
		In = 0.35,
		Out = 0.3,
		Low = true,
		Left = { -0.3, -0.5, 0.42 },
		LeftOut = 20,
	},
	Browse = {
		Order = 3,
		In = 0.5,
		Out = 0.35,
		Right = { -0.4, 0.04, 0.4 }, -- hand at the chin
		RightOut = 12,
		Head = { -7, 0, 4 },
	},
	Reach = {
		Order = 7,
		Seconds = 0.95,
		In = 0.3,
		Out = 0.36,
		Right = "At",
		RightOut = 12,
		Chest = { -6, 0, 0 },
		Faces = true,
	},
	Put = {
		Order = 7,
		Seconds = 1.0,
		In = 0.32,
		Out = 0.4,
		Right = "At",
		Left = "At",
		RightOut = 15,
		LeftOut = 15,
		Chest = { -9, 0, 0 },
		Faces = true,
	},
	Catch = {
		Order = 7,
		Seconds = 1.1,
		In = 0.14,
		Out = 0.55,
		Right = "At",
		Left = "At",
		RightOut = 30,
		LeftOut = 30,
		Chest = { -16, 0, 0 },
		Faces = true,
	},
	RoomKey = { -- a key of the motel, held up so that its number can be read
		Order = 2,
		In = 0.3,
		Out = 0.3,
		Low = true,
		Right = { 0.02, -0.34, 0.6 },
		RightOut = 14,
		Eye = { Right = { 0.02, -0.34, 0.8 } },
	},
	-- At the coffee counter
	Sip = { -- the cup goes up to the mouth and down again, always level
		RightLevel = true,
		Order = 4,
		In = 0.6,
		Out = 0.5,
		Low = true,
		Right = { -0.3, -0.06, 0.56 },
		RightOut = 34,
		Sway = { What = "Right", By = { 0, 0.17, -0.1 }, Every = 5.4 },
	},
	Eat = { -- from the plate and back
		Order = 4,
		In = 0.5,
		Out = 0.5,
		Low = true,
		Right = { -0.26, -0.1, 0.56 },
		RightOut = 34,
		Head = { -10, 0, 0 },
		Sway = { What = "Right", By = { 0, 0.2, -0.14 }, Every = 2.6 },
	},
	Pay = {
		Order = 7,
		Seconds = 0.9,
		In = 0.28,
		Out = 0.35,
		Right = "At",
		RightOut = 10,
		Chest = { -5, 0, 0 },
	},

	-- What the crew does
	Box = {
		Order = 4,
		In = 0.18,
		Out = 0.2,
		Low = true,
		Right = "Box",
		Left = "Box",
		RightOut = 35,
		LeftOut = 35,
		Chest = { 5, 0, 0 },
	},
	Torch = { -- the flashlight, in the hand that is not needed for doors and buttons
		Order = 3,
		In = 0.24,
		Out = 0.3,
		Low = true,
		Left = { -0.08, -0.44, 0.52 },
		LeftOut = 14,
		Eye = { Left = { 0.4, -0.5, 0.78 } },
	},
	Paper = { -- a page, held up to read
		Order = 8,
		In = 0.3,
		Out = 0.25,
		Right = { -0.32, -0.2, 0.62 },
		RightOut = 20,
		Head = { -14, 0, 0 },
		Eye = { Right = { 0.36, -0.6, 0.86 } }, -- by its lower corner. See PaperController
	},
	Register = { -- one hand on the counter
		Order = 2,
		In = 0.3,
		Out = 0.25,
		Left = { 0.0, -0.62, 0.56 },
		LeftOut = 20,
		Chest = { -5, 0, 0 },
	},
	Key = { -- a press on the register
		Order = 7,
		Seconds = 0.42,
		In = 0.09,
		Out = 0.2,
		Right = "At",
		RightOut = 12,
		Faces = true,
	},
	Use = { -- any quick use of a thing
		Order = 7,
		Seconds = 0.55,
		In = 0.12,
		Out = 0.25,
		Right = "At",
		RightOut = 12,
		Faces = true,
	},
	Door = { -- the lever, and a push
		Order = 7,
		Seconds = 0.85,
		In = 0.14,
		Out = 0.36,
		Right = "At",
		RightOut = 14,
		Chest = { -5, 0, 0 },
		Faces = true,
	},
	Generator = {
		Order = 6,
		In = 0.2,
		Out = 0.25,
		Right = "At",
		Left = "At",
		RightOut = 25,
		LeftOut = 25,
		Crouch = 0.2,
		Chest = { -14, 0, 0 },
		Faces = true,
		Sway = { What = "Right", By = { 0, 0.14, -0.3 }, Every = 0.62 },
	},
	-- Bent over an engine or a wheel, and it takes strength.
	Repair = {
		Order = 6,
		In = 0.22,
		Out = 0.28,
		Right = "At",
		Left = "At",
		RightOut = 30,
		LeftOut = 18,
		Crouch = 0.16,
		Chest = { -26, 0, 0 },
		Faces = true,
		Sway = { What = "Right", By = { 0.12, 0.09, -0.06 }, Every = 0.85 },
	},
	Revive = {
		Order = 6,
		In = 0.25,
		Out = 0.3,
		Right = "At",
		Left = "At",
		RightOut = 20,
		LeftOut = 20,
		Crouch = 0.52,
		Chest = { -34, 0, 0 },
		Faces = true,
		Sway = { What = "Left", By = { 0, 0.05, 0.05 }, Every = 1.1 },
	},
	FuelPump = {
		Order = 6,
		In = 0.15,
		Out = 0.25,
		Right = "At",
		RightOut = 12,
		Chest = { -4, 0, 0 },
		Faces = true,
	},
	Shelf = {
		Order = 6,
		In = 0.15,
		Out = 0.25,
		Right = "At",
		RightOut = 12,
		Chest = { -8, 0, 0 },
		Faces = true,
		Sway = { What = "Right", By = { 0, 0.03, -0.22 }, Every = 0.3 },
	},
	SupplyCrate = {
		Order = 6,
		In = 0.14,
		Out = 0.2,
		Right = "At",
		Left = "At",
		RightOut = 25,
		LeftOut = 25,
		Crouch = 0.3,
		Chest = { -20, 0, 0 },
		Faces = true,
	},
	Winded = { -- just got away
		Order = 1,
		In = 0.5,
		Out = 1.2,
		Chest = { -11, 0, 0 },
		Head = { -5, 0, 0 },
		Sway = { What = "Chest", By = { 4, 0, 0 }, Every = 1.0 },
	},

	-- Quick messages, so that a teammate sees them as well
	CallHelp = {
		Order = 8,
		Seconds = 2.2,
		In = 0.2,
		Out = 0.35,
		Right = { 0.3, 0.86, 0.16 },
		RightOut = 20,
		Head = { 6, 0, 0 },
		Eye = { Right = { 0.42, 0.06, 0.66 } },
		Sway = { What = "Right", By = { 0.24, 0, 0 }, Every = 0.6 },
	},
	CallWatch = {
		Order = 8,
		Seconds = 1.9,
		In = 0.18,
		Out = 0.35,
		Right = "At",
		RightOut = 10,
		Faces = true,
	},
	CallComing = {
		Order = 8,
		Seconds = 1.2,
		In = 0.18,
		Out = 0.3,
		Right = { 0.18, 0.3, 0.42 },
		RightOut = 15,
		Eye = { Right = { 0.34, -0.14, 0.66 } },
		Sway = { What = "Head", By = { 8, 0, 0 }, Every = 0.6 },
	},
	CallHide = {
		Order = 8,
		Seconds = 1.9,
		In = 0.18,
		Out = 0.35,
		Right = { 0.2, -0.4, 0.6 },
		Left = { 0.2, -0.4, 0.6 },
		RightOut = 10,
		LeftOut = 10,
		Eye = { Right = { 0.32, -0.3, 0.66 }, Left = { 0.32, -0.3, 0.66 } },
		Crouch = 0.14,
		Chest = { -8, 0, 0 },
		Sway = { What = "Both", By = { 0, 0.14, 0 }, Every = 0.5 },
	},
}

for name, style in Styles do
	if style.Ticks then
		radians(style.Ticks, { "Turn" })
	end
	if style.Paws then
		radians(style.Paws, { "Splay", "ElbowsOut" })
	end
	radians(style, {
		"Splay",
		"HipTurn",
		"HipRoll",
		"Hunch",
		"Lean",
		"BreathSize",
		"ArmSwing",
		"ArmOut",
		"Elbow",
		"Head",
		"MostLook",
	})
	if name ~= "Base" then
		setmetatable(style, { __index = Styles.Base })
	end
	table.freeze(style)
end
for _, pose in Poses do
	radians(pose, { "Chest", "Head", "RightOut", "LeftOut" })
	for _, key in { "Right", "Left" } do
		if type(pose[key]) == "table" then
			pose[key] = Vector3.new(pose[key][1], pose[key][2], pose[key][3])
		end
		if pose.Eye and pose.Eye[key] then
			pose.Eye[key] = Vector3.new(pose.Eye[key][1], pose.Eye[key][2], pose.Eye[key][3])
		end
	end
	if pose.Eye then
		table.freeze(pose.Eye)
	end
	if pose.Sway then
		local by = pose.Sway.By
		by = Vector3.new(by[1], by[2], by[3])
		pose.Sway.By = if pose.Sway.What == "Head" or pose.Sway.What == "Chest" then by * math.rad(1) else by
		table.freeze(pose.Sway)
	end
	table.freeze(pose)
end

-- How a caught player lies: { up, left, tilt } for each joint, in degrees. They lie on their front, so arms and
-- legs go to the side and not forward, which is the floor.
local Lying = {
	Waist = { 0, 6, 5 },
	Neck = { 20, 52, 0 },
	RightShoulder = { 3, 0, 146 },
	RightElbow = { 0, 0, 34 },
	RightWrist = { 0, 0, 0 },
	LeftShoulder = { 0, 0, -20 },
	LeftElbow = { 0, 0, -12 },
	LeftWrist = { 0, 0, 0 },
	RightHip = { 6, 0, 52 },
	RightKnee = { -6, 0, -78 },
	RightAnkle = { -58, 0, 0 },
	LeftHip = { 0, 0, -9 },
	LeftKnee = { -3, 0, 0 },
	LeftAnkle = { -64, 0, 0 },
}
for joint, turn in Lying do
	Lying[joint] = CFrame.fromOrientation(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3])) :: any
end

-- Taking the money looks the same as any other key, but it is heard. See WorldSoundController.
Poses.Till, Poses.Card = Poses.Key, Poses.Key

return table.freeze({
	Styles = table.freeze(Styles),
	Poses = table.freeze(Poses),

	Lying = table.freeze(Lying),

	-- What players feel when they move. Added to the walk of their own avatar, never instead of it.
	Player = table.freeze({
		LeanForward = math.rad(5), -- while speeding up; back while stopping
		LeanTurn = math.rad(6), -- into a turn
		LeanSpeed = 9,
		LyingDip = 0.08, -- leg lengths
		LandingDip = 0.2, -- leg lengths, after a jump
		HuntedLean = math.rad(7),
		WindedSeconds = 7,
		LookRange = 18,
		MostLook = math.rad(65),
		LookSpeed = 9,
		Crouch = 0.62, -- leg lengths
		CrouchBend = math.rad(20),
	}),

	Seat = table.freeze({
		Cushion = 0.24, -- from the seat up to the hips
		Back = 0.12, -- the hips are so far behind the middle of the stool
		Rail = 0.68, -- where the feet are: over the floor...
		Ahead = 0.82, -- ...and in front of the stool
		Wide = 1.3, -- how far the knees are apart, compared with the hips
	}),

	-- Where a box is carried, from the root part of whoever carries it. Its owner sees it lower: see OwnView.
	BoxPlace = CFrame.new(0, -0.1, -1.7),
	-- And a tray with coffee and pie, higher and closer.
	TrayPlace = CFrame.new(0, 0.05, -1.45),

	-- Beyond `Near` studs from the camera the simple animation takes over, completely from `Far` on.
	Near = 75,
	Far = 95,
	-- The step a customer finishes after the server says it stopped, in seconds, and how far it may be
	-- carried without stepping before it counts as sliding.
	StopSeconds = 0.45,
	SlideStuds = 2,
})
