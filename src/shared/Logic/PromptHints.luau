--[[
	What a prompt says to the player in front of it. The server's words are the same for everybody; this puts in
	what depends on the player, so that they know before they press it. Pure.

	`isBlocked` only changes how the prompt looks. The server still decides, and still answers.
]]
local PromptHints = {}

export type Facts = {
	box: number?, -- items in the box this player carries
	capacity: number, -- of a full box
	stock: number, -- on this shelf
	shelfCapacity: number,
	cashier: string?, -- who else works the register
}
-- What is left out stays as the server says it. `needs` is something in the world the player has to go to first.
export type Hint = { action: string?, object: string?, isBlocked: boolean?, needs: string? }

local KINDS: { [string]: (Facts) -> Hint? } = {
	Shelf = function(facts)
		if not facts.box then
			return { action = "Bring a box first", isBlocked = true, needs = "Crate" }
		end
		local fits = math.max(0, math.min(facts.box, facts.shelfCapacity - facts.stock))
		return { action = if fits == 1 then "Add 1 item" else `Add {fits} items` }
	end,
	SupplyCrate = function(facts)
		if not facts.box then
			return { object = `Supplies, {facts.capacity} items` }
		elseif facts.box >= facts.capacity then
			return { action = "Your box is full", isBlocked = true }
		end
		return { action = "Fill your box", object = `{facts.box} of {facts.capacity} in it` }
	end,
	Register = function(facts)
		return if facts.cashier then { object = `Used by {facts.cashier}` } else nil
	end,
}

-- nil if this kind of prompt says the same to everybody.
function PromptHints.of(kind: string?, facts: Facts): Hint?
	local hint = KINDS[kind :: string]
	return if hint then hint(facts) else nil
end

return PromptHints
