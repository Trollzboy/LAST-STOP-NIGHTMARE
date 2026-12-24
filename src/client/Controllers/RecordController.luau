-- The player's level and achievements, opened from the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AchievementConfig = require(Shared.Config.AchievementConfig)
local ProgressConfig = require(Shared.Config.ProgressConfig)
local Progress = require(Shared.Logic.Progress)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local ListScreen = require(UI.ListScreen)
local Theme = require(UI.Theme)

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
	screen = ListScreen.new("Record", "Your record")
	local refreshers = {}
	for order, achievement in AchievementConfig do
		local _, heading, line = ListScreen.row(screen.list, achievement.Id, order, 0)
		table.insert(refreshers, function(profile)
			local isDone = profile.achievements[achievement.Id] ~= nil
			local count = math.min(profile.stats[achievement.Stat] or 0, achievement.Need)
			heading.Text = achievement.Title
			heading.TextColor3 = if isDone then Theme.Good else Theme.Text
			line.Text = if isDone
				then `{achievement.Detail}. Done`
				else `{achievement.Detail}. {count}/{achievement.Need} for {achievement.Coins} coins`
			line.TextColor3 = if isDone then Theme.Good else Theme.Muted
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
