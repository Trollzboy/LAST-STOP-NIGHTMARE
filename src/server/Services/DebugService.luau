-- The Studio test menu. The commands do nothing in the live game, whatever a client sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Customers = require(Shared.Config.Customers)
local GhostConfig = require(Shared.Config.GhostConfig)
local NightConfig = require(Shared.Config.NightConfig)
local PageConfig = require(Shared.Config.PageConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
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
local falseOne = 0 -- the last one "False:Next" brought
local regular = 0 -- the last one "Regular:Next" sent
local REGULARS = {}
for name, archetype in Customers do
	if archetype.IsRegular then
		table.insert(REGULARS, name)
	end
end
table.sort(REGULARS)

-- "Event:Blackout", "Tell:NoSteps", "Guest:Earl", "Regular:Next", "False:Next", "False:Arthur", "Coffee:Next",
-- "Motel:Next", "Resident:Maren", "Ghost:Vacancy", "Weather:Storm", "Down",
-- "Coins", "Nights", "Pages" or "Dawn"
local function execute(player: Player, command: string)
	local kind, name = command:match("^(%a+):?(%a*)$")
	if kind == "Event" then
		local started = NightDirectorService.force(name)
		Notify.player(player, if started then `Test: {name}` else `{name} cannot start right now`, "Info")
	elseif kind == "Tell" then
		for _, rule in AnomalyConfig.Rules do
			if rule.Id == name and not rule.Regulars then
				AnomalyService.force(name)
				Notify.player(player, `Test: the next customer is {name}`, "Info")
			end
		end
	elseif kind == "Guest" then
		if Customers[name] and Customers[name].Case and SharedState.get("State") == "Shift" then
			local isComing = CustomerService.invite(name)
			Notify.player(player, `Test: {name} is {if isComing then "coming" else "here already"}`, "Info")
		end
	elseif kind == "Regular" then
		-- "Regular:Next" sends those who are at their place to the counter, by turns.
		for _ = 1, #REGULARS do
			regular = regular % #REGULARS + 1
			local who = REGULARS[regular]
			if ResidentService.isReady(who) and CustomerService.invite(who) then
				Notify.player(player, `Test: {who} is coming`, "Info")
				return
			end
		end
		Notify.player(player, "Nobody can come now. Try Resident:Everyone first", "Info")
	elseif kind == "False" then
		-- "False:Next" brings somebody who only looks like a regular, by turns.
		if SharedState.get("State") ~= "Shift" then
			return
		end
		for _ = 1, #REGULARS do
			local who = name
			if name == "Next" then
				falseOne = falseOne % #REGULARS + 1
				who = REGULARS[falseOne]
			end
			if ResidentConfig.People[who] and CustomerService.impersonate(who) then
				Notify.player(player, `Test: a false {who} is coming`, "Info")
				return
			end
		end
		Notify.player(player, "No false one can come now", "Info")
	elseif kind == "Coffee" then
		-- "Coffee:Next" brings somebody to the coffee counter.
		if SharedState.get("State") == "Shift" then
			local isComing = CustomerService.seat()
			local answer = if isComing then "Test: somebody wants coffee" else "No stool is free now"
			Notify.player(player, answer, "Info")
		end
	elseif kind == "Motel" then
		-- "Motel:Next" brings somebody to the motel desk.
		if SharedState.get("State") == "Shift" then
			local isComing = CustomerService.lodge()
			local answer = if isComing
				then "Test: somebody wants a room"
				else "The desk is taken, or no room is free"
			Notify.player(player, answer, "Info")
		end
	elseif kind == "Mechanic" then
		-- "Mechanic:Next" brings a broken car.
		if SharedState.get("State") == "Shift" then
			local isComing = CustomerService.breakDown()
			local answer = if isComing then "Test: a broken car is coming" else "No pump is free now"
			Notify.player(player, answer, "Info")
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
