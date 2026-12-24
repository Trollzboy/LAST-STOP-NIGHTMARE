--[[
	What a player needs to see all through a shift: the time, the station's reputation and what it earned, in one
	bar next to Roblox's own buttons. Under it, what is wrong right now. At the bottom, what you are carrying.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local UPDATE_SECONDS = 0.25
local LOW_REPUTATION = 25
local WIDTH, HEIGHT, SIDE = 430, 68, 122
local CHANGE_SECONDS = 0.9 -- an amount that changed keeps its colour this long
local DANGERS = {
	Watching = { text = "Someone is standing outside", icon = "Eye", color = Theme.Accent },
	Hunting = { text = "It is looking for you. Hide", icon = "Warning", color = Theme.Bad },
	Chasing = { text = "It is chasing someone", icon = "Warning", color = Theme.Bad },
}
local NO_POWER = { text = "No power. Reset the generator", icon = "Bolt", color = Theme.Bad }

local HudController = {}

-- An amount with what it is below it, at the left or right end of the bar.
local function amount(parent: Frame, name: string, caption: string, iconName: string, isRight: boolean)
	local side = if isRight then 1 else 0
	local align = if isRight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local cell = Create.box({
		Name = name,
		AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.new(side, if isRight then -Theme.Pad else Theme.Pad, 0, 0),
		Size = UDim2.fromOffset(SIDE, HEIGHT),
		Parent = parent,
	})
	local value = Create.label({
		Name = "Value",
		Style = "Number",
		TextSize = 24,
		TextXAlignment = align,
		Position = UDim2.fromOffset(0, 5),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = cell,
	})
	Icons.new(iconName, 16, Theme.Muted, {
		AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.new(side, 0, 0, 37),
	}).Parent =
		cell
	local label = Create.label({
		Name = "Caption",
		Style = "Small",
		Text = caption,
		TextXAlignment = align,
		Position = UDim2.fromOffset(if isRight then 0 else 21, 34),
		Size = UDim2.new(1, -21, 0, 21),
		Parent = cell,
	})
	return value, label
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
		Parent = gui,
	})
	local reputationLabel, reputationCaption = amount(bar, "Reputation", "Reputation", "Medal", false)
	local moneyLabel = amount(bar, "Money", "Earned", "Cash", true)
	local timeLabel = Create.label({
		Name = "Time",
		Style = "Number",
		TextSize = 30,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(SIDE, 3),
		Size = UDim2.new(1, -2 * SIDE, 0, 34),
		Parent = bar,
	})
	local shiftLabel = Create.label({
		Name = "Shift",
		Style = "Small",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(SIDE, 34),
		Size = UDim2.new(1, -2 * SIDE, 0, 21),
		Parent = bar,
	})
	local progress = Create.meter({
		Name = "Progress",
		Position = UDim2.new(0, Theme.Pad, 1, -9),
		Size = UDim2.new(1, -2 * Theme.Pad, 0, 4),
		Parent = bar,
	})
	local alert = Create.banner({
		Name = "Alert",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Visible = false,
		Parent = gui,
	})
	local box = Create.banner({
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin),
		Visible = false,
		Parent = gui,
	})

	local function refreshAlert()
		local news = DANGERS[SharedState.get("Danger")]
			or if not SharedState.get("Power") then NO_POWER else nil
		-- Someone who is being chased has bigger news in the same place.
		alert.Visible = news ~= nil and not Focus.has("Danger")
		if news then
			Create.setBanner(alert, news.text, news.icon, news.color)
		end
	end
	local localPlayer = Players.LocalPlayer
	local function refreshBox()
		local count = localPlayer:GetAttribute("BoxCount")
		local isTaken = Focus.has("Register") or Focus.has("Cameras") or Focus.has("Hiding")
		box.Visible = count ~= nil and not isTaken -- their buttons are in the same place
		Create.setBanner(box, `Carrying {count or 0} items for the shelves`, "Box", Theme.Text)
	end

	-- An amount shows its change in colour for a moment.
	local function change(label: TextLabel, before: number, after: number, normal: Color3)
		label.TextColor3 = normal
		if after ~= before then
			label.TextColor3 = if after > before then Theme.Good else Theme.Bad
			Motion.to(label, CHANGE_SECONDS, { TextColor3 = normal })
		end
	end
	local reputation, earnings = 0, 0
	local function refreshStation()
		local now, earned = SharedState.get("Reputation") or 0, SharedState.get("Earnings") or 0
		local isLow = now <= LOW_REPUTATION
		reputationLabel.Text = tostring(now)
		reputationCaption.Text = if isLow then "Too low" else "Reputation"
		change(reputationLabel, reputation, now, if isLow then Theme.Bad else Theme.Text)
		moneyLabel.Text = Money.format(earned)
		change(moneyLabel, earnings, earned, Theme.Text)
		reputation, earnings = now, earned
	end

	SharedState.changed("Danger"):Connect(refreshAlert)
	SharedState.changed("Power"):Connect(refreshAlert)
	SharedState.changed("Reputation"):Connect(refreshStation)
	SharedState.changed("Earnings"):Connect(refreshStation)
	localPlayer:GetAttributeChangedSignal("BoxCount"):Connect(refreshBox)
	Focus.onChanged(function()
		refreshAlert()
		refreshBox()
	end)
	refreshAlert()
	refreshBox()
	refreshStation()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	task.spawn(function()
		while true do
			local hour = ShiftClock.hour()
			gui.Enabled = hour ~= nil
			if hour then
				timeLabel.Text = Clock.format(hour)
				local number, ends = SharedState.get("Night"), `ends {Clock.format(ShiftConfig.EndHour)}`
				shiftLabel.Text = if number <= StoryConfig.LastNight
					then `Night {number}, {ends}`
					else `Night shift {ends}`
				local length = ShiftConfig.EndHour - ShiftConfig.StartHour
				Create.setMeter(progress, (hour - ShiftConfig.StartHour) / length)
			end
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return HudController
