--[[
	What players earn and buy. Rewards come only from the summary the server makes at the end of a shift, and
	each shift is settled once. Prices and requirements are checked here, whatever the client shows.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Progress = require(Shared.Logic.Progress)
local Upgrades = require(Shared.Logic.Upgrades)
local Net = require(Shared.Net)
local Notify = require(script.Parent.Parent.Notify)
local Requests = require(script.Parent.Parent.Requests)
local DataService = require(script.Parent.DataService)

local ProgressService = {}

local function buy(player: Player, id: string, level: number)
	if not DataService.profile(player) then
		Notify.player(player, "Your progress is still loading", "Info")
		return
	end
	local problem = nil
	DataService.change(player, function(profile)
		problem = Upgrades.buy(profile, id, level)
		return problem == nil
	end)
	if problem then
		Notify.player(player, problem, "Info")
	end
end

--[[
	Pays everyone who is still here for the shift that just ended, and adds to each row of summary.crew:
	  left     true if they are gone. They are not paid: their progress is already saved and closed
	  earned   see Logic/Progress. Missing if their progress is still loading; it is added once it has loaded
]]
function ProgressService.settle(summary)
	local night = ShiftConfig.EndHour - ShiftConfig.StartHour
	local here = {}
	for _, player in Players:GetPlayers() do
		here[player.UserId] = player
	end
	local crew = 0
	for _, worker in summary.crew do
		if Progress.counts(worker.hours / night) then
			crew += 1
		end
	end
	for _, worker in summary.crew do
		local player = here[worker.key]
		if not player then
			worker.left = true
			worker.pay = 0
			continue
		end
		DataService.change(player, function(profile)
			worker.earned = Progress.addNight(profile, {
				share = worker.hours / night,
				survived = summary.outcome == "Survived",
				grade = summary.station.grade,
				coins = worker.pay,
				goalsDone = summary.team.done,
				goalsTotal = #summary.team.goals,
				met = summary.anomalies.met,
				stopped = summary.anomalies.stopped,
				crew = crew,
				work = worker.work,
			})
		end)
	end
end

function ProgressService.start()
	DataService.onChanged(function(player, profile, status)
		player:SetAttribute("Level", if profile then Progress.level(profile.xp) else nil)
		Net.remote(Net.Names.Progress):FireClient(player, { status = status, profile = profile })
	end)
	Requests.listen(Net.Names.BuyUpgrade, {
		args = { "string", "number" },
		states = { Lobby = true, Intermission = true },
	}, buy)
end

return ProgressService
