--[[
	What a player can choose in the Options window. Saved with their progress as the number of the choice.
	Never change an Id, and add new choices only at the end.
]]
return table.freeze({
	{
		Id = "Brightness",
		Name = "Brightness",
		Detail = "How bright the picture is",
		Choices = { "Darker", "Normal", "Brighter", "Brightest" },
		Default = 2,
	},
	{
		Id = "Effects",
		Name = "Fog and dust",
		Detail = "Fewer runs smoother",
		Choices = { "Full", "Fewer" },
		Default = 1,
	},
	-- The volume of everything is in Roblox's own menu.
	{
		Id = "Background",
		Name = "Background sound",
		Detail = "Music, wind and machines",
		Choices = { "Off", "Quiet", "Full" },
		Default = 3,
	},
	{
		Id = "Voices",
		Name = "Voices",
		Detail = "Customers speak aloud",
		Choices = { "Off", "Quiet", "Full" },
		Default = 3,
	},
	{
		Id = "Sudden",
		Name = "Sudden sounds",
		Detail = "How loud the scares are",
		Choices = { "Full", "Softer" },
		Default = 1,
	},
	{
		Id = "Captions",
		Name = "Sound captions",
		Detail = "Says what is heard, and where",
		Choices = { "Off", "On" },
		Default = 1,
	},
	{
		Id = "Guide",
		Name = "Guide marks",
		Detail = "Show where to go",
		Choices = { "On", "Off" },
		Default = 1,
	},
	-- What it does is in EyeConfig: Views and Amounts.
	{
		Id = "View",
		Name = "View width",
		Detail = "Wider shows more at the sides",
		Choices = { "Narrow", "Normal", "Wide" },
		Default = 2,
	},
	{
		Id = "Motion",
		Name = "Camera motion",
		Detail = "Steps, breathing and scares",
		Choices = { "Full", "Less", "Off" },
		Default = 1,
	},
	{
		Id = "Keys",
		Name = "Run and crouch keys",
		Detail = "Hold the key, or press once",
		Choices = { "Hold", "Press" },
		Default = 1,
	},
	-- See ScareConfig. Being caught is the same without it.
	{
		Id = "Jumpscares",
		Name = "Jumpscares",
		Detail = "A face when you are caught",
		Choices = { "On", "Off" },
		Default = 1,
	},
})
