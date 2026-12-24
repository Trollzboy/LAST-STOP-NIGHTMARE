-- Moves the sky, light, fog and colour with the shift clock, and fades between areas.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local MoodConfig = require(Shared.Config.MoodConfig)
local Keyframes = require(Shared.Logic.Keyframes)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local Create = require(script.Parent.Parent.UI.Create)
local Theme = require(script.Parent.Parent.UI.Theme)

local FADE = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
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
	local gui = Create.screen("Fade", Theme.Layer.Fade, Enum.ScreenInsets.None)
	local cover = Create.instance("Frame", {
		Name = "Cover",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Lighting:WaitForChild("Atmosphere")
	Lighting:WaitForChild("Grade")

	-- Hides the jump when players are moved between the lobby and the station.
	local wasAtStation = nil
	local function onState()
		local state = SharedState.get("State")
		local atStation = state == "Shift" or state == "Results"
		if wasAtStation ~= nil and atStation ~= wasAtStation then
			cover.BackgroundTransparency = 0
			TweenService:Create(cover, FADE, { BackgroundTransparency = 1 }):Play()
		end
		wasAtStation = atStation
	end
	SharedState.changed("State"):Connect(onState)
	onState()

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
