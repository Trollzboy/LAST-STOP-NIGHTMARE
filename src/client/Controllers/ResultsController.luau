--[[
	The end-of-shift summary in three columns: what you got, how the station did, and the crew. The grade is
	stamped at the top. The server decides when the lobby is back; the countdown says when.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local Progress = require(Shared.Logic.Progress)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local Modal = require(UI.Modal)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local WIDTH, MOST_HEIGHT = 868, 560
local COLUMN_GAP = 20
local ROW, LINE = 24, 21
local LETTER = 7.4 -- how wide a letter is at most, on average over a line
local COLUMNS = { You = 236, Station = 252, Crew = 304 } -- the goals need the most room
local LEVEL_SECONDS = 1.6 -- the bar takes this long to fill
local MOST_NAMED = 3 -- achievements; the rest are counted, to fit a phone
local GRADE_COLORS =
	{ S = Theme.Accent, A = Theme.Good, B = Theme.Good, C = Theme.Text, D = Theme.Bad, F = Theme.Bad }
-- The same icon for both: a check or a cross has turned parts, and those must not scroll (UI/Icons).
local GOALS = {
	Done = { icon = "Target", word = "done", color = Theme.Good },
	Failed = { icon = "Target", word = "missed", color = Theme.Muted },
}
GOALS.Open = GOALS.Failed

local ResultsController = {}

function ResultsController.start()
	local modal = Modal.new({
		Name = "Results",
		Title = "",
		Width = WIDTH,
		Height = MOST_HEIGHT,
		Layer = Theme.Layer.Results,
		IsForced = true,
	})
	local title = modal.title
	title.Size = UDim2.new(0, 230, 0, 38)
	local detail = Create.label({
		Name = "Detail",
		TextColor3 = Theme.Muted,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 250, 0.5, 2),
		Size = UDim2.new(1, -250 - 150, 0, 26),
		Parent = modal.header,
	})
	Create.label({
		Name = "GradeCaption",
		Style = "Label",
		Text = "Grade",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -62, 0.5, 0),
		Size = UDim2.fromOffset(70, 26),
		Parent = modal.header,
	})
	local gradeLine = Create.stroke(Theme.Text, 0, 2.5)
	local grade = Create.instance("TextLabel", {
		Name = "Grade",
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = Theme.Sunk,
		BorderSizePixel = 0,
		FontFace = Theme.Display,
		Position = UDim2.fromScale(1, 0.5),
		Rotation = -5, -- stamped by hand
		Size = UDim2.fromOffset(48, 48),
		TextSize = 40,
		Parent = modal.header,
	}, { Create.corner(Theme.CornerSmall), gradeLine })

	-- Scrolls only if a very small screen has to hold a very long night.
	local columns = Create.instance("ScrollingFrame", {
		Name = "Columns",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.Muted,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.fromScale(1, 1),
		Parent = modal.body,
	})
	local sides: { Frame } = {}
	local function measure()
		local tallest = 0
		for _, side in sides do
			tallest = math.max(tallest, side.Size.Y.Offset)
		end
		columns.CanvasSize = UDim2.fromOffset(0, tallest)
		modal:setHeight(math.min(MOST_HEIGHT, tallest + 48 + 10 + 2 * Theme.Pad))
	end
	local x = 0
	local function column(name: string): Frame
		local width = COLUMNS[name]
		local side = Create.box({
			Name = name,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(width, 0),
			Parent = columns,
		}, { Create.list(3) })
		Create.fit(side)
		side:GetPropertyChangedSignal("Size"):Connect(measure)
		x += width + COLUMN_GAP
		table.insert(sides, side)
		return side
	end
	local you, station, crew = column("You"), column("Station"), column("Crew")

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local function heading(parent: Frame, text: string)
		Create.label({
			Name = "Heading",
			Style = "Label",
			LayoutOrder = nextOrder(),
			Text = text,
			Parent = parent,
		})
	end
	-- A sentence, over as many lines as it needs.
	local function line(parent: Frame, text: string, color: Color3?): TextLabel
		local lines = math.max(1, math.ceil((utf8.len(text) or #text) * LETTER / parent.Size.X.Offset))
		return Create.label({
			Name = "Line",
			LayoutOrder = nextOrder(),
			Text = text,
			TextColor3 = color or Theme.Text,
			TextSize = 17,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, 0, 0, ROW + (lines - 1) * LINE),
			Parent = parent,
		})
	end
	-- What it is at the left, how much at the right.
	local function fact(parent: Frame, text: string, value: string, iconName: string?, color: Color3?)
		local room = 9 * #value + 10
		local start = if iconName then 24 else 0
		local row = Create.box({
			Name = "Fact",
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, ROW),
			Parent = parent,
		}, {
			Create.label({
				Name = "Text",
				Text = text,
				TextColor3 = color or Theme.Text,
				TextSize = 17,
				Position = UDim2.fromOffset(start, 0),
				Size = UDim2.new(1, -room - start, 1, 0),
			}),
			Create.label({
				Name = "Value",
				Style = "Strong",
				Text = value,
				TextColor3 = color or Theme.Text,
				TextSize = 17,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, room, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		})
		if iconName then
			Icons.new(iconName, 16, color or Theme.Text, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Parent = row,
			})
		end
	end

	local function clear()
		modal:close()
		for _, side in sides do
			for _, child in side:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end
	end

	-- How far the player is on the way to the next level, and how much of that is from tonight.
	local function showLevel(earned)
		local xp = ProgressView.profile().xp
		local level, share, left = Progress.standing(xp)
		if level ~= earned.level then
			return -- something newer was saved meanwhile
		end
		local _, before = Progress.standing(xp - earned.xp)
		local meter = Create.meter({
			Name = "LevelMeter",
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, 0, 0, 7),
			Parent = you,
		})
		Create.setMeter(meter, if earned.isNewLevel then 0 else before)
		Motion.to(meter:FindFirstChild("Fill") :: Frame, LEVEL_SECONDS, { Size = UDim2.fromScale(share, 1) })
		line(you, if left then `{left} XP to level {level + 1}` else "The highest level", Theme.Muted)
	end

	local function showEarned(summary)
		heading(you, "Your pay")
		for _, worker in summary.crew do
			if worker.key ~= Players.LocalPlayer.UserId then
				continue
			end
			local earned = worker.earned
			if not earned then
				line(you, "Your pay is added once your progress has loaded", Theme.Muted)
				return
			end
			local pay = line(you, `You earned {earned.coins} coins and {earned.xp} XP`, Theme.Accent)
			pay.FontFace, pay.TextSize = Theme.Display, 23
			pay.Size = UDim2.new(1, 0, 0, 32)
			if (worker.bonus or 0) > 0 then
				line(you, "With a bonus for work in your own job", Theme.Muted)
			end
			if earned.isNewLevel then
				line(you, `You reached level {earned.level}`, Theme.Good)
			end
			showLevel(earned)
			if earned.unlocked then
				line(you, `{Story.nightName(earned.unlocked)} is unlocked`, Theme.Good)
			end
			if #earned.achievements > 0 then
				local names =
					table.concat(earned.achievements, ", ", 1, math.min(#earned.achievements, MOST_NAMED))
				local rest = #earned.achievements - MOST_NAMED
				local more = if rest > 0 then ` and {rest} more` else ""
				line(you, `Achieved: {names}{more} (+{earned.bonus} coins)`, Theme.Good)
			end
			local problem = ProgressView.problem()
			if problem then
				line(you, problem, Theme.Bad)
			end
		end
	end

	local function showStation(summary)
		heading(station, "The station")
		if summary.reason then
			line(station, summary.reason, Theme.Bad)
		end
		local result, anomalies = summary.station, summary.anomalies
		fact(station, "Customers served", tostring(result.served))
		fact(station, "Customers who walked out", tostring(result.walkedOut))
		fact(station, "Reputation", tostring(result.reputation))
		fact(station, "Station earned", Money.format(result.earnings))
		if anomalies.met > 0 then
			local isAll = anomalies.stopped == anomalies.met
			fact(
				station,
				"Not people, turned away",
				`{anomalies.stopped} of {anomalies.met}`,
				nil,
				if isAll then Theme.Good else nil
			)
			if result.isHeld then
				line(station, `Letting {anomalies.served} of them in held your grade down`, Theme.Bad)
			end
			for _, mistake in anomalies.mistakes do
				line(station, mistake, Theme.Bad)
			end
		end
		for _, name in summary.regulars.hurt do
			line(station, `{name} was sent away, and stays away for two nights`, Theme.Bad)
		end
		for _, name in summary.regulars.taken do
			line(station, `{name} is missing`, Theme.Bad)
		end
	end

	local function showCrew(summary)
		heading(crew, `Goals, {summary.team.done} of {#summary.team.goals}`)
		for _, goal in summary.team.goals do
			local look = GOALS[goal.state]
			fact(crew, goal.text, look.word, look.icon, look.color)
		end
		heading(crew, "Crew")
		for _, worker in summary.crew do
			local pay = if worker.left then "left" else `{worker.pay} coins`
			local function text(name: string, style: string, words: string, y: number, isRight: boolean)
				return Create.label({
					Name = name,
					Style = style,
					Text = words,
					AnchorPoint = Vector2.new(if isRight then 1 else 0, 0),
					Position = UDim2.new(if isRight then 1 else 0, 0, 0, y),
					Size = UDim2.new(if isRight then 0 else 1, if isRight then 78 else -80, 0, 21),
					TextXAlignment = if isRight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				})
			end
			local achieved = text("Title", "Small", worker.title or "", 20, false)
			achieved.TextColor3 = Theme.Good
			Create.box({
				Name = "Worker",
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, 0, 0, 41),
				Parent = crew,
			}, {
				text("PlayerName", "Strong", shortName(worker.name), 0, false),
				text("Hours", "Small", string.format("%.1f hours", worker.hours), 20, true),
				text("Pay", "Strong", pay, 0, true),
				achieved,
			})
		end
	end

	local countdown = nil :: TextLabel?
	local function show(summary)
		clear()
		local survived = summary.outcome == "Survived"
		title.Text = if survived then "Night survived" else "Night failed"
		title.TextColor3 = if survived then Theme.Good else Theme.Bad
		detail.Text = `{Story.nightName(summary.night)} ended at {Clock.format(summary.endedHour)}`
		local color = GRADE_COLORS[summary.station.grade] or Theme.Text
		grade.Text, grade.TextColor3, gradeLine.Color = summary.station.grade, color, color
		showEarned(summary)
		showStation(summary)
		showCrew(summary)
		local label = line(you, "", Theme.Muted)
		label.Name = "Countdown"
		countdown = label
		modal:open()
		while countdown == label and modal:isOpen() do
			local endsAt = SharedState.get("StateEndsAt")
			local left = if endsAt then math.ceil(endsAt - workspace:GetServerTimeNow()) else 0
			label.Text = if left > 0 then `Back to the lobby in {left}` else ""
			task.wait(0.25)
		end
	end

	Net.remote(Net.Names.ShiftResults).OnClientEvent:Connect(show)
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") ~= "Results" then
			clear()
		end
	end)
end

return ResultsController
