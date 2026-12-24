--[[
	Upgrades for the station. A player buys and keeps them; the station has the best of what the crew owns.

	Base       the number the game uses without the upgrade
	Value      the number it uses instead
	Cost       coins
	FromLevel  the player level needed to buy it
	Text       what it does, for players

	What each number does is up to the code that asks UpgradeService.value(Id).
]]
return table.freeze({
	{
		Id = "Storage",
		Name = "Bigger boxes",
		Base = 12, -- items in one box carried from storage
		Levels = {
			{ Value = 18, Cost = 80, FromLevel = 1, Text = "Carry 18 items in one box" },
			{ Value = 24, Cost = 240, FromLevel = 5, Text = "Carry 24 items in one box" },
		},
	},
	{
		Id = "Lighting",
		Name = "Emergency lights",
		Base = 1, -- brightness in a blackout
		Levels = {
			{ Value = 1.7, Cost = 80, FromLevel = 2, Text = "Brighter in a blackout" },
			{ Value = 2.6, Cost = 240, FromLevel = 5, Text = "Much brighter in a blackout" },
		},
	},
	{
		Id = "Cameras",
		Name = "Camera signal",
		Base = 60, -- seconds until the picture comes back by itself
		Levels = {
			{ Value = 35, Cost = 120, FromLevel = 2, Text = "Lost pictures return in 35 seconds" },
			{ Value = 15, Cost = 320, FromLevel = 6, Text = "Lost pictures return in 15 seconds" },
		},
	},
	{
		Id = "RearExit",
		Name = "Rear exit closer",
		Base = math.huge, -- seconds until the rear exit shuts by itself
		Levels = {
			{ Value = 22, Cost = 120, FromLevel = 3, Text = "Shuts itself after 22 seconds" },
			{ Value = 9, Cost = 320, FromLevel = 6, Text = "Shuts itself after 9 seconds" },
		},
	},
	{
		Id = "Generator",
		Name = "Generator",
		Base = math.huge, -- seconds until the power comes back by itself
		Levels = {
			{ Value = 60, Cost = 160, FromLevel = 3, Text = "Restarts itself after 60 seconds" },
			{ Value = 30, Cost = 420, FromLevel = 7, Text = "Restarts itself after 30 seconds" },
		},
	},
	{
		Id = "Doors",
		Name = "Reinforced doors",
		Base = 2.5, -- seconds a closed door holds the Attendant up
		Levels = {
			{ Value = 5, Cost = 200, FromLevel = 4, Text = "Closed doors hold it for 5 seconds" },
			{ Value = 8, Cost = 500, FromLevel = 8, Text = "Closed doors hold it for 8 seconds" },
		},
	},
})
