-- The end-of-shift summary.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local ResultsController = {}

function ResultsController.start()
	local gui, scale = Create.screen("Results", 3)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(420, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextSize = 28,
		Size = UDim2.new(1, 0, 0, 36),
		Parent = panel,
	})
	local detail = Create.label({
		Name = "Detail",
		LayoutOrder = 2,
		TextColor3 = Theme.Muted,
		Parent = panel,
	})

	local function line(order: number, text: string, color: Color3?): TextLabel
		return Create.label({
			Name = "Line",
			LayoutOrder = order,
			Text = text,
			TextColor3 = color or Theme.Text,
			Parent = panel,
		})
	end

	local function clear()
		gui.Enabled = false
		for _, child in panel:GetChildren() do
			if child.Name == "Worker" or child.Name == "Line" then
				child:Destroy()
			end
		end
	end

	local function show(summary)
		clear()
		local survived = summary.outcome == "Survived"
		title.Text = if survived then "Shift survived" else "Shift failed"
		title.TextColor3 = if survived then Theme.Good else Theme.Bad
		detail.Text = `Shift {summary.shiftNumber} ended at {Clock.format(summary.endedHour)}`
		local station = summary.station
		if summary.reason then
			line(3, summary.reason, Theme.Bad)
		end
		line(4, `Grade {station.grade}`, Theme.Accent)
		line(5, `{station.served} customers served, {station.walkedOut} walked out`)
		line(6, `Reputation {station.reputation}`)
		line(7, `Station earned {Money.format(station.earnings)}`)
		local anomalies = summary.anomalies
		if anomalies and anomalies.met > 0 then
			line(8, `{anomalies.stopped} of {anomalies.met} things that were not people were turned away`)
			for _, mistake in anomalies.mistakes do
				local label = line(9, mistake, Theme.Bad)
				label.TextSize = 15
				label.TextWrapped = true
				label.Size = UDim2.new(1, 0, 0, 36)
			end
		end
		line(10, "Earnings are not saved yet", Theme.Muted)
		for i, worker in summary.crew do
			Create.label({
				Name = "Worker",
				LayoutOrder = 20 + i,
				Text = string.format("%s  -  %.1f hours worked", worker.name, worker.hours),
				Parent = panel,
			})
		end
		gui.Enabled = true
	end

	Net.remote(Net.Names.ShiftResults).OnClientEvent:Connect(show)
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") ~= "Results" then
			clear()
		end
	end)

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return ResultsController
