--[[
	Goals the whole crew shares. Each shift gets one from every group, and avoids last shift's goals.

	Kind    Reach   get Need or more
	        Limit   stay at Need or fewer until sunrise
	        Level   have Need or more at sunrise
	Need    for one player over a full night. With Scales, it follows the length of the shift and the
	        number of players, in the same way customers do.
	Text    {n} is the number needed
	TextNone  used instead when the number is 0. Only goals that have it can come out as 0

	A near-perfect crew does about twice as much as these ask, so a good crew reaches most of them.

	The Id is also what is counted. See Logic/Goals and TeamService.
]]
return table.freeze({
	Groups = {
		{
			{
				Id = "Served",
				Kind = "Reach",
				Need = 13,
				Scales = true,
				Text = "Serve {n} customers",
			},
			{ Id = "Refueled", Kind = "Reach", Need = 5, Scales = true, Text = "Send off {n} cars" },
			{
				Id = "Restocked",
				Kind = "Reach",
				Need = 40,
				Scales = true,
				Text = "Put {n} items on shelves",
			},
		},
		{
			-- NeedsAnomalies: impossible on a calm test shift.
			{
				Id = "Reported",
				Kind = "Reach",
				Need = 4,
				Scales = true,
				NeedsAnomalies = true,
				Text = "Report {n} who are not people",
			},
			{ Id = "Reputation", Kind = "Level", Need = 80, Text = "End with a reputation of {n}" },
		},
		{
			{
				Id = "WalkedOut",
				Kind = "Limit",
				Need = 3,
				Scales = true,
				Text = "Lose no more than {n} customers",
			},
			-- Alone: nobody. For a crew: once, because more people are out there to be caught.
			{
				Id = "Downed",
				Kind = "Limit",
				Need = 0.45,
				Scales = true,
				Text = "No more than {n} caught",
				TextNone = "Nobody gets caught",
			},
		},
	},
	FullNightSeconds = 18 * 60, -- the length the numbers above are for
})
