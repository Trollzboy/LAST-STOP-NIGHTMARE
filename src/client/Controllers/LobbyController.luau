--[[
	Lobby panel: who is here, who is ready, the night to play, your level and coins, the ready button and the
	countdown. Anyone may change the night; the server then asks everyone to be ready again.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local NightConfig = require(Shared.Config.NightConfig)
local Progress = require(Shared.Logic.Progress)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)
local PagesController = require(script.Parent.PagesController)
local RecordController = require(script.Parent.RecordController)
local UpgradeController = require(script.Parent.UpgradeController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local LobbyController = {}

-- The night to play, with a button on each side to change it.
local function createPicker(parent: Instance)
	local choose = Net.remote(Net.Names.ChooseNight)
	local row = Create.instance("Frame", {
		Name = "Night",
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = parent,
	})
	local function arrow(name: string, text: string, side: number, step: number): TextButton
		local button = Create.button({
			Name = name,
			Text = text,
			TextSize = 26,
			AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.fromScale(side, 0),
			Size = UDim2.fromOffset(Theme.ButtonHeight, Theme.ButtonHeight),
			Parent = row,
		})
		button.Activated:Connect(function()
			choose:FireServer(SharedState.get("Night") + step)
		end)
		return button
	end
	local previous, following = arrow("Previous", "<", 0, -1), arrow("Next", ">", 1, 1)
	local function text(name: string, y: number, height: number, size: number, color: Color3): TextLabel
		return Create.label({
			Name = name,
			TextSize = size,
			TextColor3 = color,
			Position = UDim2.fromOffset(Theme.ButtonHeight + 6, y),
			Size = UDim2.new(1, -2 * (Theme.ButtonHeight + 6), 0, height),
			Parent = row,
		})
	end
	local title = text("Title", 6, 26, 18, Theme.Text)
	title.FontFace = Theme.FontBold
	local detail = text("Detail", 32, 20, 15, Theme.Muted)
	local blurb = Create.label({
		Name = "Blurb",
		LayoutOrder = 4,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = Theme.Muted,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = parent,
	})

	local function refresh()
		local number, unlocked = SharedState.get("Night"), SharedState.get("Unlocked")
		local night, pages = NightConfig[number], Story.pagesOf(number)
		local found = 0
		for _, page in pages do
			found += if ProgressView.profile().pages[page.Id] then 1 else 0
		end
		title.Text = Story.nightName(number)
		detail.Text = `{night.Minutes} minutes`
			.. if #pages > 0 then `   {found} of {#pages} pages found` else ""
		blurb.Text = night.Blurb
		local isOpen = SharedState.get("State") == "Lobby"
		previous.Visible = isOpen and number > 1
		following.Visible = isOpen and number < #NightConfig
		-- The next night is there, but not yet.
		following.TextTransparency = if number < unlocked then 0 else 0.7
	end
	for _, name in { "Night", "Unlocked", "State" } do
		SharedState.changed(name):Connect(refresh)
	end
	ProgressView.onChanged(refresh)
end

function LobbyController.start()
	local localPlayer = Players.LocalPlayer
	local remote = Net.remote(Net.Names.SetReady)

	local gui, scale = Create.screen("Lobby", 2)
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(420, 0),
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
	createPicker(panel)
	local button = Create.instance("TextButton", {
		Name = "Ready",
		LayoutOrder = 5,
		FontFace = Theme.FontBold,
		TextSize = 20,
		Size = UDim2.new(1, 0, 0, 60),
		BorderSizePixel = 0,
		Parent = panel,
	}, {
		Create.instance("UICorner", { CornerRadius = Theme.Corner }),
	})

	local standing = Create.label({ Name = "Standing", LayoutOrder = 6, TextSize = 16, Parent = panel })
	local warning = Create.label({
		Name = "Problem",
		LayoutOrder = 7,
		TextColor3 = Theme.Bad,
		TextSize = 16,
		Parent = panel,
	})
	local town = Create.label({
		Name = "Town",
		LayoutOrder = 8,
		TextColor3 = Theme.Muted,
		TextSize = 14,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = panel,
	})
	local more = Create.row({ Name = "More", LayoutOrder = 9, Parent = panel }, 3)
	for i, spec in
		{
			{ "Upgrades", "Upgrades", UpgradeController.open },
			{ "Record", "Achievements", RecordController.open },
			{ "Pages", "Pages", PagesController.open },
		}
	do
		Create.button({
			Name = spec[1],
			LayoutOrder = i,
			Text = spec[2],
			TextSize = 15,
			TextWrapped = false,
			Parent = more,
		}).Activated
			:Connect(spec[3])
	end
	ProgressView.onChanged(function()
		local profile, problem = ProgressView.profile(), ProgressView.problem()
		standing.Text = `Level {Progress.level(profile.xp)}   {profile.coins} coins`
		standing.Visible = ProgressView.isLoaded()
		warning.Text = problem or ""
		warning.Visible = problem ~= nil
		town.Text = Story.townText(profile)
		town.Visible = Story.unlocked(profile) > 1 and problem == nil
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
