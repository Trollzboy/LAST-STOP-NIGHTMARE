-- The list of station upgrades, opened from the lobby. The server decides whether something can be bought.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Progress = require(Shared.Logic.Progress)
local Net = require(Shared.Net)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local ListScreen = require(UI.ListScreen)
local Theme = require(UI.Theme)

local BUTTON_WIDTH = 130

local UpgradeController = {}

local screen: ListScreen.ListScreen

function UpgradeController.open()
	screen.open()
end

function UpgradeController.start()
	screen = ListScreen.new("Upgrades", "Station upgrades")
	local remote = Net.remote(Net.Names.BuyUpgrade)

	local refreshers = {}
	for order, upgrade in UpgradeConfig do
		local row, heading, line = ListScreen.row(screen.list, upgrade.Id, order, BUTTON_WIDTH + 12)
		local button = Create.button({
			Name = "Buy",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, Theme.ButtonHeight),
			TextSize = 16,
			Parent = row,
		})
		local function owned(): number
			return ProgressView.profile().upgrades[upgrade.Id] or 0
		end
		button.Activated:Connect(function()
			if upgrade.Levels[owned() + 1] then
				remote:FireServer(upgrade.Id, owned() + 1)
			end
		end)
		table.insert(refreshers, function(coins: number, playerLevel: number)
			local level = owned()
			local offer = upgrade.Levels[level + 1]
			heading.Text = `{upgrade.Name}  {level}/{#upgrade.Levels}`
			line.Text = if offer then offer.Text else upgrade.Levels[level].Text
			line.TextColor3 = if offer then Theme.Text else Theme.Good
			local canBuy = offer and playerLevel >= offer.FromLevel and coins >= offer.Cost
			button.Text = if not offer
				then "Owned"
				elseif playerLevel < offer.FromLevel then `Needs level {offer.FromLevel}`
				else `{offer.Cost} coins`
			button.BackgroundColor3 = if canBuy then Theme.Accent else Theme.Button
			button.TextColor3 = if canBuy then Theme.OnAccent else Theme.Muted
		end)
	end

	ProgressView.onChanged(function()
		local profile = ProgressView.profile()
		local coins = if ProgressView.isLoaded() then `You have {profile.coins} coins. ` else ""
		screen.detail.Text = coins .. (ProgressView.problem() or "The station uses the crew's best")
		for _, refresh in refreshers do
			refresh(profile.coins, Progress.level(profile.xp))
		end
	end)
end

return UpgradeController
