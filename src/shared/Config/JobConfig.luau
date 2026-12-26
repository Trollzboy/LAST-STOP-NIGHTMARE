--[[
	The four jobs a player can choose in the lobby. Nobody is locked into one: everybody can do everything, always. In
	their own job their hands are quicker, and they get a small bonus for what they did there. See docs/JOBS.md.

	Never change an Id, and add new jobs only at the end: the number of the chosen one is saved.
	  Name, Short  what it is called, and what it is about in one line
	  Kinds        prompts that take them less long to use. See InteractionService
	  Points       coins for each thing they did, by what TeamService counts
	  Tasks        entries of the to-do list that come first for them. See Logic/Objectives
	  FromNight    the first night there is this work
]]
return table.freeze({
	Jobs = table.freeze({
		table.freeze({
			Id = "Clerk",
			Name = "Clerk",
			Short = "The register, the shelves, and who is not a person",
			Icon = "Barcode",
			Kinds = { "Shelf", "SupplyCrate", "Register" },
			Points = { Served = 0.5, Reported = 1, Restocked = 0.1 },
			Tasks = { "Register", "Shelves", "Cameras" },
			FromNight = 1,
		}),
		table.freeze({
			Id = "Barista",
			Name = "Coffee counter",
			Short = "Coffee and pie for whoever sits down",
			Icon = "Cup",
			Kinds = { "CoffeeMachine", "PieStand", "CoffeeSeat" },
			Points = { Poured = 1.5 },
			Tasks = { "Coffee" },
			FromNight = 2,
		}),
		table.freeze({
			Id = "Porter",
			Name = "Motel desk",
			Short = "Keys at the desk, clean linen for the rooms",
			Icon = "Bed",
			Kinds = { "MotelDesk", "MotelKey", "MotelRoom", "LinenCart" },
			Points = { Hosted = 1.5 },
			Tasks = { "Motel", "Towels", "Rooms" },
			FromNight = 3,
		}),
		table.freeze({
			Id = "Mechanic",
			Name = "Mechanic",
			Short = "The pumps, broken cars and the generator",
			Icon = "Wrench",
			Kinds = { "FuelPump", "Repair", "PartsBench", "Generator" },
			Points = { Refueled = 0.5, Repaired = 2, Fixed = 1 },
			Tasks = { "Pumps", "Repair", "Power" },
			FromNight = 1,
		}),
	}),
	Setting = "Trade", -- the name the choice is saved under, with the options

	HoldShare = 0.6, -- of the time a button is held, in the own job
	MostBonus = 12, -- coins for one night. A goal is worth 15, so nobody has to stay in their place for it
	Order = table.freeze({ "Clerk", "Mechanic", "Barista", "Porter" }), -- who gets which, without having chosen
})
