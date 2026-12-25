--[[
	What a player needs to see all through a shift, and no more than that, because it is in front of their own eyes:
	one thin bar with the station's reputation, the time and what was earned. A change shows itself beside the bar for
	a moment. Under it, what is wrong right now and which way to go. At the bottom, in one line, the box in your
	arms, or how much breath is left while that is not all of it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Tasks = require(Client.Tasks)
local MoveController = require(script.Parent.MoveController)
local ShiftClock = require(script.Parent.ShiftClock)
local UI = Client.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Pointer = require(UI.Pointer)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local UPDATE_SECONDS = 0.25
local LOW_REPUTATION = 25
local WIDTH, HEIGHT, SIDE = 336, Theme.HudHeight, 116
local NEWS_WIDTH, NEWS_HEIGHT = 82, 28 -- beside the bar
local CHANGE_SECONDS = 0.9 -- an amount that changed keeps its colour this long
local GAIN_SECONDS = 2 -- and says by how much for this long
local ALERT_WIDTH, ALERT_HEIGHT = 344, 36 -- on a phone it just fits between the messages and the crew list
local ALERT_TOP = HEIGHT + 12
local BOX_WIDTH, BOX_HEIGHT = 336, 38
local BREATH_WIDTH = 150
local DANGERS = {
	Watching = { text = "Someone is standing outside", icon = "Eye", color = Theme.Accent, canWait = true },
	Hunting = { text = "It is looking for you. Hide", icon = "Warning", color = Theme.Bad },
	Chasing = { text = "It is chasing someone", icon = "Warning", color = Theme.Bad },
}

-- What a creature does, and with it what to do about it: nobody has to remember which is which.
local function creatureNews(): any
	local kind, state = CreatureConfig.Kinds[SharedState.get("Creature")], SharedState.get("CreatureState")
	if not kind or not state then
		return nil
	end
	return {
		text = if state == "Chasing"
			then kind.Chase
			elseif state == "Busy" then kind.Busy or kind.Notice
			else kind.Notice,
		icon = if state == "Watching" then "Eye" else "Warning",
		color = if state == "Watching" then Theme.Accent else Theme.Bad,
	}
end

local HudController = {}

-- An amount at the left or right end of the bar, and what there is to say about it, outside the bar.
local function amount(bar: Frame, name: string, iconName: string, isRight: boolean)
	local side = if isRight then 1 else 0
	local align = if isRight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local cell = Create.box({
		Name = name,
		AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.new(side, if isRight then -12 else 12, 0, 0),
		Size = UDim2.fromOffset(SIDE, HEIGHT),
		Parent = bar,
	})
	Icons.new(iconName, 18, Theme.Muted, {
		AnchorPoint = Vector2.new(side, 0.5),
		Position = UDim2.new(side, 0, 0.5, -2),
	}).Parent =
		cell
	local value = Create.label({
		Name = "Value",
		Style = "Number",
		TextSize = 19,
		TextXAlignment = align,
		Position = UDim2.fromOffset(if isRight then 0 else 25, 0),
		Size = UDim2.new(1, -25, 1, -4),
		Parent = cell,
	})
	local news = Create.instance("TextLabel", {
		Name = "Caption",
		AnchorPoint = Vector2.new(1 - side, 0.5),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Create.hudTransparency(),
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		Position = UDim2.new(side, if isRight then 12 + 6 else -12 - 6, 0.5, 0),
		Size = UDim2.fromOffset(NEWS_WIDTH, NEWS_HEIGHT),
		Text = "",
		TextSize = 17,
		Visible = false,
		Parent = cell,
	}, { Create.corner(Theme.CornerSmall) })
	return value, news
end

function HudController.start()
	-- The crew list does this job, and Roblox's own list would cover the buttons at the right.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

	local gui = Create.screen("HUD", Theme.Layer.Hud, Enum.ScreenInsets.DeviceSafeInsets)
	local bar = Create.panel({
		Name = "Clock",
		Free = true,
		Active = false, -- nothing to press, so taps go through
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundTransparency = Create.hudTransparency(),
		Parent = gui,
	})
	local reputationLabel, reputationCaption = amount(bar, "Reputation", "Medal", false)
	local moneyLabel, moneyCaption = amount(bar, "Money", "Cash", true)
	local timeLabel = Create.label({
		Name = "Time",
		Style = "Number",
		TextSize = 22,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.new(1, 0, 1, -4),
		Parent = bar,
	})
	local progress = Create.meter({
		Name = "Progress",
		Position = UDim2.new(0, 12, 1, -6),
		Size = UDim2.new(1, -24, 0, 3),
		Parent = bar,
	})
	-- What the Attendant is doing, and what is wrong at the station, with an arrow to where it is put right.
	local function createAlert(name: string, y: number): (TextLabel, any)
		local banner = Create.banner({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(ALERT_WIDTH, ALERT_HEIGHT),
			Visible = false,
			Parent = gui,
		})
		local pointer = Pointer.new(22, Theme.Bad, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 32, 0.5, 0), -- in the room the padding leaves
			Parent = banner,
		})
		return banner, pointer
	end
	local first, firstPointer = createAlert("Alert", ALERT_TOP)
	local second, secondPointer = createAlert("Alert2", ALERT_TOP + ALERT_HEIGHT + 6)

	local box = Create.panel({
		Name = "Box",
		Free = true,
		Active = false,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin),
		Size = UDim2.fromOffset(BOX_WIDTH, BOX_HEIGHT),
		BackgroundTransparency = Create.hudTransparency(),
		Visible = false,
		Parent = gui,
	})
	Icons.new("Box", 20, Theme.Accent, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 11, 0.5, -2),
	}).Parent =
		box
	local boxCount = Create.label({
		Name = "Count",
		Style = "Strong",
		TextSize = 17,
		Position = UDim2.fromOffset(39, 0),
		Size = UDim2.new(0, 144, 1, -4),
		Parent = box,
	})
	local boxAdvice = Create.label({
		Name = "Advice",
		Style = "Small",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 138, 1, -4),
		Parent = box,
	})
	local boxMeter = Create.meter({
		Name = "Left",
		Position = UDim2.new(0, 11, 1, -6),
		Size = UDim2.new(1, -22, 0, 3),
		Parent = box,
	})

	-- Nobody can run with a box, so breath takes its place. Only while it is not full.
	local breath = Create.meter({
		Name = "Breath",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin - 8),
		Size = UDim2.fromOffset(BREATH_WIDTH, 5),
		Visible = false,
		Parent = gui,
	})
	local function refreshBreath()
		local left, isSpent = MoveController.breath()
		local isTaken = Focus.has("Register") or Focus.has("Cameras") or Focus.has("Hiding")
		local isShown = left < 0.995 and not isTaken and not box.Visible
		if breath.Visible ~= isShown then
			breath.Visible = isShown
		end
		if isShown then
			Create.setMeter(breath, left, if isSpent then Theme.Bad else Theme.Text)
		end
	end
	RunService.RenderStepped:Connect(refreshBreath)

	-- The most important first. A phone has room for one, and there somebody who only stands outside can wait.
	local function refreshAlerts()
		local list = {}
		for _, objective in Tasks.list() do
			if objective.alert then
				table.insert(list, {
					text = objective.alert,
					icon = objective.icon,
					color = Theme.Bad,
					place = Tasks.place(objective.id),
				})
			end
		end
		local danger = DANGERS[SharedState.get("Danger")] or creatureNews()
		if danger then
			local isLast = danger.canWait and Responsive.isCompact()
			table.insert(list, if isLast then #list + 1 else 1, danger)
		end
		-- Someone who is being chased has bigger news in the same place.
		local room = if Focus.has("Danger") then 0 elseif Responsive.isCompact() then 1 else 2
		for i, slot in { { first, firstPointer }, { second, secondPointer } } do
			local banner, pointer = slot[1], slot[2]
			local news = if i <= room then list[i] else nil
			banner.Visible = news ~= nil
			pointer:set(news and news.place)
			if news then
				Create.setBanner(banner, news.text, news.icon, news.color)
				Icons.set(pointer.icon, "Point", news.color);
				(banner:FindFirstChildOfClass("UIPadding") :: UIPadding).PaddingRight =
					UDim.new(0, if news.place then 42 else 14) -- room for the arrow
			end
		end
	end

	local localPlayer = Players.LocalPlayer
	local carried: number? = nil
	local function refreshBox()
		local count = localPlayer:GetAttribute("BoxCount")
		local isTaken = Focus.has("Register") or Focus.has("Cameras") or Focus.has("Hiding")
		local isNew = count ~= nil and not box.Visible and not isTaken
		box.Visible = count ~= nil and not isTaken -- their buttons are in the same place
		if count then
			local capacity, shelves = Tasks.boxCapacity(), Tasks.shelvesWithRoom()
			boxCount.Text = `Box: {count} of {math.max(count, capacity)} items`
			boxAdvice.Text = if shelves == 0
				then "Every shelf is full"
				elseif shelves == 1 then "1 shelf has room"
				else `{shelves} shelves have room`
			local share = count / math.max(count, capacity)
			if isNew then
				Create.setMeter(boxMeter, share)
				Motion.enter(box, 0, 24)
			elseif carried and count ~= carried then
				Motion.to(boxMeter:FindFirstChild("Fill") :: Frame, Theme.Smooth, {
					Size = UDim2.fromScale(share, 1),
				})
				boxCount.TextColor3 = Theme.Good
				Motion.to(boxCount, CHANGE_SECONDS, { TextColor3 = Theme.Text })
			end
		end
		carried = count
	end

	-- An amount shows its change in colour for a moment.
	local function change(label: TextLabel, before: number, after: number, normal: Color3)
		label.TextColor3 = normal
		if after ~= before then
			label.TextColor3 = if after > before then Theme.Good else Theme.Bad
			Motion.to(label, CHANGE_SECONDS, { TextColor3 = normal })
		end
	end
	-- Beside the bar it says for a moment by how much. A newer change takes its place.
	local gains: { [TextLabel]: number } = {}
	local function gain(caption: TextLabel, text: string, color: Color3, after: () -> ())
		local serial = (gains[caption] or 0) + 1
		gains[caption] = serial
		caption.Text, caption.TextColor3, caption.Visible = text, color, true
		task.delay(GAIN_SECONDS, function()
			if gains[caption] == serial then
				gains[caption] = 0
				after()
			end
		end)
	end
	local reputation: number, earnings: number = 0, 0
	local isCounting = false -- the first amounts of a shift are not a change
	local function captionReputation()
		local isLow = (SharedState.get("Reputation") or 0) <= LOW_REPUTATION
		reputationCaption.Text = if isLow then "Too low" else ""
		reputationCaption.TextColor3 = Theme.Bad
		reputationCaption.Visible = isLow and SharedState.get("Earnings") ~= nil
	end
	local function captionMoney()
		moneyCaption.Text, moneyCaption.Visible = "", false
	end
	local function refreshStation()
		local now, earned = SharedState.get("Reputation") or 0, SharedState.get("Earnings") or 0
		local isLow = now <= LOW_REPUTATION
		reputationLabel.Text = tostring(now)
		change(reputationLabel, reputation, now, if isLow then Theme.Bad else Theme.Text)
		moneyLabel.Text = Money.format(earned)
		change(moneyLabel, earnings, earned, Theme.Text)
		if (gains[reputationCaption] or 0) == 0 then
			captionReputation()
		end
		--[[
			A gain of reputation is not spelled out. An impostor who is served pays like anyone else but earns no
			reputation, and a missing "+2" would tell who it was. Right calls say their gain in a message.
		]]
		local isRunning = SharedState.get("Earnings") ~= nil
		if isCounting and isRunning and now < reputation then
			gain(reputationCaption, `{now - reputation}`, Theme.Bad, captionReputation)
		end
		if isCounting and earned > earnings then
			gain(moneyCaption, `+{Money.format(earned - earnings)}`, Theme.Good, captionMoney)
		end
		reputation, earnings = now, earned
		isCounting = isRunning
	end

	SharedState.dangerChanged(refreshAlerts)
	Tasks.onChanged(function()
		refreshAlerts()
		refreshBox()
	end)
	Responsive.onResize(refreshAlerts, gui)
	SharedState.changed("Reputation"):Connect(refreshStation)
	SharedState.changed("Earnings"):Connect(refreshStation)
	localPlayer:GetAttributeChangedSignal("BoxCount"):Connect(refreshBox)
	Focus.onChanged(function()
		refreshAlerts()
		refreshBox()
	end)
	refreshStation()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	task.spawn(function()
		while true do
			local hour = ShiftClock.hour()
			gui.Enabled = hour ~= nil
			local time = hour and Clock.format(hour)
			if hour and time ~= timeLabel.Text then
				timeLabel.Text = time
				local length = ShiftConfig.EndHour - ShiftConfig.StartHour
				Create.setMeter(progress, (hour - ShiftConfig.StartHour) / length)
			end
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return HudController
