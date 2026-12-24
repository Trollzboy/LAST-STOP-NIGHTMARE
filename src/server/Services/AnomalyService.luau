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
local ShiftService = require(script.Parent.ShiftService)

local MOST_EXPLAINED = 2 -- mistakes listed on the results screen
local PERSON = table.freeze({ category = "Normal" })

local AnomalyService = {}

local cast = nil
local cases: { [any]: CastList.Case } = {}
local record = nil

local function describe(ruleId: string): string
	for i, rule in AnomalyConfig.Rules do
		if rule.Id == ruleId then
			return `One {rule.Missed} (rule {i})`
		end
	end
	error(`Unknown rule {ruleId}`)
end

-- Decides what an arriving customer is, and gives them their tell or habit.
function AnomalyService.deal(customer: any)
	local case = PERSON
	if cast and TestMode.isCalm() then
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
]]
function AnomalyService.decide(
	customer: any,
	action: Verdict.Action,
	rule: string?,
	cents: number,
	player: Player?
): string?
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
		if outcome == "Reported" or outcome == "Refused" then
			record.stopped += 1
		elseif #record.mistakes < MOST_EXPLAINED then
			table.insert(record.mistakes, describe(case.tell :: string))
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
		cast = CastList.new(AnomalyConfig, math.random)
		record = { met = 0, stopped = 0, mistakes = {} }
		Threat.reset()
		cleanup:add(function()
			cast = nil
			record = nil
			table.clear(cases)
		end)
	end)
end

return AnomalyService
