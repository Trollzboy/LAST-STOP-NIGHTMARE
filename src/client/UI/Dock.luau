--[[
	The column of buttons at the top right: the Handbook, the crew list, calling out and the options. One
	place for them, one size and one look. On a keyboard each also has a key.
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Create = require(script.Parent.Create)
local Focus = require(script.Parent.Focus)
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
	local tile = Create.tile({
		Name = options.Name,
		Label = options.Label,
		LayoutOrder = options.Order,
		Icon = options.Icon,
		Size = UDim2.fromOffset(WIDTH, Theme.ButtonHeight),
		Parent = column,
	})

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

	Create.badge(tile)

	tile.Activated:Connect(options.press)
	UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
		if input.KeyCode == options.Key and not isUsed and tile.Visible and not Focus.has("Menu") then
			options.press()
		end
	end)
	return tile
end

-- A number at the corner of a tile, for what waits behind it. 0 takes it away.
function Dock.setBadge(tile: TextButton, count: number)
	Create.setBadge(tile:FindFirstChild("Badge") :: TextLabel, count)
end

function Dock.start()
	local gui = Create.screen("Dock", Theme.Layer.Dock, Enum.ScreenInsets.DeviceSafeInsets)
	column = Create.box({
		Name = "Column",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Theme.Margin, 0, Theme.Margin),
		Size = UDim2.fromOffset(WIDTH, 4 * Theme.ButtonHeight + 3 * Theme.Gap),
		Parent = gui,
	}, { Create.list(Theme.Gap) })
	Focus.onChanged(function()
		gui.Enabled = not Focus.has("Menu") -- the title screen has its own
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Dock
