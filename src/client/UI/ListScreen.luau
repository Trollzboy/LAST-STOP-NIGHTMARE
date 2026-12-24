-- A window with a line about the whole list and a scrolling list, opened from the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Create = require(script.Parent.Create)
local Modal = require(script.Parent.Modal)
local Theme = require(script.Parent.Theme)

local DETAIL = 26
local ROW = 72

local ListScreen = {}

export type ListScreen = { modal: any, detail: TextLabel, list: ScrollingFrame, open: () -> () }

function ListScreen.new(name: string, title: string, height: number): ListScreen
	local modal = Modal.new({ Name = name, Title = title, Width = 680, Height = height })
	local detail = Create.label({
		Name = "Detail",
		TextColor3 = Theme.Muted,
		Parent = modal.body,
	})
	local list = Create.scroll({
		Name = "List",
		Position = UDim2.fromOffset(0, DETAIL + 4),
		Size = UDim2.new(1, 0, 1, -DETAIL - 4),
		Parent = modal.body,
	})
	SharedState.changed("State"):Connect(function()
		if SharedState.get("State") == "Shift" then
			modal:close()
		end
	end)
	return {
		modal = modal,
		detail = detail,
		list = list,
		open = function()
			modal:open()
		end,
	}
end

-- One entry: a heading and a line below it. `room` is the width to leave free on the right.
function ListScreen.row(list: ScrollingFrame, name: string, order: number, room: number)
	local row = Create.instance("Frame", {
		Name = name,
		LayoutOrder = order,
		BackgroundColor3 = Theme.Raised,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, ROW),
		Parent = list,
	}, { Create.corner(Theme.CornerSmall) })
	local function text(id: string, y: number, style: string): TextLabel
		return Create.label({
			Name = id,
			Style = style,
			Position = UDim2.fromOffset(14, y),
			Size = UDim2.new(1, -28 - room, 0, 26),
			Parent = row,
		})
	end
	local heading, line = text("Heading", 9, "Strong"), text("Line", 36, "Body")
	heading.FontFace, heading.TextSize = Theme.Display, 22
	line.TextColor3 = Theme.Muted
	return row, heading, line
end

return ListScreen
