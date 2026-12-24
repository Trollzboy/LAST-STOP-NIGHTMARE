-- The Studio test menu. The commands do nothing in the live game, whatever a client sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Net = require(Shared.Net)
local Notify = require(script.Parent.Parent.Notify)
local Requests = require(script.Parent.Parent.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local CrewService = require(script.Parent.CrewService)
local DataService = require(script.Parent.DataService)
local NightDirectorService = require(script.Parent.NightDirectorService)

local DebugService = {}

-- "Event:Blackout", "Tell:NoSteps", "Down" or "Coins"
local function execute(player: Player, command: string)
	local kind, name = command:match("^(%a+):?(%a*)$")
	if kind == "Event" then
		local started = NightDirectorService.force(name)
		Notify.player(player, if started then `Test: {name}` else `{name} cannot start right now`, "Info")
	elseif kind == "Tell" then
		for _, rule in AnomalyConfig.Rules do
			if rule.Id == name then
				AnomalyService.force(name)
				Notify.player(player, `Test: the next customer is {name}`, "Info")
			end
		end
	elseif kind == "Down" then
		CrewService.down(player)
	elseif kind == "Coins" then
		DataService.change(player, function(profile)
			profile.coins += 1000
			profile.xp += 1000
		end)
		Notify.player(player, "Test: 1000 coins and 1000 XP", "Info")
	end
end

function DebugService.start()
	if not RunService:IsStudio() then
		return
	end
	Requests.listen(Net.Names.DebugRun, { args = { "string" } }, execute)
end

return DebugService
