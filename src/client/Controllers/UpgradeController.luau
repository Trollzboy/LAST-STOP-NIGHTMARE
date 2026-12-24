-- The list of station upgrades, opened from the lobby. The server decides whether something can be bought.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Progress = require(Shared.Logic.Progress)
local Net = require(Shared.Net)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local ListScreen = require(UI.ListScreen)
local Theme = require(UI.Theme)

local BUTTON_WIDTH = 160
local PIP = 22

local UpgradeController = {}

local screen: ListScreen.ListScreen

function UpgradeController.open()
	screen.open()
end

function UpgradeController.start()
	screen = ListScreen.new("Upgrades", "Station upgrades", 580)
	local remote = Net.remote(Net.Names.BuyUpgrade)

	local refreshers = {}
	for order, upgrade in UpgradeConfig do
		local most = #upgrade.Levels
		local row, heading, line = ListScreen.row(screen.list, upgrade.Id, order, BUTTON_WIDTH + 6)
		-- One small bar for each level, filled when it is owned.
		heading.Size = UDim2.new(1, -28 - BUTTON_WIDTH - 6 - most * (PIP + 4), 0, 26)
		local pips = {}
		for i = 1, most do
			pips[i] = Create.instance("Frame", {
				Name = "Pip",
				BackgroundColor3 = Theme.Sunk,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -BUTTON_WIDTH - 24 - (most - i) * (PIP + 4), 0, 19),
				Size = UDim2.fromOffset(PIP, 7),
				Parent = row,
			}, { Create.corner(3) })
		end
		local button = Create.button({
			Name = "Buy",
			Icon = "Coin",
			Text = "",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, Theme.ButtonHeight),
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
			heading.Text = upgrade.Name
			for i, pip in pips do
				pip.BackgroundColor3 = if i <= level then Theme.Good else Theme.Sunk
			end
			line.Text = if offer then offer.Text else upgrade.Levels[level].Text
			line.TextColor3 = if offer then Theme.Muted else Theme.Good
			local isLocked = offer ~= nil and playerLevel < offer.FromLevel
			local canBuy = offer ~= nil and not isLocked and coins >= offer.Cost
			button.Text = if not offer
				then "Owned"
				elseif isLocked then `Needs level {offer.FromLevel}`
				else `{offer.Cost} coins`
			-- What cannot be bought cannot be pressed, and says why.
			button.Interactable = canBuy
			Create.setKind(button, if canBuy then "Primary" else "Secondary")
			local icon = button:FindFirstChild("Icon") :: Frame
			icon.Visible = offer ~= nil
			Icons.set(icon, if isLocked then "Lock" else "Coin", button.TextColor3)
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
