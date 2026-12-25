--[[
	Both hands of a player hold one thing at a time: a box, or a tray. Taking the next thing puts the last one away.
]]
local Players = game:GetService("Players")

local Hands = {}

local held: { [Player]: { kind: string, putAway: () -> () } } = {}

-- `putAway` is called if the player takes something else.
function Hands.take(player: Player, kind: string, putAway: () -> ())
	local before = held[player]
	held[player] = { kind = kind, putAway = putAway }
	if before and before.kind ~= kind then
		before.putAway()
	end
end

-- They no longer hold this. Nothing happens if they hold something else by now.
function Hands.free(player: Player, kind: string)
	if held[player] and held[player].kind == kind then
		held[player] = nil
	end
end

function Hands.start()
	Players.PlayerRemoving:Connect(function(player)
		held[player] = nil
	end)
end

return Hands
