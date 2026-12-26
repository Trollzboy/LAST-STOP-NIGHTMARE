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
	Repaired = { good = true, served = true, paid = true },
	WalkedOut = { good = false, walkedOut = true },

	Reported = { good = true, weight = 2 }, -- an anomaly, with the right rule
	Refused = { good = true, weight = 2 }, -- an anomaly
	WrongRule = { good = false, weight = 1 }, -- an anomaly, but the wrong rule
	ServedAnomaly = { good = false, paid = true, weight = 2 },
	RefusedWrongly = { good = false, walkedOut = true },
	ReportedWrongly = { good = false, walkedOut = true },
})

-- From the best to the worst. A shift that failed is an F.
local GRADES = table.freeze({ "S", "A", "B", "C", "D" })

export type Outcome = string

type Config = {
	ReputationStart: number,
	ReputationMax: number,
	Reputation: { [string]: number },
	GradeCeilings: { { Below: number, Grade: string } },
	OneSlip: string,
}

function Ledger.new(config: Config)
	return setmetatable({
		earnings = 0,
		reputation = config.ReputationStart,
		served = 0,
		walkedOut = 0,
		_good = 0,
		_visits = 0,
		_anomalies = 0,
		_letIn = 0,
		_config = config,
		_closed = {} :: { [any]: boolean },
	}, Ledger)
end

-- A smaller slip or bonus that does not end the visit, e.g. "SoldOut".
function Ledger:note(kind: string)
	local change = assert(self._config.Reputation[kind], `Unknown reputation event {kind}`)
	self.reputation = math.clamp(self.reputation + change, 0, self._config.ReputationMax)
end

-- Money that has nothing to do with how a visit ends.
function Ledger:tip(cents: number)
	self.earnings += cents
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

-- One visit was that of an anomaly, however it ended. Counted here for the grade, and by the story in the same way.
function Ledger:meet(wasLetIn: boolean)
	self._anomalies += 1
	self._letIn += if wasLetIn then 1 else 0
end

function Ledger:isRuined(): boolean
	return self.reputation <= 0
end

-- The best grade that is still possible after what was let in, as a place in GRADES.
function Ledger:_ceiling(): number
	if self._letIn == 0 then
		return 1
	end
	local share = self._letIn / self._anomalies
	for _, line in self._config.GradeCeilings do
		if share < line.Below then
			local place = table.find(GRADES, line.Grade) :: number
			local slip = table.find(GRADES, self._config.OneSlip) :: number
			return if self._letIn == 1 then math.min(place, slip) else place
		end
	end
	error("The last of GradeCeilings must fit any share")
end

--[[
	Grades share of right calls (60%) and final reputation (40%). Letting in what is not a person also puts a
	ceiling on it: there are so few of them that a busy crew would hardly notice otherwise.
	The second value is true if the ceiling made it worse.
]]
function Ledger:grade(survived: boolean): (string, boolean)
	if not survived then
		return "F", false
	end
	if self._visits == 0 then
		return "-", false
	end
	local score = 60 * self._good / self._visits + 40 * self.reputation / self._config.ReputationMax
	local place = if score >= 92
		then 1
		elseif score >= 80 then 2
		elseif score >= 65 then 3
		elseif score >= 50 then 4
		else 5
	local ceiling = self:_ceiling()
	return GRADES[math.max(place, ceiling)], ceiling > place
end

return Ledger
