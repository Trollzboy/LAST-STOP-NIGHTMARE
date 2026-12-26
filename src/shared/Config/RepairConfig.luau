--[[
	The mechanic's work: cars that break down. One stops at a pump, a player looks at what is wrong, gets the part from
	the bench in front of the store and fits it. Whoever feels like it does it. Money is in cents, times in seconds.
	See docs/MECHANIC.md.
]]
return table.freeze({
	-- What is on the bench, and what can be carried: one at a time, in both hands.
	Parts = table.freeze({
		Battery = table.freeze({ Name = "battery", One = "a battery" }),
		Tyre = table.freeze({ Name = "wheel", One = "a wheel" }),
		Oil = table.freeze({ Name = "oil", One = "oil" }),
	}),
	Order = table.freeze({ "Battery", "Tyre", "Oil" }), -- on the bench, from the left

	--[[
		What can be wrong with a car. It can be seen before anybody looks: that is for those who know their cars.
		  Needs   the name of a part
		  Price   for the part and the work
		  Line    what the driver says: a name in Lines of Config/Customers
		  Found   what whoever looks at it finds
		  Work    what the button says
	]]
	Faults = table.freeze({
		Battery = table.freeze({
			Needs = "Battery",
			Price = 5500,
			Weight = 3,
			Line = "FaultBattery",
			Found = "The battery is dead",
			Work = "Fit the battery",
		}),
		Tyre = table.freeze({
			Needs = "Tyre",
			Price = 6500,
			Weight = 3,
			Line = "FaultTyre",
			Found = "A flat tire. It needs a new wheel",
			Work = "Change the wheel",
		}),
		Oil = table.freeze({
			Needs = "Oil",
			Price = 3500,
			Weight = 2,
			Line = "FaultOil",
			Found = "It has no oil left",
			Work = "Fill in the oil",
		}),
	}),

	FromNight = 2, -- the first night a car breaks down
	LookSeconds = 1.2, -- the button is held this long to look,
	FitSeconds = 4, -- and this long to fit the part
	Range = 8, -- at the car
	BenchRange = 6,

	--[[
		By the number of players, 1 to 4. A broken car comes in place of one that wants fuel, and never two at once.
		It keeps its pump until it is repaired, so the other cars have only one.
		  Share     of the cars
		  Patience  times what a driver has who wants fuel
	]]
	Crew = table.freeze({
		{ Share = 0.1, Patience = 2.4 },
		{ Share = 0.16, Patience = 1.8 },
		{ Share = 0.2, Patience = 1.5 },
		{ Share = 0.22, Patience = 1.4 },
	}),
})
