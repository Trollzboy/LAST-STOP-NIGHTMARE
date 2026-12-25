-- Who works at a place, for a guest who should not know their name.
local Players = game:GetService("Players")

local Requests = require(script.Parent.Requests)

local Staff = {}

-- The name of the player nearest to one of these parts, within `range` studs, or of anybody.
function Staff.nameNear(parts: { BasePart }, range: number): string
	local nearest, best = nil, range
	for _, player in Players:GetPlayers() do
		for _, part in parts do
			local distance = Requests.reach(player, part)
			if distance and distance < best then
				nearest, best = player, distance
			end
		end
	end
	nearest = nearest or Players:GetPlayers()[1]
	return if nearest then nearest.DisplayName else ""
end

return Staff
