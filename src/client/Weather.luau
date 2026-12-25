--[[
	The weather as it is on this screen right now. Logic/Weather works out what it should be; this moves there
	slowly, so that nothing jumps when a night begins or a player joins another state of the game.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Logic = require(Shared.Logic.Weather)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.Controllers.ShiftClock)

local UPDATE_SECONDS = 0.1
local TEST_HOUR = 3
local TEST_FASTER = 6
local NONE: Logic.Now = { Rain = 0, Fog = 0, Wind = 0, Wet = 0 } -- to compare with, and for the tests

local Weather = {}

local shown: Logic.Now = table.clone(WeatherConfig.Idle)
local seen: Logic.Now = table.clone(WeatherConfig.Idle) -- with its gusts and waves
local goal: Logic.Now = shown

-- The weather there should be, and whether a test asked for it.
local function read(): boolean
	local test = SharedState.get("TestWeather")
	if test == "None" then
		goal, shown = NONE, table.clone(NONE)
		return true
	elseif test and WeatherConfig.Plans[test] then
		goal = Logic.at(test, 0, TEST_HOUR)
		return true
	end
	local hour = ShiftClock.hour()
	if hour then
		local seed = SharedState.get("ShiftStartedAt")
		local name, late = Logic.plan(SharedState.get("Night") or 1, seed)
		goal = Logic.at(name, late, hour)
	elseif SharedState.get("State") ~= "Results" then
		goal = WeatherConfig.Idle
	end
	return false
end

-- Rain, Fog, Wind and Wet, from 0 to 1.
function Weather.now(): Logic.Now
	return seen
end

-- How hard it blows at this moment, `later` seconds down the wind. With the wind of the night in it.
function Weather.gust(later: number?): number
	return seen.Wind * Logic.gust(workspace:GetServerTimeNow(), later)
end

function Weather.start()
	read()
	shown = table.clone(goal)
	local since = 0
	local function update(seconds: number)
		local isTest = read()
		Logic.approach(shown, goal, seconds * WeatherConfig.PerSecond * (if isTest then TEST_FASTER else 1))
		seen = Logic.breathe(shown, workspace:GetServerTimeNow())
	end
	update(0)
	RunService.RenderStepped:Connect(function(seconds: number)
		since += seconds
		if since >= UPDATE_SECONDS then
			update(since)
			since = 0
		end
	end)
end

return Weather
