-- The Studio test menu. The commands do nothing in the live game, whatever a client sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Customers = require(Shared.Config.Customers)
local GhostConfig = require(Shared.Config.GhostConfig)
local NightConfig = require(Shared.Config.NightConfig)
local PageConfig = require(Shared.Config.PageConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local GhostBrain = require(Shared.Logic.GhostBrain)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Notify = require(script.Parent.Parent.Notify)
local Requests = require(script.Parent.Parent.Requests)
local AnomalyService = require(script.Parent.AnomalyService)
local CrewService = require(script.Parent.CrewService)
local CustomerService = require(script.Parent.CustomerService)
local DataService = require(script.Parent.DataService)
local GhostService = require(script.Parent.GhostService)
local NightDirectorService = require(script.Parent.NightDirectorService)
local ResidentService = require(script.Parent.ResidentService)
local ShiftService = require(script.Parent.ShiftService)

local DAWN_IN_SECONDS = 5

local DebugService = {}

local ghost = 0 -- the last one "Ghost:Next" brought

-- "Event:Blackout", "Tell:NoSteps", "Guest:Earl", "Resident:Maren", "Ghost:Vacancy", "Weather:Storm", "Down",
-- "Coins", "Nights", "Pages" or "Dawn"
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
	elseif kind == "Guest" then
		if Customers[name] and Customers[name].Case and SharedState.get("State") == "Shift" then
			CustomerService.invite(name)
			Notify.player(player, `Test: {name} is coming`, "Info")
		end
	elseif kind == "Resident" then
		ResidentService.show(name)
	elseif kind == "Ghost" then
		-- "Ghost:Next" brings the three by turns.
		local names = GhostBrain.tonight(GhostConfig, math.huge)
		if name == "Next" then
			ghost = ghost % #names + 1
			name = names[ghost]
		end
		if GhostService.show(name, player) then
			Notify.player(player, `Test: {name} comes when nobody looks`, "Info")
		end
	elseif kind == "Weather" then
		-- Every client looks at it. The night's own weather is back with "Weather:Own".
		SharedState.set("TestWeather", if WeatherConfig.Plans[name] then name else nil)
		Notify.player(
			player,
			if WeatherConfig.Plans[name] then `Test: {name}` else "The night's own weather",
			"Info"
		)
	elseif kind == "Nights" then
		DataService.change(player, function(profile)
			profile.story.Unlocked = #NightConfig
		end)
		Notify.player(player, "Test: every night is unlocked", "Info")
	elseif kind == "Pages" then
		DataService.change(player, function(profile)
			for _, page in PageConfig do
				Story.addPage(profile, page.Id)
			end
		end)
		Notify.player(player, "Test: every page is found", "Info")
	elseif kind == "Dawn" then
		ShiftService.skipToDawn(DAWN_IN_SECONDS, workspace:GetServerTimeNow())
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
