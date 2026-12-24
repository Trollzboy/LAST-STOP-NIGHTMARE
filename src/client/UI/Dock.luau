--[[
	The column of buttons at the top right: the Handbook, the crew list and calling out. One place for them, one
	size and one look. On a keyboard each also has a key.
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Create = require(script.Parent.Create)
local Theme = require(script.Parent.Theme)

local WIDTH = 84

local Dock = {}
Dock.Width = WIDTH + 2 * Theme.Margin -- the room it takes from the right edge

local column: Frame

--[[
	  Name, Label, Icon, Order
	  Key    the keyboard key that does the same
	  press  what it does
	Hide it with Visible, and show that its panel is open with Create.setKind(tile, "Selected").
]]
function Dock.add(options: {
	Name: string,
	Label: string,
	Icon: string,
	Order: number,
	Key: Enum.KeyCode,
	press: () -> (),
}): TextButton
	local tile = Create.button({
		Name = options.Name,
		LayoutOrder = options.Order,
		Icon = options.Icon,
		Size = UDim2.fromOffset(WIDTH, Theme.ButtonHeight),
		Parent = column,
	})
	local icon = tile:FindFirstChild("Icon") :: Frame
	icon.Position = UDim2.new(0.5, 0, 0, 20)
	local label = Create.label({
		Name = "Label",
		Style = "Small",
		Text = options.Label,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -5),
		Parent = tile,
	})
	local function matchLabel()
		label.TextColor3 = tile.TextColor3
	end
	tile:GetPropertyChangedSignal("TextColor3"):Connect(matchLabel)
	matchLabel()

	local key = Create.keycap({
		Text = UserInputService:GetStringForKeyCode(options.Key),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
		Parent = tile,
	})
	local function refreshKey()
		key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshKey)
	refreshKey()

	tile.Activated:Connect(options.press)
	UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
		if input.KeyCode == options.Key and not isUsed and tile.Visible then
			options.press()
		end
	end)
	return tile
end

function Dock.start()
	local gui = Create.screen("Dock", Theme.Layer.Dock, Enum.ScreenInsets.DeviceSafeInsets)
	column = Create.box({
		Name = "Column",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Theme.Margin, 0, Theme.Margin),
		Size = UDim2.fromOffset(WIDTH, 3 * Theme.ButtonHeight + 2 * Theme.Gap),
		Parent = gui,
	}, { Create.list(Theme.Gap) })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Dock
