-- Moves the sky with the shift clock, so dawn breaks as the shift ends, and fades between areas.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local Create = require(script.Parent.Parent.UI.Create)

local FADE = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local UPDATE_SECONDS = 1

local AtmosphereController = {}

function AtmosphereController.start()
	local gui = Create.screen("Fade", 10)
	gui.IgnoreGuiInset = true
	local cover = Create.instance("Frame", {
		Name = "Cover",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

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
				Lighting.ClockTime = hour
			elseif SharedState.get("State") ~= "Results" then
				Lighting.ClockTime = 0
			end
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return AtmosphereController
