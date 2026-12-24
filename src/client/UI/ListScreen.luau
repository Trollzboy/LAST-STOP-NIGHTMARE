-- A panel with a title, a scrolling list and a close button, opened from the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Create = require(script.Parent.Create)
local Responsive = require(script.Parent.Responsive)
local Theme = require(script.Parent.Theme)

local ListScreen = {}

export type ListScreen = { detail: TextLabel, list: ScrollingFrame, open: () -> () }

function ListScreen.new(name: string, title: string): ListScreen
	local gui, scale = Create.screen(name, 6)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 0),
		BackgroundTransparency = 0,
		Parent = gui,
	})
	Create.label({
		Name = "Title",
		LayoutOrder = 1,
		Text = title,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextSize = 22,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = panel,
	})
	local detail = Create.label({ Name = "Detail", LayoutOrder = 2, TextSize = 16, Parent = panel })
	local list = Create.scroll({
		Name = "List",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 290),
		Parent = panel,
	})
	Create.button({
		Name = "Close",
		LayoutOrder = 4,
		Text = "Close",
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			gui.Enabled = false
		end)
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") == "Shift" then
			gui.Enabled = false
		end
	end)
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return {
		detail = detail,
		list = list,
		open = function()
			gui.Enabled = true
		end,
	}
end

-- One entry: a heading and a line below it. `room` is the width to leave free on the right.
function ListScreen.row(list: ScrollingFrame, name: string, order: number, room: number)
	local row = Create.instance("Frame", {
		Name = name,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -14, 0, Theme.ButtonHeight), -- room for the scroll bar
		Parent = list,
	})
	local function text(id: string, y: number, height: number, size: number): TextLabel
		return Create.label({
			Name = id,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, -room, 0, height),
			TextSize = size,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
	end
	local heading = text("Heading", 0, 22, 18)
	heading.FontFace = Theme.FontBold
	local line = text("Line", 22, 38, 15)
	line.TextYAlignment = Enum.TextYAlignment.Top
	return row, heading, line
end

return ListScreen
