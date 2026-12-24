-- Top of the screen during a shift: the clock, reputation, earnings and what you are carrying.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ShiftConfig = require(Shared.Config.ShiftConfig)
local Clock = require(Shared.Logic.Clock)
local Money = require(Shared.Logic.Money)
local Story = require(Shared.Logic.Story)
local SharedState = require(Shared.SharedState)
local ShiftClock = require(script.Parent.ShiftClock)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local UPDATE_SECONDS = 0.25
local LOW_REPUTATION = 25
local DANGERS = {
	Watching = "Someone is standing outside",
	Hunting = "It is looking for you. Hide",
	Chasing = "It is chasing someone",
}

local HudController = {}

function HudController.start()
	local gui, scale = Create.screen("HUD", 1)
	local panel = Create.panel({
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(280, 0),
		Parent = gui,
	})
	local timeLabel = Create.label({
		Name = "Time",
		LayoutOrder = 1,
		FontFace = Theme.FontClock,
		TextSize = 32,
		TextColor3 = Theme.Accent,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = panel,
	})
	local shiftLabel = Create.label({
		Name = "Shift",
		LayoutOrder = 2,
		TextSize = 15,
		TextColor3 = Theme.Muted,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = panel,
	})

	local stationLabel = Create.label({
		Name = "Station",
		LayoutOrder = 3,
		FontFace = Theme.FontBold,
		TextSize = 16,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = panel,
	})
	local boxLabel = Create.label({
		Name = "Box",
		LayoutOrder = 4,
		TextSize = 15,
		TextColor3 = Theme.Accent,
		Size = UDim2.new(1, 0, 0, 18),
		Visible = false,
		Parent = panel,
	})

	local alertLabel = Create.label({
		Name = "Alert",
		LayoutOrder = 2,
		FontFace = Theme.FontBold,
		TextSize = 16,
		TextColor3 = Theme.Bad,
		Size = UDim2.new(1, 0, 0, 20),
		Visible = false,
		Parent = panel,
	})

	local function refreshAlert()
		local text = DANGERS[SharedState.get("Danger")]
			or if not SharedState.get("Power") then "No power. Reset the generator" else nil
		alertLabel.Visible = text ~= nil
		shiftLabel.Visible = text == nil -- makes room, so the register still fits below on phones
		alertLabel.Text = text or ""
	end
	SharedState.changed("Danger"):Connect(refreshAlert)
	SharedState.changed("Power"):Connect(refreshAlert)
	refreshAlert()

	local function refreshStation()
		local reputation = SharedState.get("Reputation") or 0
		stationLabel.Text = `Reputation {reputation}  |  {Money.format(SharedState.get("Earnings") or 0)}`
		stationLabel.TextColor3 = if reputation <= LOW_REPUTATION then Theme.Bad else Theme.Text
	end
	SharedState.changed("Reputation"):Connect(refreshStation)
	SharedState.changed("Earnings"):Connect(refreshStation)
	refreshStation()

	local localPlayer = Players.LocalPlayer
	local function refreshBox()
		local count = localPlayer:GetAttribute("BoxCount")
		boxLabel.Visible = count ~= nil
		boxLabel.Text = `Carrying {count or 0} items for the shelves`
	end
	localPlayer:GetAttributeChangedSignal("BoxCount"):Connect(refreshBox)
	refreshBox()

	Responsive.track(scale)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	task.spawn(function()
		while true do
			local hour = ShiftClock.hour()
			gui.Enabled = hour ~= nil
			if hour then
				timeLabel.Text = Clock.format(hour)
				local night = Story.shortName(SharedState.get("Night"))
				shiftLabel.Text = `{night}  |  Ends {Clock.format(ShiftConfig.EndHour)}`
			end
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return HudController
