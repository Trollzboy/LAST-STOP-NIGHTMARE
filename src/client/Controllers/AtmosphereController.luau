-- Moves the sky, light, fog and colour with the shift clock.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MoodConfig = require(Shared.Config.MoodConfig)
local Keyframes = require(Shared.Logic.Keyframes)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)

local UPDATE_SECONDS = 1

local AtmosphereController = {}

local function applyMood(hour: number)
	Lighting.ClockTime = hour
	local from, to, alpha = Keyframes.at(MoodConfig, hour)
	for group, target in { Lighting = Lighting, Atmosphere = Lighting.Atmosphere, Grade = Lighting.Grade } do
		for property, start in from[group] do
			local goal = to[group][property]
			target[property] = if typeof(start) == "Color3"
				then start:Lerp(goal, alpha)
				else start + (goal - start) * alpha
		end
	end
end

function AtmosphereController.start()
	Lighting:WaitForChild("Atmosphere")
	Lighting:WaitForChild("Grade")

	task.spawn(function()
		while true do
			local hour = ShiftClock.hour()
			if hour then
				applyMood(hour)
			elseif SharedState.get("State") ~= "Results" then
				applyMood(0)
			end
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return AtmosphereController
