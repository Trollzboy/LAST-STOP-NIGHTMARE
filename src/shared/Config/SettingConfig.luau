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
		Detail = "Choose Fewer if the game is not smooth",
		Choices = { "Full", "Fewer" },
		Default = 1,
	},
})
