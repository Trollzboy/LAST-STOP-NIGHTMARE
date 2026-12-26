-- Tunable numbers for running the station. Money is in cents, times in real seconds.
return table.freeze({
	ShelfCapacity = 6,
	ShelfStartStock = 5,

	FuelPricePerGallon = 350,
	FuelGallonsPerSecond = 1,
	FuelMinGallons = 5,
	FuelMaxGallons = 14,

	-- Reputation runs from 0 to 100. The shift fails at 0.
	ReputationStart = 60,
	ReputationMax = 100,
	Reputation = table.freeze({
		Served = 2,
		Refueled = 2,
		Repaired = 3,
		WalkedOut = -8,
		SoldOut = -2,
		WrongChange = -3,

		-- Decisions about customers. An anomaly you serve costs no reputation: it raises Threat instead.
		Reported = 4,
		Refused = 1,
		WrongRule = -3,
		ServedAnomaly = 0,
		RefusedWrongly = -4,
		ReportedWrongly = -6,
	}),

	--[[
		The best grade a night can still get, by the share of impostors that were let in. The first line whose
		Below is not reached counts. Someone alone lets about 3 in 10 through (StoryConfig.BadFrom), so that much
		is still an S, and from half on the town is lost.
	]]
	GradeCeilings = table.freeze({
		{ Below = 0.34, Grade = "S" },
		{ Below = 1 / 2, Grade = "A" },
		{ Below = 3 / 4, Grade = "B" },
		{ Below = math.huge, Grade = "C" },
	}),
	OneSlip = "A", -- one alone never costs more than this, however few there were

	Arrivals = table.freeze({
		FirstAfter = 6,
		IntervalAtStart = 26, -- average gap for one player at midnight...
		IntervalAtEnd = 17, -- ...and just before the last customer
		ExtraPerPlayer = 0.45, -- each extra player brings 45% more customers
		Jitter = 0.25, -- gaps vary by up to this much either way
		LastCall = 0.92, -- nobody new arrives after this fraction of the shift
		DriverChance = 0.3,
		ShoppersForOne = 4, -- most shoppers on the map at once...
		ShoppersPerExtra = 1, -- ...plus this many for each extra player
		MaxShoppers = 7,
	}),
})
