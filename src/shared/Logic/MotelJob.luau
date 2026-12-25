--[[
	The rooms of the motel: whose key is where, and what each room needs. Pure.

	  "Ready"  the key is on the board
	  "Held"   somebody of the crew has it in their hand
	  "Taken"  a guest has it
	  "Used"   the guest is gone. It needs clean linen before the next one
]]
local MotelJob = {}

export type State = "Ready" | "Held" | "Taken" | "Used"

local Rooms = {}
Rooms.__index = Rooms

function MotelJob.rooms(config: any)
	local states: { [number]: State } = {}
	for _, number in config.Rooms do
		states[number] = "Ready"
	end
	return setmetatable({ _states = states, _order = config.Rooms }, Rooms)
end

local function move(self: any, number: number, from: State, to: State): boolean
	if self._states[number] ~= from then
		return false
	end
	self._states[number] = to
	return true
end

function Rooms:state(number: number): State?
	return self._states[number]
end

-- Somebody takes the key from the board, or hangs it back. Each returns whether that was possible.
function Rooms:take(number: number): boolean
	return move(self, number, "Ready", "Held")
end
function Rooms:hangBack(number: number): boolean
	return move(self, number, "Held", "Ready")
end

-- The guest gets it, leaves the room for good, and somebody makes it up.
function Rooms:give(number: number): boolean
	return move(self, number, "Held", "Taken")
end
function Rooms:leave(number: number): boolean
	return move(self, number, "Taken", "Used")
end
function Rooms:makeUp(number: number): boolean
	return move(self, number, "Used", "Ready")
end

-- How many rooms no guest is in.
function Rooms:free(): number
	local count = 0
	for _, state in self._states do
		count += if state == "Taken" then 0 else 1
	end
	return count
end

--[[
	The room a guest asks for: one whose key is on the board, or in somebody's hand. nil if every room without a
	guest still has to be made up. Then they take any.
]]
function Rooms:wish(random: () -> number): number?
	local list = {}
	for _, number in self._order do
		local state = self._states[number]
		if state == "Ready" or state == "Held" then
			table.insert(list, number)
		end
	end
	return if #list > 0 then list[math.min(math.floor(random() * #list) + 1, #list)] else nil
end

function MotelJob.crew(config: any, players: number): any
	return config.Crew[math.clamp(players, 1, #config.Crew)]
end

return MotelJob
