--[[
	Which of the four jobs in JobConfig each player has: the attribute Trade. It decides their uniform, what their hands do
	faster, and their bonus, and never what they may do. (The attribute Job is something else: who is at the register or the cameras
	right now.)

	Whoever has not chosen gets the first job that nobody has. A choice is saved, and counts again next time.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local JobConfig = require(Shared.Config.JobConfig)
local Trades = require(Shared.Logic.Trades)
local Net = require(Shared.Net)
local Requests = require(script.Parent.Parent.Requests)
local DataService = require(script.Parent.DataService)

local JobService = {}

local hasChosen: { [Player]: boolean } = {} -- this visit, or what was saved has been read

function JobService.of(player: Player): string?
	return player:GetAttribute("Trade")
end

local function choose(player: Player, number: number)
	local job = JobConfig.Jobs[number]
	if not job then
		return
	end
	hasChosen[player] = true
	player:SetAttribute("Trade", job.Id)
	DataService.change(player, function(profile)
		local isNew = profile.settings[JobConfig.Setting] ~= number
		profile.settings[JobConfig.Setting] = number
		return isNew
	end)
end

local function welcome(player: Player)
	local taken = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Trade") then
			table.insert(taken, other:GetAttribute("Trade"))
		end
	end
	if not player:GetAttribute("Trade") then
		player:SetAttribute("Trade", Trades.free(taken))
	end
end

function JobService.start()
	Requests.listen(Net.Names.ChooseJob, {
		args = { "number" },
		states = { Lobby = true, Intermission = true },
	}, choose)
	DataService.onChanged(function(player, profile)
		if profile and not hasChosen[player] then
			hasChosen[player] = true
			local saved = JobConfig.Jobs[profile.settings[JobConfig.Setting]]
			if saved then
				player:SetAttribute("Trade", saved.Id)
			end
		end
	end)
	Players.PlayerAdded:Connect(welcome)
	Players.PlayerRemoving:Connect(function(player)
		hasChosen[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end
end

return JobService
