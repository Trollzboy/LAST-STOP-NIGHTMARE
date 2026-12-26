--[[
	The lobby: the crew at the left, tonight's shift and the ready button at the right, what the crew waits for
	at the top, and your own progress at the bottom. The middle stays free, so that you see the room.
	Anyone may change the night; the server then asks everyone to be ready again.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local NightConfig = require(Shared.Config.NightConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local Progress = require(Shared.Logic.Progress)
local Story = require(Shared.Logic.Story)
local Trades = require(Shared.Logic.Trades)
local Upgrades = require(Shared.Logic.Upgrades)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ProgressView = require(script.Parent.Parent.ProgressView)
local JobController = require(script.Parent.JobController)
local PagesController = require(script.Parent.PagesController)
local RecordController = require(script.Parent.RecordController)
local UpgradeController = require(script.Parent.UpgradeController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Dock = require(UI.Dock)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local SIDE_WIDTH = 296
local ROW = 54
local JUMP_ROOM = 32

local LobbyController = {}

-- The crew: a face, a name and whether they are ready.
local function createCrew(parent: Instance)
	local panel = Create.panel({
		Name = "Crew",
		Active = false, -- it lies where a thumb starts to walk, and there is nothing to press
		Position = UDim2.fromOffset(Theme.Margin, Theme.TopBar + 4),
		Size = UDim2.fromOffset(SIDE_WIDTH, 0),
		Parent = parent,
	})
	local title = Create.label({ Name = "Title", Style = "Label", Parent = panel })
	local rows: { [Player]: Frame } = {}

	local function addRow(player: Player): Frame
		local row = Create.instance("Frame", {
			Name = "Row",
			LayoutOrder = 1 + player.UserId % 1e6,
			BackgroundColor3 = Theme.Raised,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, ROW),
		}, {
			Create.corner(Theme.CornerSmall),
			Create.avatar(player, ROW - 10, { Position = UDim2.fromOffset(5, 5) }),
			Create.label({
				Name = "PlayerName",
				Style = "Strong",
				Text = shortName(player.DisplayName),
				Position = UDim2.fromOffset(58, 5),
				Size = UDim2.new(1, -58 - 34, 0, 23),
			}),
			Create.label({
				Name = "Status",
				Style = "Small",
				Position = UDim2.fromOffset(58, 28),
				Size = UDim2.new(1, -58 - 34, 0, 21),
			}),
			Icons.new("Clock", 20, Theme.Muted, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
			}),
		})
		row.Parent = panel
		return row
	end

	-- `leaving` may still be in the player list while it is being removed.
	return function(leaving: Player?)
		local ready, count = 0, 0
		for player, row in rows do
			if player == leaving or player.Parent ~= Players then
				row:Destroy()
				rows[player] = nil
			end
		end
		for _, player in Players:GetPlayers() do
			if player == leaving then
				continue
			end
			local row = rows[player] or addRow(player)
			rows[player] = row
			local isReady, isAway = player:GetAttribute("Ready") == true, player:GetAttribute("Away")
			local status = if isReady then "Ready" elseif isAway then "Away, not waited for" else "Not ready"
			local label = row:FindFirstChild("Status") :: TextLabel
			local color = if isReady then Theme.Good else Theme.Muted
			local job = Trades.get(player:GetAttribute("Trade"))
			label.Text = if job then `{job.Name}, {status:lower()}` else status
			label.TextColor3 = color
			Icons.set(row:FindFirstChild("Icon") :: Frame, if isReady then "Check" else "Clock", color)
			ready += if isReady then 1 else 0
			count += 1
		end
		title.Text = `Crew, {ready} of {count} ready`
	end
end

-- The night to play, with a button on each side to change it, and what is new in it.
local function createNight(parent: Frame)
	local choose = Net.remote(Net.Names.ChooseNight)
	local row = Create.box({
		Name = "Night",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = parent,
	})
	local function arrow(name: string, side: number, step: number): TextButton
		local button = Create.button({
			Name = name,
			Icon = if step < 0 then "Left" else "Right",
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
	local previous, following = arrow("Previous", 0, -1), arrow("Next", 1, 1)
	local function text(name: string, style: string, y: number, height: number): TextLabel
		return Create.label({
			Name = name,
			Style = style,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(Theme.ButtonHeight + 4, y),
			Size = UDim2.new(1, -2 * (Theme.ButtonHeight + 4), 0, height),
			Parent = row,
		})
	end
	local number = text("Number", "Small", 2, 21)
	number.TextColor3 = Theme.Accent
	local title = text("Title", "Heading", 23, 34)
	title.TextSize = 27
	local facts = Create.row({
		Name = "Facts",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = parent,
	}, 2)
	local length = Create.chip({ Name = "Length", LayoutOrder = 1, Tone = Theme.Text, Parent = facts })
	local pages = Create.chip({ Name = "Found", LayoutOrder = 2, Parent = facts })
	local blurb = Create.label({
		Name = "Blurb",
		LayoutOrder = 3,
		TextColor3 = Theme.Muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 46),
		Parent = parent,
	})

	local function refresh()
		local chosen, unlocked = SharedState.get("Night"), SharedState.get("Unlocked")
		local night, all = NightConfig[chosen], Story.pagesOf(chosen)
		local found = 0
		for _, page in all do
			found += if ProgressView.profile().pages[page.Id] then 1 else 0
		end
		number.Text = if chosen <= StoryConfig.LastNight
			then `Night {chosen} of {StoryConfig.LastNight}`
			else "After the story"
		title.Text = night.Title
		length.Text = `{night.Minutes} minutes`
		pages.Visible = #all > 0
		Create.setChip(pages, `{found} of {#all} pages`, if found == #all then Theme.Good else Theme.Text)
		blurb.Text = night.Blurb
		local isOpen = SharedState.get("State") == "Lobby"
		previous.Visible = isOpen and chosen > 1
		following.Visible = isOpen and chosen < #NightConfig
		-- The next night is there, but not yet.
		local isLocked = chosen >= unlocked
		following.Interactable = not isLocked
		Icons.set(
			following:FindFirstChild("Icon") :: Frame,
			if isLocked then "Lock" else "Right",
			if isLocked then Theme.Muted else Theme.Text
		)
	end
	for _, name in { "Night", "Unlocked", "State" } do
		SharedState.changed(name):Connect(refresh)
	end
	ProgressView.onChanged(refresh)
end

-- Your own level and coins, and the three lists.
local function createProgress(parent: Instance)
	local bar = Create.panel({
		Name = "Progress",
		Free = true,
		Active = false, -- its buttons take their own taps; the rest is for walking
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(630, Theme.ButtonHeight + 16),
		Parent = parent,
	})
	Responsive.onResize(function()
		local x = if Responsive.isCompact() then -JUMP_ROOM else 0 -- on a phone, clear of the jump button
		bar.Position = UDim2.new(0.5, x, 1, -Theme.Margin)
	end)
	local standing = Create.box({
		Name = "Standing",
		Position = UDim2.fromOffset(Theme.Pad, 8),
		Size = UDim2.new(0, 158, 1, -16),
		Parent = bar,
	})
	local level = Create.label({ Name = "Level", Style = "Heading", TextSize = 21, Parent = standing })
	level.Size = UDim2.new(0.5, 0, 0, 28)
	Icons.new("Coin", 18, Theme.Accent, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 6),
	}).Parent =
		standing
	local coins = Create.label({
		Name = "Coins",
		Style = "Number",
		TextSize = 20,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.45, 0),
		Size = UDim2.new(0.55, -24, 0, 28),
		Parent = standing,
	})
	local meter = Create.meter({ Position = UDim2.fromOffset(0, 32), Parent = standing })
	local untilNext = Create.label({
		Name = "UntilNext",
		Style = "Small",
		Position = UDim2.fromOffset(0, 39),
		Parent = standing,
	})
	local more = Create.row({
		Name = "More",
		Position = UDim2.fromOffset(158 + 2 * Theme.Pad, 8),
		Size = UDim2.new(1, -158 - 2 * Theme.Pad - 8, 0, Theme.ButtonHeight),
		Parent = bar,
	}, 3)
	local badge: TextLabel -- how many upgrades can be bought now
	for i, list in
		{
			{ name = "Upgrades", text = "Upgrades", icon = "Upgrade", open = UpgradeController.open },
			{ name = "Record", text = "Achievements", icon = "Trophy", open = RecordController.open },
			{ name = "Pages", text = "Pages", icon = "Page", open = PagesController.open },
		}
	do
		local button = Create.button({
			Name = list.name,
			LayoutOrder = i,
			Icon = list.icon,
			Text = list.text,
			TextSize = 19,
			Parent = more,
		})
		button.Activated:Connect(list.open)
		if list.name == "Upgrades" then
			badge = Create.badge(button)
			badge.AnchorPoint = Vector2.new(1, 0)
			badge.Position = UDim2.new(1, 4, 0, 4) -- in the room the padding leaves
		end
	end
	ProgressView.onChanged(function()
		local profile = ProgressView.profile()
		local now, share, left = Progress.standing(profile.xp)
		standing.Visible = ProgressView.isLoaded()
		level.Text = `Level {now}`
		coins.Text = tostring(profile.coins)
		Create.setMeter(meter, share)
		untilNext.Text = if left then `{left} XP to go` else "The highest level"
		Create.setBadge(badge, if ProgressView.isLoaded() then Upgrades.countAffordable(profile) else 0)
	end)
end

function LobbyController.start()
	local localPlayer = Players.LocalPlayer
	local remote = Net.remote(Net.Names.SetReady)
	local gui = Create.screen("Lobby", Theme.Layer.Hud, Enum.ScreenInsets.DeviceSafeInsets)

	local status = Create.panel({
		Name = "Status",
		Free = true,
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, Theme.Margin),
		Size = UDim2.fromOffset(430, 66),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		Style = "Heading",
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 30),
		Parent = status,
	})
	-- What people say about the town, or that progress is not being saved.
	local news = Create.label({
		Name = "News",
		Style = "Small",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 37),
		Size = UDim2.new(1, -16, 0, 21),
		Parent = status,
	})
	local refreshCrew = createCrew(gui)

	local tonight = Create.panel({
		Name = "Tonight",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(SIDE_WIDTH, 0),
		Parent = gui,
	})
	Responsive.onResize(
		function() -- beside the column of buttons, not under it; on a phone, clear of the jump button too
			local x = if Responsive.isCompact() then -JUMP_ROOM else 0
			tonight.Position = UDim2.new(1, x - Dock.Width, 0, Theme.TopBar + 4)
		end
	)
	createNight(tonight)
	local job = Create.button({
		Name = "Job",
		LayoutOrder = 4,
		Icon = "Person",
		Text = "Your job",
		TextSize = 19,
		Parent = tonight,
	})
	job.Size = UDim2.new(1, 0, 0, Theme.ButtonHeight)
	job.Activated:Connect(JobController.open)
	local button = Create.button({
		Name = "Ready",
		LayoutOrder = 5,
		Text = "Ready to clock in",
		TextSize = 26,
		Icon = "Check",
		Size = UDim2.new(1, 0, 0, 64),
		Parent = tonight,
	})
	createProgress(gui)

	ProgressView.onChanged(function()
		local profile, problem = ProgressView.profile(), ProgressView.problem()
		news.Text = problem
			or if Story.unlocked(profile) > 1 then Story.townText(profile) else "Highway 9, midnight"
		news.TextColor3 = if problem then Theme.Bad else Theme.Muted
		news:SetAttribute("IsProblem", problem ~= nil) -- for tests
	end)

	local function refreshReady(leaving: Player?)
		refreshCrew(leaving)
		local isReady = localPlayer:GetAttribute("Ready") == true
		button.Text = if isReady then "Cancel ready" else "Ready to clock in"
		Create.setKind(button, if isReady then "Secondary" else "Primary")
		local mine = Trades.get(localPlayer:GetAttribute("Trade"))
		if mine then
			job.Text = `Your job: {mine.Name}`
			Icons.set(job:FindFirstChild("Icon") :: Frame, mine.Icon, Theme.Accent)
		end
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
		local isOpen = (state == "Lobby" or state == "Intermission") and not Focus.has("Menu")
		if isOpen and not gui.Enabled then
			Motion.enter(tonight, 40, 0)
		end
		gui.Enabled = isOpen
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
		for _, name in { "Ready", "Away", "Trade" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				refreshReady()
			end)
		end
		refreshReady()
	end

	button.Activated:Connect(function()
		remote:FireServer(localPlayer:GetAttribute("Ready") ~= true)
	end)
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(refreshReady)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	SharedState.changed("State"):Connect(refreshState)
	Focus.onChanged(refreshState)
	refreshState()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return LobbyController
