-- What a player can carry in both hands. Each is an attribute of the player while they do. Nobody runs with one.
local Load = {}

Load.Names = table.freeze({ "BoxCount", "Tray", "Linen", "Part" })

function Load.isCarrying(player: Player): boolean
	for _, name in Load.Names do
		if player:GetAttribute(name) ~= nil then
			return true
		end
	end
	return false
end

return Load
