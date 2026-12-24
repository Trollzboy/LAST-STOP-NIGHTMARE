-- What the things in the map's Story folder show on which night. Pure. The words are in Config/SceneConfig.
local NightConfig = require("../Config/NightConfig")
local SceneConfig = require("../Config/SceneConfig")
local StoryConfig = require("../Config/StoryConfig")

local Scenes = {}

export type When = { FromNight: number?, ToNight: number?, NotNight: number?, Crew: number? }

function Scenes.isThere(when: When, night: number, crew: number): boolean
	return night >= (when.FromNight or 1)
		and night <= (when.ToNight or math.huge)
		and night ~= when.NotNight
		and crew >= (when.Crew or 0)
end

-- What it says above tonight's line, and the line.
function Scenes.board(night: number): (string, string)
	local title = if night <= StoryConfig.LastNight then `Night {night}` else NightConfig[night].Title
	return title, SceneConfig.Board[night]
end

-- How many nights of the story this crew has behind it, from the highest one it may choose.
function Scenes.strokes(unlocked: number): number
	return math.clamp(unlocked - 1, 0, StoryConfig.LastNight)
end

-- How many people the town still has: "2,136".
function Scenes.people(profile: any): string
	local left = SceneConfig.Town.People - SceneConfig.Town.Lost
	for n = 1, StoryConfig.LastNight do
		left -= profile.story[`Let{n}`] or 0
	end
	return (string.format("%d", left):gsub("(%d)(%d%d%d)$", "%1,%2"))
end

return Scenes
