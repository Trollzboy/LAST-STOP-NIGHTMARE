-- Lobby panel: who is here, who is ready, your level and coins, the ready button and the countdown.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Progress = require(Shared.Logic.Progress)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)
local RecordController = require(script.Parent.RecordController)
local UpgradeController = require(script.Parent.UpgradeController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local LobbyController = {}

function LobbyController.start()
	local localPlayer = Players.LocalPlayer
	local remote = Net.remote(Net.Names.SetReady)

	local gui, scale = Create.screen("Lobby", 2)
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(380, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextSize = 20,
		Size = UDim2.new(1, 0, 0, 26),
		Parent = panel,
	})
	local rows = Create.instance("Frame", {
		Name = "Players",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = panel,
	}, {
		Create.instance("UIListLayout", { SortOrder = Enum.SortOrder.Name }),
	})
	local button = Create.instance("TextButton", {
		Name = "Ready",
		LayoutOrder = 3,
		FontFace = Theme.FontBold,
		TextSize = 20,
		Size = UDim2.new(1, 0, 0, 60),
		BorderSizePixel = 0,
		Parent = panel,
	}, {
		Create.instance("UICorner", { CornerRadius = Theme.Corner }),
	})

	local standing = Create.label({ Name = "Standing", LayoutOrder = 4, TextSize = 16, Parent = panel })
	local warning = Create.label({
		Name = "Problem",
		LayoutOrder = 5,
		TextColor3 = Theme.Bad,
		TextSize = 16,
		Parent = panel,
	})
	local more = Create.row({ Name = "More", LayoutOrder = 6, Parent = panel }, 2)
	Create.button({ Name = "Upgrades", LayoutOrder = 1, Text = "Upgrades", Parent = more }).Activated
		:Connect(UpgradeController.open)
	Create.button({ Name = "Record", LayoutOrder = 2, Text = "Achievements", Parent = more }).Activated
		:Connect(RecordController.open)
	ProgressView.onChanged(function()
		local profile, problem = ProgressView.profile(), ProgressView.problem()
		standing.Text = `Level {Progress.level(profile.xp)}   {profile.coins} coins`
		standing.Visible = ProgressView.isLoaded()
		warning.Text = problem or ""
		warning.Visible = problem ~= nil
	end)

	-- `leaving` may still be in the player list while it is being removed.
	local function refreshRows(leaving: Player?)
		for _, child in rows:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for _, player in Players:GetPlayers() do
			if player == leaving then
				continue
			end
			local ready = player:GetAttribute("Ready") == true
			local status = if ready
				then "Ready"
				elseif player:GetAttribute("Away") then "Away, not waited for"
				else "Not ready"
			local level = if player:GetAttribute("Level") then `  Lv {player:GetAttribute("Level")}` else ""
			Create.label({
				Name = player.Name,
				Text = `{shortName(player.DisplayName)}{level}  -  {status}`,
				TextColor3 = if ready then Theme.Good else Theme.Muted,
				Parent = rows,
			})
		end
		local isReady = localPlayer:GetAttribute("Ready") == true
		button.Text = if isReady then "Cancel ready" else "Ready to clock in"
		button.BackgroundColor3 = if isReady then Theme.Button else Theme.Accent
		button.TextColor3 = if isReady then Theme.Text else Theme.OnAccent
	end

	local function refreshTitle()
		local endsAt = SharedState.get("StateEndsAt")
		if SharedState.get("State") == "Intermission" and endsAt then
			local left = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
			title.Text = `Shift starts in {left}`
		else
			title.Text = "Waiting for everyone to be ready"
		end
	end

	local countdown: thread? = nil
	local function refreshState()
		local state = SharedState.get("State")
		gui.Enabled = state == "Lobby" or state == "Intermission"
		refreshTitle()
		if countdown then
			task.cancel(countdown)
			countdown = nil
		end
		if state == "Intermission" then
			countdown = task.spawn(function()
				while true do
					task.wait(0.2)
					refreshTitle()
				end
			end)
		end
	end

	local function watch(player: Player)
		for _, name in { "Ready", "Away", "Level" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				refreshRows()
			end)
		end
		refreshRows()
	end

	button.Activated:Connect(function()
		remote:FireServer(localPlayer:GetAttribute("Ready") ~= true)
	end)
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(refreshRows)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	SharedState.changed("State"):Connect(refreshState)
	refreshState()

	Responsive.track(scale)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return LobbyController
