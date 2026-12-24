-- The player's level and achievements, opened from the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AchievementConfig = require(Shared.Config.AchievementConfig)
local ProgressConfig = require(Shared.Config.ProgressConfig)
local Progress = require(Shared.Logic.Progress)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local ListScreen = require(UI.ListScreen)
local Theme = require(UI.Theme)

local AMOUNT_WIDTH = 150

local RecordController = {}

local screen: ListScreen.ListScreen

function RecordController.open()
	screen.open()
end

local function levelText(xp: number): string
	local level = Progress.level(xp)
	if level == ProgressConfig.MaxLevel then
		return `Level {level}, the highest`
	end
	return `Level {level}. {Progress.xpFor(level + 1) - xp} XP to level {level + 1}`
end

function RecordController.start()
	screen = ListScreen.new("Record", "Your achievements", 580)
	local refreshers = {}
	for order, achievement in AchievementConfig do
		local row, heading, line = ListScreen.row(screen.list, achievement.Id, order, AMOUNT_WIDTH + 40)
		for _, label in { heading, line } do
			label.Position += UDim2.fromOffset(40, 0)
		end
		local icon = Icons.new("Trophy", 26, Theme.Muted, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Parent = row,
		})
		local amount = Create.label({
			Name = "Amount",
			Style = "Strong",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 11),
			Size = UDim2.fromOffset(AMOUNT_WIDTH, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = row,
		})
		local meter = Create.meter({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 46),
			Size = UDim2.fromOffset(AMOUNT_WIDTH, 7),
			Parent = row,
		})
		heading.Text, line.Text = achievement.Title, achievement.Detail
		table.insert(refreshers, function(profile)
			local isDone = profile.achievements[achievement.Id] ~= nil
			local count = math.min(profile.stats[achievement.Stat] or 0, achievement.Need)
			local color = if isDone then Theme.Good else Theme.Text
			heading.TextColor3 = color
			Icons.set(icon, "Trophy", if isDone then Theme.Good else Theme.Muted)
			amount.Text = if isDone then "Done" else `{count}/{achievement.Need}, {achievement.Coins} coins`
			amount.TextColor3 = color
			Create.setMeter(
				meter,
				if isDone then 1 else count / achievement.Need,
				if isDone then Theme.Good else Theme.Accent
			)
		end)
	end
	ProgressView.onChanged(function()
		local profile = ProgressView.profile()
		screen.detail.Text = if ProgressView.isLoaded()
			then levelText(profile.xp)
			else ProgressView.problem() :: string
		for _, refresh in refreshers do
			refresh(profile)
		end
	end)
end

return RecordController
