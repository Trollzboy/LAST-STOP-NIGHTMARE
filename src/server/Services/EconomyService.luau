-- The station's money and reputation for the current shift. Only the server can change either.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local StationConfig = require(Shared.Config.StationConfig)
local Ledger = require(Shared.Logic.Ledger)
local SharedState = require(Shared.SharedState)
local Notify = require(script.Parent.Parent.Notify)

local EconomyService = {}

local ledger = nil
local listeners: { (string, Player?) -> () } = {}

-- Calls back once for each visit that ends, with how it ended and the player who decided, if any.
function EconomyService.onOutcome(listener: (string, Player?) -> ())
	table.insert(listeners, listener)
end

local function publish()
	SharedState.set("Reputation", ledger and ledger.reputation)
	SharedState.set("Earnings", ledger and ledger.earnings)
end

-- ShiftService opens the books at the start of a shift and closes them at the end.
function EconomyService.open()
	ledger = Ledger.new(StationConfig)
	publish()
end

function EconomyService.close()
	ledger = nil
	publish()
end

-- A slip that does not end the visit: "SoldOut" or "WrongChange".
function EconomyService.note(kind: string, text: string)
	if ledger then
		ledger:note(kind)
		publish()
		Notify.everyone(`{text}  ({StationConfig.Reputation[kind]} reputation)`, "Bad")
	end
end

function EconomyService.tip(cents: number)
	if ledger then
		ledger:tip(cents)
		publish()
	end
end

-- Said to everyone. ServedAnomaly is left out on purpose: players find out from what happens next.
local ANNOUNCED = {
	WalkedOut = { "A customer walked out", "Bad" },
	Reported = { "Good call. That was not a person", "Good" },
	Refused = { "It left. That was not a person", "Good" },
	WrongRule = { "It was not a person, but that was not the rule it broke", "Bad" },
	RefusedWrongly = { "You turned away a real customer", "Bad" },
	ReportedWrongly = { "That was a real person, and they are offended", "Bad" },
}

-- Ends a customer's visit. Returns false if it had already ended: only the first call counts.
function EconomyService.closeVisit(
	customer: any,
	outcome: Ledger.Outcome,
	cents: number,
	player: Player?
): boolean
	if not ledger or not ledger:close(customer, outcome, cents) then
		return false
	end
	publish()
	local announcement = ANNOUNCED[outcome]
	if announcement then
		local change = StationConfig.Reputation[outcome]
		local sign = if change > 0 then "+" else ""
		Notify.everyone(`{announcement[1]}  ({sign}{change} reputation)`, announcement[2])
	end
	for _, listener in listeners do
		listener(outcome, player)
	end
	return true
end

-- An anomaly's visit is over. Players are told nothing; the grade at the end takes it into account.
function EconomyService.meetAnomaly(wasLetIn: boolean)
	if ledger then
		ledger:meet(wasLetIn)
	end
end

function EconomyService.isRuined(): boolean
	return ledger ~= nil and ledger:isRuined()
end

function EconomyService.summary(survived: boolean)
	assert(ledger, "No shift is running")
	local grade, isHeld = ledger:grade(survived)
	return {
		earnings = ledger.earnings,
		reputation = ledger.reputation,
		served = ledger.served,
		walkedOut = ledger.walkedOut,
		grade = grade,
		isHeld = isHeld, -- by those that were let in
	}
end

return EconomyService
