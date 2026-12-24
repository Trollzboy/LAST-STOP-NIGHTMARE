-- The name of the night, for a few seconds when it begins. It covers nothing that can be pressed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local NightConfig = require(Shared.Config.NightConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local SHOW_SECONDS = 5
local FADE = TweenInfo.new(1.5)

local TitleController = {}

function TitleController.start()
	local gui, scale = Create.screen("NightTitle", 11) -- above the fade from the lobby
	gui.Enabled = false
	local frame = Create.instance("Frame", {
		Name = "Lines",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(700, 130),
		Parent = gui,
	}, {
		Create.instance("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function line(name: string, order: number, size: number, height: number, color: Color3): TextLabel
		return Create.label({
			Name = name,
			LayoutOrder = order,
			FontFace = if order == 2 then Theme.FontBold else Theme.Font,
			TextColor3 = color,
			TextSize = size,
			TextStrokeTransparency = 0.5,
			Size = UDim2.new(1, 0, 0, height),
			Parent = frame,
		})
	end
	local lines = {
		line("Number", 1, 20, 28, Theme.Accent),
		line("Title", 2, 48, 60, Theme.Text),
		line("Blurb", 3, 18, 28, Theme.Muted),
	}

	local shown = 0
	local function show()
		shown += 1
		local this, number = shown, SharedState.get("Night")
		local night = NightConfig[number]
		lines[1].Text = if number <= StoryConfig.LastNight then `Night {number}` else ""
		lines[2].Text = night.Title
		lines[3].Text = night.Blurb
		for _, label in lines do
			label.TextTransparency, label.TextStrokeTransparency = 0, 0.5
		end
		gui.Enabled = true
		task.wait(SHOW_SECONDS)
		for _, label in lines do
			if this == shown then
				TweenService:Create(label, FADE, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
		task.wait(FADE.Time)
		if this == shown then
			gui.Enabled = false
		end
	end
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") == "Shift" then
			task.spawn(show)
		else
			shown += 1
			gui.Enabled = false
		end
	end)
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return TitleController
