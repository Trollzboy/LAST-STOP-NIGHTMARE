-- Small helpers for building UI in code.
local Theme = require(script.Parent.Theme)

local Create = {}

function Create.instance(className: string, properties: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className)
	for name, value in properties do
		if name ~= "Parent" then
			(instance :: any)[name] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end

-- A dark rounded panel that grows to fit its children, stacked top to bottom.
function Create.panel(properties: { [string]: any }): Frame
	local panel = Create.instance("Frame", {
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
	}, {
		Create.instance("UICorner", { CornerRadius = Theme.Corner }),
		Create.instance("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
		}),
		Create.instance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	for name, value in properties do
		(panel :: any)[name] = value
	end
	return panel
end

function Create.label(properties: { [string]: any }): TextLabel
	local label = Create.instance("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Theme.Font,
		TextColor3 = Theme.Text,
		TextSize = 18,
		Size = UDim2.new(1, 0, 0, 22),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	for name, value in properties do
		(label :: any)[name] = value
	end
	return label
end

function Create.button(properties: { [string]: any }): TextButton
	local button = Create.instance("TextButton", {
		BackgroundColor3 = Theme.Button,
		BorderSizePixel = 0,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Text,
		TextSize = 18,
		TextWrapped = true,
	}, { Create.instance("UICorner", { CornerRadius = Theme.Corner }) })
	for name, value in properties do
		(button :: any)[name] = value
	end
	return button
end

-- A line of text floating above a part, seen through walls. `lift` is studs above the part.
function Create.marker(name: string, part: BasePart, color: Color3, lift: number): BillboardGui
	local marker = Create.instance("BillboardGui", {
		Name = name,
		Adornee = part,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(240, 40),
		StudsOffsetWorldSpace = Vector3.new(0, lift, 0),
		Parent = part,
	})
	local label = Create.label({
		Name = "Text",
		FontFace = Theme.FontBold,
		TextColor3 = color,
		TextSize = 16,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		Parent = marker,
	})
	Create.instance("UICorner", { CornerRadius = Theme.Corner, Parent = label })
	return marker
end

-- A list that scrolls when it is longer than its height.
function Create.scroll(properties: { [string]: any }): ScrollingFrame
	local list = Create.instance("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
	}, {
		Create.instance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
	})
	for name, value in properties do
		(list :: any)[name] = value
	end
	return list
end

-- A row that shares its width between `count` buttons.
function Create.row(properties: { [string]: any }, count: number): Frame
	local gap = 8
	local row = Create.instance("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
	}, {
		Create.instance("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellPadding = UDim2.fromOffset(gap, gap),
			-- Offsets are whole numbers, so round down: one pixel too many moves the last button to a new row.
			CellSize = UDim2.new(1 / count, -math.ceil(gap * (count - 1) / count), 1, 0),
		}),
	})
	for name, value in properties do
		(row :: any)[name] = value
	end
	return row
end

-- A ScreenGui whose contents shrink on small screens and grow slightly on large ones.
function Create.screen(name: string, displayOrder: number): (ScreenGui, UIScale)
	local gui = Create.instance("ScreenGui", {
		Name = name,
		DisplayOrder = displayOrder,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local scale = Create.instance("UIScale", { Parent = gui })
	return gui, scale
end

return Create
