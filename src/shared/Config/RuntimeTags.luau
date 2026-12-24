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
	]]
	Customer = "Customer",
	-- The Attendant's body.
	Attendant = "Attendant",
	--[[
		A car. Attributes: Lane, Leg ("Arriving" | "Leaving"), LegStartedAt, LegDuration.
		Clients draw the drive themselves from these, so it is smooth.
	]]
	Vehicle = "Vehicle",
})
