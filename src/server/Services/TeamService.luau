--[[
	What the crew achieves together: shared goals, who did what, and everyone's pay.
	Other services say what happened with credit() and count(). Players never report their own work.
	The goals are shared with clients as JSON in the "Goals" state, so late joiners have them too.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GoalConfig = require(Shared.Config.GoalConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local StationConfig = require(Shared.Config.StationConfig)
local TeamConfig = require(Shared.Config.TeamConfig)
local Goals = require(Shared.Logic.Goals)
local Trades = require(Shared.Logic.Trades)
local WorkLog = require(Shared.Logic.WorkLog)
local SharedState = require(Shared.SharedState)
local Server = script.Parent.Parent
local Notify = require(Server.Notify)
local Presence = require(Server.Presence)
local TestMode = require(Server.TestMode)
local EconomyService = require(script.Parent.EconomyService)
local JobService = require(script.Parent.JobService)
local NightService = require(script.Parent.NightService)
local ShiftService = require(script.Parent.ShiftService)

-- How each way a visit can end counts. A player who serves an anomaly gets the same credit as for anyone
-- else: if it were missing from the goal, that would give it away.
local CREDITS = {
	Served = "Served",
	ServedAnomaly = "Served",
	Refueled = "Refueled",
	Repaired = "Repaired",
	Reported = "Reported",
}
local LOSSES = { WalkedOut = true, RefusedWrongly = true, ReportedWrongly = true }

local TeamService = {}

local log = nil
local goals = nil
local lastIds: { string } = {}
local shown: { string } = {} -- the state of each goal players were last told about

local function publish()
	if not goals then
		SharedState.set("Goals", nil)
		return
	end
	local list = goals:list()
	SharedState.set("Goals", HttpService:JSONEncode(list))
	for i, goal in list do
		if shown[i] ~= goal.state then
			shown[i] = goal.state
			if goal.state == "Done" then
				Notify.everyone(`Goal reached: {goal.text}`, "Good")
			elseif goal.state == "Failed" then
				Notify.everyone(`Goal missed: {goal.text}`, "Bad")
			end
		end
	end
end

-- This player did something, or it happened to them. For the goals, their title and their achievements.
function TeamService.credit(player: Player, kind: string, amount: number?)
	if log then
		log:add(player.UserId, kind, amount or 1)
		log:reward(player.UserId, Trades.points(JobService.of(player), kind) * (amount or 1))
		goals:add(kind, amount or 1)
		publish()
	end
end

-- Something happened that is nobody's credit.
function TeamService.count(kind: string)
	if goals then
		goals:add(kind, 1)
		publish()
	end
end

-- Settles the goals and adds pay, titles and work done to the crew list.
local function settle(summary)
	goals:set("Reputation", summary.station.reputation)
	goals:finish(summary.outcome == "Survived")
	local titles = log:titles(TeamConfig.Titles)
	local night = ShiftConfig.EndHour - ShiftConfig.StartHour
	local done = goals:countDone()
	for _, worker in summary.crew do
		local pay = WorkLog.pay(TeamConfig.Pay, worker.hours, night, summary.station.grade, done)
		worker.bonus = Trades.bonus(log:rewards(worker.key)) -- for work in their own job. Part of the pay
		worker.pay = math.floor((pay + worker.bonus) * NightService.worth() + 0.5)
		worker.title = titles[worker.key]
		worker.work = log:counts(worker.key)
	end
	return { goals = goals:list(), done = done }
end

function TeamService.start()
	EconomyService.onOutcome(function(outcome, player)
		if player and CREDITS[outcome] then
			TeamService.credit(player, CREDITS[outcome])
			if outcome == "Repaired" then
				TeamService.count("Refueled") -- the goal is about cars, whatever they came for
			end
		elseif LOSSES[outcome] then
			TeamService.count("WalkedOut")
		end
	end)
	SharedState.changed("Reputation"):Connect(function()
		if goals then
			goals:set("Reputation", SharedState.get("Reputation") or 0)
			publish()
		end
	end)
	Presence.onChanged(function()
		if goals then
			local startedAt = SharedState.get("ShiftStartedAt")
			goals:setPlayers(Presence.activeCount(), workspace:GetServerTimeNow() - startedAt)
			publish()
		end
	end)
	ShiftService.addToSummary("team", settle)
	ShiftService.onShift(function(cleanup)
		log = WorkLog.new()
		goals = Goals.new(GoalConfig, {
			length = SharedState.get("ShiftLength"),
			extraPerPlayer = StationConfig.Arrivals.ExtraPerPlayer,
			hasAnomalies = not TestMode.isCalm(),
			avoid = lastIds,
			random = math.random,
		})
		goals:setPlayers(Presence.activeCount(), 0)
		goals:set("Reputation", SharedState.get("Reputation") or 0)
		lastIds = goals:ids()
		table.clear(shown)
		publish()
		cleanup:add(function()
			log = nil
			goals = nil
			publish()
		end)
	end)
end

return TeamService
