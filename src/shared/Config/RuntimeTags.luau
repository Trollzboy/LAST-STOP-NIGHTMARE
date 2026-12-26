-- Tags the server puts on things it creates, so clients can find and decorate them.
return table.freeze({
	--[[
		A customer's body: a walking character or a car. Attributes:
		  BubblePart    name of the part speech floats above
		  Speech        what they last said; SpeechSerial goes up each time they speak
		  Patience      0 to 1 while waiting for service, otherwise nil
		  VisitId       a number clients use to say which customer they mean (walking customers only)
		  MarkedBy      names of the players who marked them, or nil
		These are for looks only, and walking customers and the Attendant have them:
		  Style         whose clothes and movement: a name in MotionConfig.Styles
		  Moving        true while its legs walk, otherwise nil
		  Act, ActAt, ActSerial, Doing, DoingAt   what its hands do. See server/Acts
		  Goods, GoodsAt   what it has picked. See client/Motion/Goods
		  Tips          true while the cup in its hand is held at a slant
		  Silent        true if its radio does not answer steps. See ResidentConfig
		  Seat, WalkFrom, WalkTo, WalkAt, WalkSeconds   on a stool at the coffee counter, and on the way onto it and
		                   down again, or through a door of the motel. As for a resident
	]]
	Customer = "Customer",
	--[[
		One of the people of the motel and the coffee counter. See ResidentConfig. They have BubblePart, Speech,
		SpeechSerial, Style and Moving like a customer, and also:
		  Seat      how high the seat is that they sit on, over the floor
		  Errand    what they want at the counter tonight, a number in ResidentConfig. Also while they are a customer
		  Listens   true while they answer somebody
		  Hushed    true while they look down and say nothing
		  Stares    goes up each time they are asked about something they do not blink at
		  WalkFrom, WalkTo, WalkAt, WalkSeconds   a straight walk that began at a server time. Clients draw it
		                                          themselves, so it is smooth
	]]
	Resident = "Resident",
	--[[
		One of the three ghosts. See GhostConfig. Attributes:
		  Style     which of them, as for a resident
		  At        where its feet are and which way it looks. Clients move the body there, but not while they look
		  Moving    true while it walks
		  Lit       true while a flashlight shines on it
		  Follows   the UserId of the player it follows
		  Leaves    how it goes: a name in GhostConfig.Fades. LeavesAt: since when; LeavesTo: the way it backs off
	]]
	Ghost = "Ghost",
	--[[
		One of the three creatures. See CreatureConfig. Attributes:
		  Style     which of them, as for a resident
		  At        where its feet are and which way it looks, while it stands
		  WalkFrom, WalkTo, WalkSeconds, WalkAt   the newest straight piece of its way. It can begin a moment from
		                                          now: until then the piece before it goes on. Nil while it stands
		  Moving    true while it walks
		  Act, ActAt, ActSerial, Doing, DoingAt   as for a customer
	]]
	Creature = "Creature",
	-- The Attendant's body.
	Attendant = "Attendant",
	--[[
		A car. Attributes: Lane, Leg ("Arriving" | "Leaving"), LegStartedAt, LegDuration, and Fault while something is
		wrong with it, a name in RepairConfig.Faults.
		Clients draw the drive themselves from these, so it is smooth.
	]]
	Vehicle = "Vehicle",
	-- On a broken car, where the hands go. Wants: a name in RepairConfig.Parts, once somebody has looked at it.
	Repair = "Repair",
})
