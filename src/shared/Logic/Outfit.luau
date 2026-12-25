-- What a customer wears, from OutfitConfig. Everybody's device finds the same answer. Pure.
local Outfit = {}

-- The names in Pieces, from a list of names and choices. The same number always chooses the same.
function Outfit.pieces(wears: { any }, seed: number): { string }
	local names = {}
	for i, item in wears do
		if type(item) == "string" then
			table.insert(names, item)
		else
			local number = (seed * 7 + i * 5 + seed // #item) % #item + 1
			for _, name in item[number] do
				table.insert(names, name)
			end
		end
	end
	return names
end

return Outfit
