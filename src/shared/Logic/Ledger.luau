--[[
	The station's books for one shift: money, reputation and what happened to each customer.
	Pure. Each customer can be closed only once, so nothing is rewarded or punished twice.
]]
local Ledger = {}
Ledger.__index = Ledger

export type Outcome = "Served" | "Refueled" | "WalkedOut"

type Config = {
	ReputationStart: number,
	ReputationMax: number,
	Reputation: { [string]: number },
}

function Ledger.new(config: Config)
	return setmetatable({
		earnings = 0,
		reputation = config.ReputationStart,
		served = 0,
		walkedOut = 0,
		_config = config,
		_closed = {} :: { [any]: boolean },
	}, Ledger)
end

-- A smaller slip or bonus that does not end the visit, e.g. "SoldOut".
function Ledger:note(kind: string)
	local change = assert(self._config.Reputation[kind], `Unknown reputation event {kind}`)
	self.reputation = math.clamp(self.reputation + change, 0, self._config.ReputationMax)
end

-- Records how a customer's visit ended. Returns false if it was already recorded.
function Ledger:close(customer: any, outcome: Outcome, cents: number): boolean
	if self._closed[customer] then
		return false
	end
	self._closed[customer] = true
	self:note(outcome)
	if outcome == "WalkedOut" then
		self.walkedOut += 1
	else
		self.served += 1
		self.earnings += cents
	end
	return true
end

function Ledger:isRuined(): boolean
	return self.reputation <= 0
end

-- Grades share of customers served (60%) and final reputation (40%).
function Ledger:grade(survived: boolean): string
	if not survived then
		return "F"
	end
	local visits = self.served + self.walkedOut
	if visits == 0 then
		return "-"
	end
	local score = 60 * self.served / visits + 40 * self.reputation / self._config.ReputationMax
	if score >= 92 then
		return "S"
	elseif score >= 80 then
		return "A"
	elseif score >= 65 then
		return "B"
	elseif score >= 50 then
		return "C"
	end
	return "D"
end

return Ledger
