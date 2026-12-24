-- The end-of-shift summary: what you earned and the station on the left, the crew on the right.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local ResultsController = {}

local WIDTH = 780
local MOST_NAMED = 3 -- achievements; the rest are counted, to fit a phone
local STATE_WORDS = { Done = "done", Failed = "missed", Open = "missed" }

function ResultsController.start()
	local gui, scale = Create.screen("Results", 3)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(WIDTH, 0),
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
	local columns = Create.instance("Frame", {
		Name = "Columns",
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = panel,
	})
	local function column(name: string, x: number): Frame
		return Create.instance("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(x, if x > 0 then 8 else 0, 0, 0),
			Size = UDim2.new(0.5, -8, 0, 0),
			Parent = columns,
		}, {
			Create.instance("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 5),
			}),
		})
	end
	local left, right = column("Station", 0), column("Crew", 0.5)

	local order = 0
	local function line(parent: Frame, text: string, color: Color3?, isSmall: boolean?): TextLabel
		order += 1
		return Create.label({
			Name = "Line",
			LayoutOrder = order,
			Text = text,
			TextColor3 = color or Theme.Text,
			TextSize = if isSmall then 15 else 17,
			TextWrapped = isSmall == true,
			Size = UDim2.new(1, 0, 0, if isSmall then 34 else 21),
			Parent = parent,
		})
	end

	local function clear()
		gui.Enabled = false
		for _, side in { left, right } do
			for _, child in side:GetChildren() do
				if child:IsA("TextLabel") then
					child:Destroy()
				end
			end
		end
	end

	local function showEarned(summary)
		for _, worker in summary.crew do
			if worker.key ~= Players.LocalPlayer.UserId then
				continue
			end
			local earned = worker.earned
			if not earned then
				line(left, "Your pay is added once your progress has loaded", Theme.Muted).TextSize = 15
				return
			end
			line(left, `You earned {earned.coins} coins and {earned.xp} XP`, Theme.Accent).FontFace =
				Theme.FontBold
			if earned.unlocked then
				line(left, `{Story.nightName(earned.unlocked)} is unlocked`, Theme.Good)
			end
			if earned.isNewLevel then
				line(left, `You reached level {earned.level}`, Theme.Good)
			end
			if #earned.achievements > 0 then
				local names =
					table.concat(earned.achievements, ", ", 1, math.min(#earned.achievements, MOST_NAMED))
				local rest = #earned.achievements - MOST_NAMED
				local more = if rest > 0 then ` and {rest} more` else ""
				line(left, `Achieved: {names}{more} (+{earned.bonus} coins)`, Theme.Good, true)
			end
			local problem = ProgressView.problem()
			if problem then
				line(left, problem, Theme.Bad).TextSize = 15
			end
		end
	end

	local function showStation(summary)
		local station = summary.station
		if summary.reason then
			line(left, summary.reason, Theme.Bad)
		end
		line(left, `Grade {station.grade}`, Theme.Accent).FontFace = Theme.FontBold
		line(left, `{station.served} customers served, {station.walkedOut} walked out`)
		line(left, `Reputation {station.reputation}`)
		line(left, `Station earned {Money.format(station.earnings)}`)
		local anomalies = summary.anomalies
		if anomalies.met > 0 then
			line(left, `{anomalies.stopped} of {anomalies.met} that were not people turned away`)
			for _, mistake in anomalies.mistakes do
				line(left, mistake, Theme.Bad, true)
			end
		end
	end

	local function showCrew(summary)
		line(right, `Goals: {summary.team.done} of {#summary.team.goals}`, Theme.Accent).FontFace =
			Theme.FontBold
		for _, goal in summary.team.goals do
			local color = if goal.state == "Done" then Theme.Good else Theme.Muted
			line(right, `{goal.text}  {STATE_WORDS[goal.state]}`, color)
		end
		for _, worker in summary.crew do
			local hours = string.format("%.1f hours", worker.hours)
			local pay = if worker.left then "left" else `{worker.pay} coins`
			line(right, `{shortName(worker.name)}  {hours}  {pay}`).FontFace = Theme.FontBold
			if worker.title then
				line(right, worker.title, Theme.Good).TextSize = 15
			end
		end
	end

	local function show(summary)
		clear()
		local survived = summary.outcome == "Survived"
		title.Text = if survived then "Night survived" else "Night failed"
		title.TextColor3 = if survived then Theme.Good else Theme.Bad
		detail.Text = `{Story.nightName(summary.night)} ended at {Clock.format(summary.endedHour)}`
		showEarned(summary)
		showStation(summary)
		showCrew(summary)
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
