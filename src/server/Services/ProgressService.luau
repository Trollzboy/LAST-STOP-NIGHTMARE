--[[
	What players earn and buy. Rewards come only from the summary the server makes at the end of a shift, and
	each shift is settled once. Prices and requirements are checked here, whatever the client shows.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SettingConfig = require(Shared.Config.SettingConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Progress = require(Shared.Logic.Progress)
local Story = require(Shared.Logic.Story)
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

-- Keeps a choice from the Options window. The server itself never uses it.
local function saveSetting(player: Player, id: string, choice: number)
	for _, setting in SettingConfig do
		if setting.Id == id and setting.Choices[choice] then
			DataService.change(player, function(profile)
				local isNew = profile.settings[id] ~= choice
				profile.settings[id] = choice
				return isNew
			end)
		end
	end
end

--[[
	Pays everyone who is still here for the shift that just ended, and adds to each row of summary.crew:
	  left     true if they are gone. They are not paid: their progress is already saved and closed
	  earned   see Logic/Progress. Missing if their progress is still loading; it is added once it has loaded.
	           Also has `unlocked`, the night this one unlocked for them, and `ending`, if the story ended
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
		local share, survived = worker.hours / night, summary.outcome == "Survived"
		DataService.change(player, function(profile)
			local unlocked = Story.addNight(profile, {
				number = summary.night,
				survived = survived,
				share = share,
				met = summary.anomalies.met,
				served = summary.anomalies.served,
			})
			-- Before the achievements are looked at, so that an ending counts right away.
			local ending = nil
			if summary.finale and survived then
				ending = Story.ending(profile, summary.finale.clockedOut)
				if Progress.counts(share) then -- whoever came for the last minute only gets to see it
					local stat = `Ending{ending}`
					profile.stats[stat] = (profile.stats[stat] or 0) + 1
				end
			end
			local earned = Progress.addNight(profile, {
				share = share,
				worth = summary.worth,
				survived = survived,
				grade = summary.station.grade,
				coins = worker.pay,
				goalsDone = summary.team.done,
				goalsTotal = #summary.team.goals,
				met = summary.anomalies.met,
				stopped = summary.anomalies.stopped,
				crew = crew,
				work = worker.work,
			}) :: any
			earned.unlocked, earned.ending = unlocked, ending
			worker.earned = earned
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
	Requests.listen(Net.Names.SaveSetting, { args = { "string", "number" } }, saveSetting)
end

return ProgressService
