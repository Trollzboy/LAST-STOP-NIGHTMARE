--[[
	The coffee counter. Whoever feels like it works there: guests sit down, say what they want, and a player brews,
	carries and serves it. Money is in cents, times in seconds. See docs/COFFEE.md.
]]
return table.freeze({
	-- What can be on a tray. One of each at most.
	Things = table.freeze({
		Cup = table.freeze({ Name = "coffee", Price = 175 }),
		Pie = table.freeze({ Name = "pie", Price = 350 }),
	}),
	Order = table.freeze({ "Cup", "Pie" }), -- how they are listed

	--[[
		What a guest may ask for.
		  Wants   names from Things
		  Weight  how common
		  Line    what they say: a name in Lines of Config/Customers
	]]
	Orders = table.freeze({
		{ Wants = { "Cup" }, Weight = 4, Line = "OrderCup" },
		{ Wants = { "Pie" }, Weight = 2, Line = "OrderPie" },
		{ Wants = { "Cup", "Pie" }, Weight = 3, Line = "OrderBoth" },
	}),

	FromNight = 2, -- the first night guests come. Night 1 is for learning the register

	BrewSeconds = 9, -- for one pot. It stands still while the power is off
	PotCups = 5,

	--[[
		By the number of players, 1 to 4. A guest at this counter comes in place of a shopper, so a night does not get
		busier because of it. Alone it is rare, and they wait a long time.
		  Share     of those who would have been shoppers
		  Most      at the counter at once
		  Patience  times what this kind of customer has at the register
	]]
	Crew = table.freeze({
		{ Share = 0.12, Most = 1, Patience = 2 },
		{ Share = 0.28, Most = 2, Patience = 1.3 },
		{ Share = 0.32, Most = 3, Patience = 1.1 },
		{ Share = 0.34, Most = 3, Patience = 1 },
	}),

	StaySeconds = { 13, 22 }, -- after they have been served
	PieSeconds = 8, -- until the slice is eaten
	SitSeconds = 0.75, -- from beside the stool onto it, and down again
	Beside = 2.45, -- studs from the middle of the stool to where they stand up
	Range = 7, -- for all three prompts
})
