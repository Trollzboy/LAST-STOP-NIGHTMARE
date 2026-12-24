-- The station's money and reputation for the current shift. Only the server can change either.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local StationConfig = require(Shared.Config.StationConfig)
local Ledger = require(Shared.Logic.Ledger)
local SharedState = require(Shared.SharedState)
local Notify = require(script.Parent.Parent.Notify)

local EconomyService = {}

local ledger = nil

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

-- Ends a customer's visit. Safe to call twice: only the first counts.
function EconomyService.closeVisit(customer: any, outcome: Ledger.Outcome, cents: number)
	if not ledger or not ledger:close(customer, outcome, cents) then
		return
	end
	publish()
	if outcome == "WalkedOut" then
		Notify.everyone(`A customer walked out  ({StationConfig.Reputation.WalkedOut} reputation)`, "Bad")
	end
end

function EconomyService.isRuined(): boolean
	return ledger ~= nil and ledger:isRuined()
end

function EconomyService.summary(survived: boolean)
	assert(ledger, "No shift is running")
	return {
		earnings = ledger.earnings,
		reputation = ledger.reputation,
		served = ledger.served,
		walkedOut = ledger.walkedOut,
		grade = ledger:grade(survived),
	}
end

return EconomyService
