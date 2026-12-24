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
local Focus = require(UI.Focus)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local SHOW_SECONDS = 5
local FADE = TweenInfo.new(1.5)
local WIDTH = 620
local DARK = 0.35 -- transparency of the band behind the words
local STRIPES = { { "Red", Theme.Red, 6 }, { "Cream", Theme.Text, 2 } }

local TitleController = {}

function TitleController.start()
	-- In front of the fade from the lobby.
	local gui = Create.screen("NightTitle", Theme.Layer.Title, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	-- A soft dark band, so that it reads in front of a lit window too. It fades out to both sides, and is
	-- behind everything else.
	local back = Create.screen("NightTitleShade", Theme.Layer.World, Enum.ScreenInsets.DeviceSafeInsets)
	back.Enabled = false
	local dark = Create.instance("Frame", {
		Name = "Dark",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Shade,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 0.5, -82),
		Size = UDim2.fromOffset(WIDTH, 188),
		Parent = back,
	}, {
		Create.instance("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0),
				NumberSequenceKeypoint.new(0.7, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	local frame = Create.box({
		Name = "Lines",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, -70),
		Size = UDim2.fromOffset(WIDTH, 170),
		Parent = gui,
	}, { Create.list(4) })
	local function line(name: string, order: number, style: string, color: Color3): TextLabel
		return Create.label({
			Name = name,
			Style = style,
			LayoutOrder = order,
			TextColor3 = color,
			TextStrokeTransparency = 0.5,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = frame,
		})
	end
	local lines = {
		line("Number", 1, "Heading", Theme.Accent),
		line("Title", 2, "Display", Theme.Text),
		line("Blurb", 4, "Body", Theme.Text),
	}
	-- The stripe of the station's canopy, drawn from the middle outwards.
	local band = Create.box({ Name = "Band", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 18), Parent = frame })
	local stripes = {}
	local y = 3
	for i, stripe in STRIPES do
		stripes[i] = Create.instance("Frame", {
			Name = stripe[1],
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = stripe[2],
			BorderSizePixel = 0,
			Position = UDim2.new(0.5, 0, 0, y),
			Parent = band,
		})
		y += stripe[3] + 2
	end

	local function setShown(isShown: boolean)
		gui.Enabled, back.Enabled = isShown, isShown
		Focus.set("Title", isShown)
	end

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
		dark.BackgroundTransparency = DARK
		for i, stripe in stripes do
			stripe.BackgroundTransparency = 0
			stripe.Size = UDim2.fromOffset(0, STRIPES[i][3])
			Motion.to(stripe, 0.9, { Size = UDim2.fromOffset(360, STRIPES[i][3]) })
		end
		setShown(true)
		task.wait(SHOW_SECONDS)
		if this ~= shown then
			return
		end
		for _, label in lines do
			TweenService:Create(label, FADE, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		for _, item in { dark, table.unpack(stripes) } do
			TweenService:Create(item, FADE, { BackgroundTransparency = 1 }):Play()
		end
		task.wait(FADE.Time)
		if this == shown then
			setShown(false)
		end
	end
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") == "Shift" then
			task.spawn(show)
		else
			shown += 1
			setShown(false)
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	back.Parent = Players.LocalPlayer.PlayerGui
end

return TitleController
