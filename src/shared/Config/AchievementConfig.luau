--[[
	Achievements, in the order players see them. Each is one number reaching Need.

	Stat   what is counted. The first group is counted by Logic/Progress at the end of a night;
	       the others are the kinds of work TeamService.credit is given
	Coins  given once
]]
return table.freeze({
	{
		Id = "FirstNight",
		Title = "First night",
		Detail = "Survive a night",
		Stat = "Nights",
		Need = 1,
		Coins = 25,
	},
	{
		Id = "Regular",
		Title = "Regular",
		Detail = "Survive 7 nights",
		Stat = "Nights",
		Need = 7,
		Coins = 100,
	},
	{
		Id = "Veteran",
		Title = "Night owl",
		Detail = "Survive 30 nights",
		Stat = "Nights",
		Need = 30,
		Coins = 250,
	},
	{
		Id = "Perfect",
		Title = "By the book",
		Detail = "Survive with every goal reached",
		Stat = "PerfectNights",
		Need = 1,
		Coins = 50,
	},
	{
		Id = "TopGrade",
		Title = "Spotless",
		Detail = "Survive with grade S",
		Stat = "TopNights",
		Need = 1,
		Coins = 50,
	},
	{
		Id = "Untouched",
		Title = "Never seen",
		Detail = "Survive 3 nights without being caught",
		Stat = "UntouchedNights",
		Need = 3,
		Coins = 50,
	},
	{
		Id = "Flawless",
		Title = "Nobody fooled you",
		Detail = "Turn away everyone who is not a person, with grade A or S",
		Stat = "FlawlessNights",
		Need = 1,
		Coins = 100,
	},
	{
		Id = "FullCrew",
		Title = "Full crew",
		Detail = "Survive with four players",
		Stat = "FullCrewNights",
		Need = 1,
		Coins = 50,
	},
	{
		Id = "Reporter",
		Title = "Sharp eyes",
		Detail = "Make 25 right reports",
		Stat = "Reported",
		Need = 25,
		Coins = 75,
	},
	{
		Id = "Lifesaver",
		Title = "Lifesaver",
		Detail = "Help 5 players up",
		Stat = "Revived",
		Need = 5,
		Coins = 50,
	},
	{ Id = "Handy", Title = "Handy", Detail = "Fix 15 things", Stat = "Fixed", Need = 15, Coins = 50 },
	{
		Id = "Server",
		Title = "Next, please",
		Detail = "Serve 200 customers",
		Stat = "Served",
		Need = 200,
		Coins = 75,
	},
	{
		Id = "Fueler",
		Title = "Fill it up",
		Detail = "Refuel 60 cars",
		Stat = "Refueled",
		Need = 60,
		Coins = 50,
	},
	{
		Id = "Stocker",
		Title = "Shelf life",
		Detail = "Stock 500 items",
		Stat = "Restocked",
		Need = 500,
		Coins = 50,
	},
})
