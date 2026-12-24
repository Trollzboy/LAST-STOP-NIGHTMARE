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
local ANSWER_SECONDS = 3 -- without an answer by then, the button can be pressed again
local BOUGHT_SECONDS = 4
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
	local buying: string? = nil -- the Id of what was just asked for
	local bought: string? = nil -- the name of what the player just got
	local refresh: () -> ()
	local serial = 0
	-- Something that is true for a moment only.
	local function forget(seconds: number, change: () -> ())
		serial += 1
		local mine = serial
		task.delay(seconds, function()
			if serial == mine then
				change()
				refresh()
			end
		end)
	end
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
			if upgrade.Levels[owned() + 1] and not buying then
				buying = upgrade.Id
				remote:FireServer(upgrade.Id, owned() + 1)
				refresh()
				forget(ANSWER_SECONDS, function()
					buying = nil
				end)
			end
		end)
		local before: number? = nil -- the level last seen
		table.insert(refreshers, function(coins: number, playerLevel: number)
			local level = owned()
			local offer = upgrade.Levels[level + 1]
			if before and level > before and buying == upgrade.Id then
				buying, bought = nil, upgrade.Name
				forget(BOUGHT_SECONDS, function()
					bought = nil
				end)
			end
			before = if ProgressView.isLoaded() then level else nil
			heading.Text = upgrade.Name
			for i, pip in pips do
				pip.BackgroundColor3 = if i <= level then Theme.Good else Theme.Sunk
			end
			line.Text = if offer then offer.Text else upgrade.Levels[level].Text
			line.TextColor3 = if offer then Theme.Muted else Theme.Good
			local isLocked = offer ~= nil and playerLevel < offer.FromLevel
			local isAsked = buying == upgrade.Id
			local canBuy = offer ~= nil and not isLocked and coins >= offer.Cost and not isAsked
			button.Text = if isAsked
				then "Buying..."
				elseif not offer then "Owned"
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

	function refresh()
		local profile = ProgressView.profile()
		for _, refreshRow in refreshers do
			refreshRow(profile.coins, Progress.level(profile.xp))
		end
		local coins = if ProgressView.isLoaded() then `You have {profile.coins} coins. ` else ""
		screen.detail.Text = if bought
			then `You bought {bought}. {coins}`
			else coins .. (ProgressView.problem() or "The station uses the crew's best")
		screen.detail.TextColor3 = if bought then Theme.Good else Theme.Muted
	end
	ProgressView.onChanged(refresh)
end

return UpgradeController
