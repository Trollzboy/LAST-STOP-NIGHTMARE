--[[
	The title screen: the station at night in slow camera shots, with the logo and the main menu at the left.

	It is only on this player's screen: the server and the others do not wait for it. Whoever joins while a
	shift is running skips it, and it goes by itself when one starts. The Workspace attribute SkipTitle leaves
	it out, for testing.

	The shots are invisible parts in the map with the tag TitleShot. The camera starts where the part is and
	looks where its front points. Attributes: Order, FieldOfView, Caption, and Drift, how far the camera moves
	during the shot, seen from the part.
]]
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Story = require(Shared.Logic.Story)
local SharedState = require(Shared.SharedState)
local Loading = require(ReplicatedFirst.First.Loading)
local Logo = require(ReplicatedFirst.First.Logo)
local HandbookController = require(script.Parent.HandbookController)
local OptionsController = require(script.Parent.OptionsController)
local PagesController = require(script.Parent.PagesController)
local RecordController = require(script.Parent.RecordController)
local SoundController = require(script.Parent.SoundController)
local UpgradeController = require(script.Parent.UpgradeController)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Curtain = require(UI.Curtain)
local Focus = require(UI.Focus)
local Modal = require(UI.Modal)
local Responsive = require(UI.Responsive)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local SHOT_SECONDS = 10
local SHOT_SHAPE = 16 / 9 -- the shots are made for this
local DIP = TweenInfo.new(0.7) -- each shot ends and begins in the dark
local FAILING_SECONDS = { 5, 3 } -- how long the last letters of the logo are lit, and then are not
local MOST_WAITING = 3 -- seconds for the first pictures to arrive; after that they may come in later
local BAR = 0.055 -- the dark bars above and below, as a share of the height

local WIDTH = Loading.LogoWidth
local LEFT = 44
local SHADE_WIDTH = 760 -- how far the dark at the left reaches
local LOGO_HEIGHT = Logo.heightFor(WIDTH)
local START_Y = LOGO_HEIGHT + 58
local START_HEIGHT = 68
local HEIGHT = START_Y + START_HEIGHT + Theme.Gap + Theme.ButtonHeight

local TitleScreenController = {}

type Shot = { from: CFrame, drift: Vector3, fieldOfView: number, caption: string }

local function getShots(): { Shot }
	local parts = CollectionService:GetTagged(MapTags.TitleShot)
	table.sort(parts, function(a, b)
		return (a:GetAttribute("Order") or 0) < (b:GetAttribute("Order") or 0)
	end)
	local shots = {}
	for i, part in parts do
		shots[i] = {
			from = part.CFrame,
			drift = part:GetAttribute("Drift") or Vector3.zero,
			fieldOfView = part:GetAttribute("FieldOfView") or 40,
			caption = part:GetAttribute("Caption") or "",
		}
	end
	return shots
end

-- Roblox keeps the height of the view the same. On a squarer screen this shows more above and below instead of
-- cutting off the sides, because the subject is at the right.
local function widen(fieldOfView: number): number
	local size = workspace.CurrentCamera.ViewportSize
	local missing = math.max(1, SHOT_SHAPE * size.Y / size.X)
	return math.deg(2 * math.atan(math.tan(math.rad(fieldOfView) / 2) * missing))
end

-- Waits until the station and the pictures on it have arrived, but not for long.
local function waitForView()
	local began, quiet = os.clock(), 0
	while quiet < 3 and os.clock() - began < MOST_WAITING do
		local isHere = #CollectionService:GetTagged(MapTags.TitleShot) > 0
		quiet = if isHere and ContentProvider.RequestQueueSize == 0 then quiet + 1 else 0
		task.wait(0.05)
	end
end

function TitleScreenController.start()
	Loading.reach(0.8)
	if workspace:GetAttribute("SkipTitle") or SharedState.get("State") == "Shift" then
		task.spawn(Loading.finish)
		return
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Behind the words: dark at the left, bars above and below, and the dark between two shots.
	local back = Create.screen("TitleShade", Theme.Layer.World, Enum.ScreenInsets.None)
	local side = Create.instance("Frame", {
		Name = "Side",
		BackgroundColor3 = Theme.Shade,
		BorderSizePixel = 0,
		Parent = back,
	}, {
		Create.instance("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new((LEFT + WIDTH) / SHADE_WIDTH, 0.3),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	Responsive.onResize(function()
		side.Size = UDim2.new(0, SHADE_WIDTH * Responsive.scale(), 1, 0) -- this gui is in pixels
	end)
	local dip = Create.instance("Frame", {
		Name = "Dip",
		BackgroundColor3 = Theme.Shade,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = back,
	})
	for name, edge in { Above = 0, Below = 1 } do
		Create.instance("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0, edge),
			BackgroundColor3 = Theme.Shade,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, edge),
			Size = UDim2.fromScale(1, BAR),
			ZIndex = 3,
			Parent = back,
		})
	end

	local gui = Create.screen("TitleScreen", Theme.Layer.Menu, Enum.ScreenInsets.DeviceSafeInsets)
	local column = Create.box({
		Name = "Menu",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, LEFT, 0.5, 6),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = gui,
	})
	-- The logo comes here from the loading screen.
	local place = Create.box({ Name = "Place", Size = UDim2.fromOffset(WIDTH, LOGO_HEIGHT), Parent = column })
	local logo = Logo.new(WIDTH, { Parent = place })
	logo.frame.Visible = false

	local rest = Create.box({ Name = "Rest", Size = UDim2.fromOffset(WIDTH, HEIGHT), Parent = column })
	local night = Create.label({
		Name = "Night",
		Style = "Label",
		TextSize = 24,
		TextColor3 = Theme.Text,
		Position = UDim2.fromOffset(0, LOGO_HEIGHT + 22),
		Size = UDim2.fromOffset(WIDTH - 110, 30),
		Parent = rest,
	})
	local here = Create.label({
		Name = "Here",
		TextColor3 = Theme.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(WIDTH - 104, LOGO_HEIGHT + 25),
		Size = UDim2.fromOffset(104, 24),
		Parent = rest,
	})
	local start = Create.button({
		Name = "Start",
		Kind = "Primary",
		Icon = "Right",
		Text = "Play",
		TextSize = 28,
		Position = UDim2.fromOffset(0, START_Y),
		Size = UDim2.fromOffset(WIDTH, START_HEIGHT),
		Parent = rest,
	})
	local key = Create.keycap({
		Name = "Key",
		Text = "Enter",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(56, 26),
		Parent = start,
	})
	local tiles = Create.row({
		Name = "Tiles",
		Position = UDim2.fromOffset(0, START_Y + START_HEIGHT + Theme.Gap),
		Size = UDim2.fromOffset(WIDTH, Theme.ButtonHeight),
		Parent = rest,
	}, 4)
	for i, item in
		{
			{ name = "Handbook", label = "Handbook", icon = "Book", open = HandbookController.open },
			{ name = "Upgrades", label = "Upgrades", icon = "Upgrade", open = UpgradeController.open },
			{ name = "Record", label = "Achievements", icon = "Trophy", open = RecordController.open },
			{ name = "Pages", label = "Pages", icon = "Page", open = PagesController.open },
		}
	do
		Create.tile({
			Name = item.name,
			Label = item.label,
			Icon = item.icon,
			LayoutOrder = i,
			Parent = tiles,
		}).Activated
			:Connect(item.open)
	end
	-- Not with the other buttons: those are about the game, this is about the screen.
	Create.button({
		Name = "Options",
		Kind = "Quiet",
		Icon = "Sliders",
		Text = "Options",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Theme.Margin, 0, 28),
		Size = UDim2.fromOffset(140, Theme.ButtonHeight),
		Parent = gui,
	}).Activated
		:Connect(OptionsController.open)
	-- Where this shot is, like the title on a film.
	local strip = Create.instance("Frame", {
		Name = "Strip",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Theme.Shade,
		BorderSizePixel = 0,
		Position = UDim2.new(1, 0, 1, -62),
		Size = UDim2.fromOffset(280, 34),
		Parent = gui,
	}, {
		Create.instance("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.2),
				NumberSequenceKeypoint.new(1, 0.1),
			}),
		}),
	})
	local caption = Create.label({
		Name = "Caption",
		Style = "Label",
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -30, 1, 0),
		TextTransparency = 1,
		Parent = strip,
	})

	local connections: { RBXScriptConnection } = {}
	local threads: { thread } = {}
	local isOpen, isLeaving = true, false

	local function refresh()
		night.Text = Story.nightName(SharedState.get("Night"))
		key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end
	-- Someone who is leaving can still be in the list.
	local function countPlayers(leaving: Player?)
		local count = 0
		for _, player in Players:GetPlayers() do
			count += if player == leaving then 0 else 1
		end
		here.Text = if count > 1 then `{count} here` else ""
	end

	local function close()
		if not isOpen then
			return
		end
		isOpen = false
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, thread in threads do
			if coroutine.status(thread) ~= "dead" then
				task.cancel(thread)
			end
		end
		gui:Destroy()
		back:Destroy()
		SoundController.loop("Title", false)
		GuiService.TouchControlsEnabled = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = nil
		end
		ViewPoint.set(nil)
		Focus.set("Menu", false)
	end

	local function leave()
		if isLeaving then
			return
		end
		isLeaving = true
		SoundController.play("Start")
		Curtain.through(close)
	end

	-- The camera. While there are no shots in the map, the title is in front of the dark.
	local shots: { Shot }, current, elapsed = {}, 1, 0
	local function findShots()
		shots = getShots()
		current = if #shots == 0 then 1 else (current - 1) % #shots + 1
		if #shots == 0 then
			dip.BackgroundTransparency = 0
		end
	end
	local function aim()
		local shot = shots[current]
		if shot then
			local share = if GuiService.ReducedMotionEnabled then 0 else elapsed / SHOT_SECONDS
			ViewPoint.set(shot.from * CFrame.new(shot.drift * share), widen(shot.fieldOfView))
		end
	end
	local function playShots()
		while true do
			if #shots == 0 then
				task.wait(1)
				findShots()
				elapsed = 0
				aim()
				continue
			end
			caption.Text = shots[current].caption
			Motion.to(caption, 1, { TextTransparency = 0 })
			TweenService:Create(dip, DIP, { BackgroundTransparency = 1 }):Play()
			task.wait(SHOT_SECONDS - DIP.Time)
			if #shots > 1 then
				Motion.to(caption, DIP.Time, { TextTransparency = 1 })
				TweenService:Create(dip, DIP, { BackgroundTransparency = 0 }):Play()
				task.wait(DIP.Time)
				current += 1
				findShots()
				elapsed = 0
				aim()
			end
		end
	end
	local function playLogo()
		while true do
			for i, seconds in FAILING_SECONDS do
				task.wait(seconds)
				logo:setFailing(i == 1)
			end
		end
	end

	Focus.set("Menu", true)
	GuiService.TouchControlsEnabled = false
	refresh()
	countPlayers()
	findShots()
	aim()
	rest.Visible = false
	gui.Parent = playerGui
	back.Parent = playerGui
	SoundController.loop("Title", true)

	start.Activated:Connect(leave)
	for _, connection in
		{
			RunService.RenderStepped:Connect(function(dt: number)
				elapsed += dt
				aim()
			end),
			UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
				if
					input.KeyCode == Enum.KeyCode.Return
					and not isUsed
					and rest.Visible
					and not Modal.isAnyOpen()
				then
					leave()
				end
			end),
			UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh),
			Players.PlayerAdded:Connect(function()
				countPlayers()
			end),
			Players.PlayerRemoving:Connect(countPlayers),
			SharedState.changed("Night"):Connect(refresh),
			SharedState.changed("State"):Connect(function()
				if SharedState.get("State") == "Shift" then
					close() -- the curtain is closed at this moment
				end
			end),
		}
	do
		table.insert(connections, connection)
	end

	-- Not one of `threads`: the loading screen must go away even if the title does not come.
	task.spawn(function()
		waitForView()
		if isOpen then
			-- From here on the camera can be seen, so it does not go back to the beginning any more.
			findShots()
			elapsed = 0
			aim()
		end
		Loading.finish(if isOpen then place else nil)
		if not isOpen then
			return
		end
		logo.frame.Visible = true
		rest.Visible = true
		Motion.enter(rest, -30, 0)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService:Select(rest)
		end
		table.insert(threads, task.spawn(playShots))
		if not GuiService.ReducedMotionEnabled then
			table.insert(threads, task.spawn(playLogo))
		end
	end)
end

return TitleScreenController
