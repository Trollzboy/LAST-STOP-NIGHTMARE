--[[
	What a prompt says to the player in front of it. The server's words are the same for everybody; this puts in
	what depends on the player, so that they know before they press it. Pure.

	`isBlocked` only changes how the prompt looks. The server still decides, and still answers.
]]
local CoffeeConfig = require("../Config/CoffeeConfig")
local RepairConfig = require("../Config/RepairConfig")

local PromptHints = {}

export type Facts = {
	box: number?, -- items in the box this player carries
	capacity: number, -- of a full box
	stock: number, -- on this shelf
	shelfCapacity: number,
	cashier: string?, -- who else works the register
	tray: string?, -- what is on this player's tray, such as "Cup,Pie"
	-- Of a stool: the same, for what the guest still wants. Of the motel desk: a room, or 0 for any. Of a broken car: a
	-- part, once somebody has looked.
	wants: any,
	cups: number?, -- in the pot
	isBrewing: boolean?,
	key: number?, -- the room whose key this player holds
	hasLinen: boolean?,
	room: number?, -- what the prompt is about
	roomState: string?, -- see MotelJob
	part: string?, -- the car part this player carries
	lies: string?, -- the one that lies here
}
-- What is left out stays as the server says it. `needs` is something in the world the player has to go to first.
export type Hint = { action: string?, object: string?, isBlocked: boolean?, needs: string? }

local function has(list: any, name: string): boolean
	return list ~= nil and table.find(list:split(","), name) ~= nil
end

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
	CoffeeMachine = function(facts)
		if facts.isBrewing then
			return { action = "Brewing...", isBlocked = true }
		elseif has(facts.tray, "Cup") and (facts.cups or 0) > 0 then
			return { action = "You have a coffee", isBlocked = true }
		end
		return facts.box and { object = "Your box goes away" } or nil
	end,
	PieStand = function(facts)
		if has(facts.tray, "Pie") then
			return { action = "You have a slice", isBlocked = true }
		end
		return facts.box and { object = "Your box goes away" } or nil
	end,
	CoffeeSeat = function(facts)
		local fits = {}
		for _, name in CoffeeConfig.Order do
			if has(facts.wants, name) and has(facts.tray, name) then
				table.insert(fits, CoffeeConfig.Things[name].Name)
			end
		end
		if #fits > 0 then
			return { action = `Serve {table.concat(fits, " and ")}` }
		end
		-- The first thing that is missing. What they want is already in the line above.
		return {
			action = if has(facts.wants, "Cup") then "Pour a cup first" else "Take a slice first",
			isBlocked = true,
		}
	end,
	MotelDesk = function(facts)
		local wish = if facts.wants == 0 then nil else facts.wants
		if not facts.key then
			return {
				action = if wish then `Get key {wish} from the board` else "Get a key from the board",
				isBlocked = true,
			}
		elseif wish and wish ~= facts.key then
			return { action = `You have key {facts.key}`, isBlocked = true }
		end
		return { action = `Hand over key {facts.key}` }
	end,
	MotelKey = function(facts)
		if facts.key and facts.key == facts.room then
			return { action = "Hang the key back" }
		elseif facts.roomState == "Used" then
			return { action = "Needs clean linen first", isBlocked = true }
		elseif facts.roomState ~= "Ready" then
			return { action = "The key is not here", isBlocked = true }
		end
		return nil
	end,
	MotelRoom = function(facts)
		return if facts.hasLinen then nil else { action = "Get linen from the cart", isBlocked = true }
	end,
	LinenCart = function(facts)
		if facts.hasLinen then
			return { action = "Put the linen back" }
		end
		return facts.box and { object = "Your box goes away" } or nil
	end,
	PartsBench = function(facts)
		if facts.part and facts.part == facts.lies then
			return { action = "Put it back" }
		end
		return facts.box and { object = "Your box goes away" } or nil
	end,
	Repair = function(facts)
		if not facts.wants or facts.part == facts.wants then
			return nil
		end
		return {
			action = if facts.part
				then `You have {RepairConfig.Parts[facts.part].One}`
				else `Get {RepairConfig.Parts[facts.wants].One} from the bench`,
			isBlocked = true,
			needs = "Bench",
		}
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
