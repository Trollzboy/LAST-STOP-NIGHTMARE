--[[
	How the story ended for this player, after the last night. Dark behind it, line by line.
	The usual results are underneath, for whoever continues.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local StoryConfig = require(Shared.Config.StoryConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local MOST_LINES = 4
local LINE_SECONDS = 2.5 -- between lines
local FADE_SECONDS = 0.8

local EndingController = {}

-- Their own ending, or what the whole crew saw if their progress has not loaded.
local function endingOf(summary): string
	for _, worker in summary.crew do
		if worker.key == Players.LocalPlayer.UserId and worker.earned and worker.earned.ending then
			return worker.earned.ending
		end
	end
	return if summary.finale.clockedOut then "Truth" else "Escape"
end

-- What they could have done differently.
local function hint(finale): string
	if finale.clockedOut then
		return ""
	elseif finale.answer == "Serve" then
		return `He wanted you to know who he is. Your crew had {finale.pages} of the {StoryConfig.PagesForTruth} pages it takes.`
	end
	return "He only wanted to clock out."
end

function EndingController.start()
	local back = Create.screen("EndingShade", Theme.Layer.Ending - 1, Enum.ScreenInsets.None)
	back.Enabled = false
	Create.instance("Frame", {
		Name = "Dark",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Active = true, -- nothing underneath can be pressed
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	local gui = Create.screen("Ending", Theme.Layer.Ending)
	gui.Enabled = false
	local panel = Create.box({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(720, 0),
		Parent = gui,
	}, { Create.list(4) })
	local title = Create.label({
		Name = "Title",
		Style = "Display",
		LayoutOrder = 0,
		TextColor3 = Theme.Accent,
		TextSize = 48,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 58),
		Parent = panel,
	})
	local labels = {}
	for i = 1, MOST_LINES + 1 do -- the last is the hint
		local isHint = i > MOST_LINES
		labels[i] = Create.label({
			Name = `Line{i}`,
			LayoutOrder = i,
			FontFace = if isHint then Theme.Font else Theme.Typewriter,
			TextColor3 = if isHint then Theme.Muted else Theme.Text,
			TextSize = if isHint then 18 else 20,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 50),
			Parent = panel,
		})
	end
	Create.button({
		Name = "Continue",
		Kind = "Primary",
		LayoutOrder = MOST_LINES + 2,
		Text = "Continue",
		Size = UDim2.fromOffset(300, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			gui.Enabled = false
			back.Enabled = false
		end)
	Create.fit(panel);
	(panel:FindFirstChildOfClass("UIListLayout") :: UIListLayout).HorizontalAlignment =
		Enum.HorizontalAlignment.Center

	local telling: thread? = nil
	local function stop()
		if telling then
			task.cancel(telling)
			telling = nil
		end
	end
	local function show(summary)
		if not summary.finale then
			return
		end
		stop()
		local ending = StoryConfig.Endings[endingOf(summary)]
		title.Text = ending.Title
		-- They keep their place while they are hidden, so nothing moves.
		local texts = table.clone(ending.Lines)
		texts[MOST_LINES + 1] = hint(summary.finale)
		for i, label in labels do
			label.Text = texts[i] or ""
			label.TextTransparency = 1
		end
		gui.Enabled = true
		back.Enabled = true
		telling = task.spawn(function()
			for i, label in labels do
				task.wait(if i == 1 then 1 else LINE_SECONDS)
				Motion.to(label, FADE_SECONDS, { TextTransparency = 0 })
			end
			telling = nil
		end)
	end
	Net.remote(Net.Names.ShiftResults).OnClientEvent:Connect(show)
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") ~= "Results" then
			gui.Enabled = false
			back.Enabled = false
			stop()
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	back.Parent = Players.LocalPlayer.PlayerGui
end

return EndingController
