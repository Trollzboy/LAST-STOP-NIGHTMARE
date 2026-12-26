-- Working together: idle players, quick messages, pay and titles.
return table.freeze({
	Away = table.freeze({
		AfterSeconds = 120, -- no movement and no button for this long
		MovedStuds = 3, -- this far counts as moving
	}),

	--[[
		Quick messages, for players who cannot type or talk.
		  Marks   also marks the nearest customer, unless the player is down or hiding
		  Names   {name} is the nearest regular who is at their place. Nobody says there is none. Only on nights
		          with false regulars (ImpostorConfig.FromNight)
	]]
	CallOuts = {
		{ Button = "Help!", Text = "I need help", Pose = "CallHelp" },
		{ Button = "Watch this one", Text = "Watch this customer", Marks = true, Pose = "CallWatch" },
		{ Button = "On my way", Text = "On my way", Pose = "CallComing" },
		{ Button = "Hide!", Text = "It is close. Hide!", Pose = "CallHide" },
		{
			Button = "Who is here",
			Text = "{name} is here with me",
			Nobody = "No regular is here",
			Names = true,
			Pose = "CallWatch",
		},
	},
	MarkRange = 22, -- how near a customer must be for "Watch this one"

	--[[
		Coins for one player. Everyone is paid the same for each hour they were there, however much they did
		and however many they are, so nobody competes for customers. Work in the own job adds a small bonus on top:
		see JobConfig.
	]]
	Pay = table.freeze({
		PerHour = 10,
		PerGoal = 15, -- for a whole night; less for part of one
		Grades = table.freeze({ S = 1.5, A = 1.25, B = 1.1, C = 1, D = 0.9, F = 0.5, ["-"] = 0.5 }),
	}),

	-- Shown at the end of a shift. One each, and no coins, so helping is never the wrong choice.
	Titles = {
		{ Kind = "Revived", Title = "Lifesaver", Detail = "helped {n} up", Weight = 3 },
		{ Kind = "Reported", Title = "Sharpest eye", Detail = "{n} right calls", Weight = 2 },
		{ Kind = "Fixed", Title = "Handy", Detail = "fixed {n} things", Weight = 1.5 },
		{ Kind = "Served", Title = "Face of the store", Detail = "served {n}", Weight = 1 },
		{ Kind = "Poured", Title = "Keeper of the pot", Detail = "{n} at the coffee counter", Weight = 1.6 },
		{ Kind = "Hosted", Title = "Night clerk", Detail = "{n} at the motel", Weight = 1.7 },
		{ Kind = "Refueled", Title = "Pump captain", Detail = "refueled {n}", Weight = 1 },
		{ Kind = "Repaired", Title = "Roadside saver", Detail = "repaired {n}", Weight = 1.8 },
		{ Kind = "Restocked", Title = "Shelf filler", Detail = "stocked {n} items", Weight = 1 },
	},
})
