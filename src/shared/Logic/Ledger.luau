--[[
	The station's books for one shift: money, reputation and what happened to each customer.
	Pure. Each customer can be closed only once, so nothing is rewarded or punished twice.
]]
local Ledger = {}
Ledger.__index = Ledger

--[[
	How a visit can end. Each needs an entry in StationConfig.Reputation.
	  good       the right call. good = false counts against the grade.
	  served     a real customer got what they came for
	  walkedOut  a real customer left unhappy
	  paid       the money counts
	  weight     how much it counts toward the grade; decisions about anomalies matter more
]]
local OUTCOMES = table.freeze({
	Served = { good = true, served = true, paid = true },
	Refueled = { good = true, served = true, paid = true },
	WalkedOut = { good = false, walkedOut = true },

	Reported = { good = true, weight = 2 }, -- an anomaly, with the right rule
	Refused = { good = true, weight = 2 }, -- an anomaly
	WrongRule = { good = false, weight = 1 }, -- an anomaly, but the wrong rule
	ServedAnomaly = { good = false, paid = true, weight = 2 },
	RefusedWrongly = { good = false, walkedOut = true },
	ReportedWrongly = { good = false, walkedOut = true },
})

export type Outcome = string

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
		_good = 0,
		_visits = 0,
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
	local kind = assert(OUTCOMES[outcome], `Unknown outcome {outcome}`)
	if self._closed[customer] then
		return false
	end
	self._closed[customer] = true
	self:note(outcome)
	self.earnings += if kind.paid then cents else 0
	self.served += if kind.served then 1 else 0
	self.walkedOut += if kind.walkedOut then 1 else 0
	local weight = kind.weight or 1
	self._good += if kind.good then weight else 0
	self._visits += weight
	return true
end

function Ledger:isRuined(): boolean
	return self.reputation <= 0
end

-- Grades share of right calls (60%) and final reputation (40%).
function Ledger:grade(survived: boolean): string
	if not survived then
		return "F"
	end
	if self._visits == 0 then
		return "-"
	end
	local score = 60 * self._good / self._visits + 40 * self.reputation / self._config.ReputationMax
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
