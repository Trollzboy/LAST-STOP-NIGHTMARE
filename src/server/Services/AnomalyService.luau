--[[
	Knows what each customer really is. This never leaves the server: nothing on a customer's body
	says so, and the only hint sent to a client is what the person watching a camera can see.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local CastList = require(Shared.Logic.CastList)
local Verdict = require(Shared.Logic.Verdict)
local Server = script.Parent.Parent
local TestMode = require(Server.TestMode)
local Threat = require(Server.Threat)
local EconomyService = require(script.Parent.EconomyService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

local MOST_EXPLAINED = 2 -- mistakes listed on the results screen
local PERSON = table.freeze({ category = "Normal" })

local AnomalyService = {}

local cast = nil
local cases: { [any]: CastList.Case } = {}
local record = nil

-- Without a tell they broke no rule: see the Stranger in Config/Customers.
local function describe(case: CastList.Case): string
	for i, rule in AnomalyConfig.Rules do
		if rule.Id == case.tell then
			return `{case.wrong or `One {rule.Missed}`} (rule {i})`
		end
	end
	return "One asked you not to serve them"
end

-- Decides what an arriving customer is, and gives them their tell or habit. `known`: what a guest always is.
function AnomalyService.deal(customer: any, known: CastList.Case?)
	local case = PERSON
	if known then
		case = known
	elseif cast and TestMode.isCalm() then
		case = cast:takeForced() or PERSON
	elseif cast then
		case = cast:deal(ShiftService.progress(workspace:GetServerTimeNow()))
	end
	cases[customer] = case
	customer.tell, customer.habit = case.tell, case.habit
end

function AnomalyService.forget(customer: any)
	cases[customer] = nil
end

--[[
	Settles a customer's visit after a player's decision. `cents` is what they paid, if anything.
	Returns the outcome, which is a Ledger outcome, or nil if the visit was already settled.

	The last customer of the story has customer.answer. The decision goes there and nowhere else.
]]
function AnomalyService.decide(
	customer: any,
	action: Verdict.Action,
	rule: string?,
	cents: number,
	player: Player?
): string?
	if customer.answer then
		customer.answer(action)
		return nil
	end
	local case = cases[customer] or PERSON
	local outcome, threat = Verdict.judge(case, action, rule)
	if not EconomyService.closeVisit(customer, outcome, cents, player) then
		return nil
	end
	if threat then
		Threat.add(threat)
	end
	if record and case.category == "Anomalous" then
		record.met += 1
		EconomyService.meetAnomaly(outcome == "ServedAnomaly")
		if outcome == "Reported" or outcome == "Refused" then
			record.stopped += 1
			return outcome
		end
		if outcome == "ServedAnomaly" then
			record.served += 1
		end
		if #record.mistakes < MOST_EXPLAINED then
			table.insert(record.mistakes, describe(case))
		end
	end
	return outcome
end

-- The bodies that look wrong on camera.
function AnomalyService.wrongOnCamera(): { Model }
	local models = {}
	for customer, case in cases do
		if case.tell == "WrongOnCamera" and customer.model then
			table.insert(models, customer.model)
		end
	end
	return models
end

-- Makes the next customer an anomaly with this tell. For testing in Studio.
function AnomalyService.force(tell: string)
	if cast then
		cast:force(tell)
	end
end

function AnomalyService.start()
	ShiftService.addToSummary("anomalies", function()
		return record
	end)
	ShiftService.onShift(function(cleanup)
		cast = CastList.new(NightService.anomalies(), math.random)
		record = { met = 0, stopped = 0, served = 0, mistakes = {} }
		Threat.reset()
		cleanup:add(function()
			cast = nil
			record = nil
			table.clear(cases)
		end)
	end)
end

return AnomalyService
