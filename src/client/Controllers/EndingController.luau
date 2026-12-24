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
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local MOST_LINES = 4
local LINE_SECONDS = 2.5 -- between lines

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
	local gui, scale = Create.screen("Ending", 12)
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	Create.instance("Frame", {
		Name = "Dark",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Active = true, -- nothing underneath can be pressed
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(700, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 0,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextSize = 36,
		Size = UDim2.new(1, 0, 0, 56),
		Parent = panel,
	})
	local labels = {}
	for i = 1, MOST_LINES + 1 do -- the last is the hint
		labels[i] = Create.label({
			Name = `Line{i}`,
			LayoutOrder = i,
			TextSize = 20,
			TextWrapped = true,
			TextColor3 = if i > MOST_LINES then Theme.Muted else Theme.Text,
			Size = UDim2.new(1, 0, 0, 50),
			Parent = panel,
		})
	end
	Create.button({
		Name = "Continue",
		LayoutOrder = MOST_LINES + 2,
		Text = "Continue",
		Size = UDim2.new(0.5, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			gui.Enabled = false
		end)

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
		telling = task.spawn(function()
			for i, label in labels do
				task.wait(if i == 1 then 1 else LINE_SECONDS)
				label.TextTransparency = 0
			end
			telling = nil
		end)
	end
	Net.remote(Net.Names.ShiftResults).OnClientEvent:Connect(show)
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") ~= "Results" then
			gui.Enabled = false
			stop()
		end
	end)
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return EndingController
