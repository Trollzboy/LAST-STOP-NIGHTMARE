--[[
	Which night the crew plays. They can choose any night that one of them has unlocked, in the lobby.
	Other services ask current() what tonight is like. See Config/NightConfig.

	Shares "Night", the chosen one, and "Unlocked", the highest that anyone here may choose.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local NightConfig = require(Shared.Config.NightConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local Requests = require(script.Parent.Parent.Requests)
local DataService = require(script.Parent.DataService)

local NightService = {}

local isSettled = false -- false until the first player's progress has loaded, or someone chose
local listeners: { () -> () } = {}

-- Calls back when the crew's choice changes while they are in the lobby.
function NightService.onChosen(listener: () -> ())
	table.insert(listeners, listener)
end

function NightService.number(): number
	return SharedState.get("Night")
end

function NightService.current(): any
	return NightConfig[NightService.number()]
end

-- How long tonight is, compared with a full night. Pay and experience follow it.
function NightService.worth(): number
	return NightService.current().Minutes * 60 / ShiftConfig.LengthSeconds
end

-- AnomalyConfig as it is tonight for strangers: only the rules in force, and the night's own casting.
function NightService.anomalies(): any
	local night = NightService.current()
	local casting = table.clone(AnomalyConfig.Casting)
	for key, value in night.Casting or {} do
		casting[key] = value
	end
	local rules = {}
	for i = 1, night.Rules do
		if not AnomalyConfig.Rules[i].Regulars then
			table.insert(rules, AnomalyConfig.Rules[i])
		end
	end
	return {
		Rules = rules,
		Habits = AnomalyConfig.Habits,
		Casting = casting,
	}
end

local function choose(number: number)
	if SharedState.get("Night") ~= number then
		SharedState.set("Night", number)
		for _, listener in listeners do
			listener()
		end
	end
end

-- Studio only: a night to play whatever has been unlocked.
local function testNight(): number?
	local number = RunService:IsStudio() and workspace:GetAttribute(ShiftConfig.TestNightAttribute)
	return if Story.isNight(number, #NightConfig) then number else nil
end

local function profiles(leaving: Player?): { any }
	local list = {}
	for _, player in Players:GetPlayers() do
		local profile = player ~= leaving and DataService.profile(player)
		if profile then
			table.insert(list, profile)
		end
	end
	return list
end

local function refresh(leaving: Player?)
	local unlocked, isLoaded = testNight() or 1, false
	for _, profile in profiles(leaving) do
		unlocked = math.max(unlocked, Story.unlocked(profile))
		isLoaded = true
	end
	SharedState.set("Unlocked", unlocked)
	if SharedState.get("State") ~= "Lobby" then
		return -- tonight stays what it is
	end
	if isLoaded and not isSettled then
		isSettled = true
		choose(testNight() or unlocked)
	else
		choose(math.min(NightService.number(), unlocked))
	end
end

-- The progress of everyone who is here and has loaded.
function NightService.crew(): { any }
	return profiles()
end

-- After surviving a night, the lobby offers the next one.
function NightService.moveOn(survived: number)
	if not testNight() then
		SharedState.set("Night", math.min(survived + 1, #NightConfig))
	end
end

function NightService.start()
	SharedState.set("Unlocked", testNight() or 1)
	SharedState.set("Night", testNight() or 1)
	DataService.onChanged(function()
		refresh()
	end)
	SharedState.changed("State"):Connect(function()
		refresh()
	end)
	Players.PlayerRemoving:Connect(function(player)
		refresh(player)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				return
			end
		end
		isSettled = false -- nobody left: the next to arrive starts with their own
	end)
	Requests.listen(Net.Names.ChooseNight, {
		args = { "number" },
		states = { Lobby = true },
		burst = 8,
		perSecond = 4,
	}, function(_, number)
		if Story.isNight(number, SharedState.get("Unlocked")) then
			isSettled = true
			choose(number)
		end
	end)
end

return NightService
