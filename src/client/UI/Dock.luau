--[[
	The column of buttons at the top right: the Handbook, the crew list, calling out and the options. One
	place for them, one size and one look. On a keyboard each also has a key.

	While a night is worked they are in front of the player's own eyes, so they are small pictures without names, and
	with a keyboard, where the key is what counts, smaller still. Everywhere else they have their names.
	With a keyboard, the lower corner says what the mouse does (UI/Cursor).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Create = require(script.Parent.Create)
local Cursor = require(script.Parent.Cursor)
local Focus = require(script.Parent.Focus)
local Modal = require(script.Parent.Modal)
local Theme = require(script.Parent.Theme)

local WIDTH = 84
local SMALL, SMALLEST = Theme.ButtonHeight, 48 -- at work: for fingers, and with a keyboard

local WORK_GAP = 4

local Dock = {}
Dock.Width = WIDTH + 2 * Theme.Margin -- the room it takes from the right edge
Dock.WorkWidth = SMALL + 2 * Theme.Margin -- the same during a shift

local column: Frame
local tiles: { TextButton } = {}

local function hasKeyboard(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

local function dress(tile: TextButton)
	local isWork = SharedState.get("State") == "Shift"
	local isSmallest = isWork and hasKeyboard()
	local size = if isSmallest then SMALLEST else SMALL
	tile.Size = UDim2.fromOffset(if isWork then size else WIDTH, if isWork then size else Theme.ButtonHeight)
	tile.BackgroundTransparency = if isWork then Create.hudTransparency() else 0
	local icon, label = tile:FindFirstChild("Icon") :: Frame, tile:FindFirstChild("Label") :: TextLabel
	local key = tile:FindFirstChild("Key") :: TextLabel
	label.Visible = not isWork
	icon.Position = if isSmallest
		then UDim2.new(0.5, -5, 0.5, 5)
		elseif isWork then UDim2.fromScale(0.5, 0.5)
		else UDim2.new(0.5, 0, 0, 20)
	key.Visible = hasKeyboard()
	key.Position = UDim2.new(1, if isSmallest then -2 else -4, 0, if isSmallest then 2 else 4)
end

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

	Create.keycap({
		Text = UserInputService:GetStringForKeyCode(options.Key),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
		Parent = tile,
	})
	Create.badge(tile)
	table.insert(tiles, tile)
	dress(tile)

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
	})
	local list = Create.list(Theme.Gap)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Parent = column
	local mouse = Create.label({
		Name = "Mouse",
		Style = "Small",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -Theme.Margin, 1, -Theme.Margin),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Text,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Create.hudTransparency(),
		Parent = gui,
	})
	Create.corner(Theme.CornerSmall).Parent = mouse
	local function refreshMouse()
		mouse.Visible = hasKeyboard() and not Modal.isAnyOpen() and not Focus.has("CallOuts")
		mouse.Text = if not Cursor.isFree()
			then "Tab: mouse"
			elseif Cursor.isAsked() then "Tab: look around"
			else "Right button: look around"
		mouse.Size =
			UDim2.fromOffset(if not Cursor.isFree() then 104 elseif Cursor.isAsked() then 144 else 204, 28)
	end
	Cursor.onChanged(refreshMouse)
	Modal.onChanged(refreshMouse)

	local function refresh()
		for _, tile in tiles do
			dress(tile)
		end
		list.Padding = UDim.new(0, if SharedState.get("State") == "Shift" then WORK_GAP else Theme.Gap)
		refreshMouse()
	end
	SharedState.changed("State"):Connect(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()
	Focus.onChanged(function()
		gui.Enabled = not Focus.has("Menu") -- the title screen has its own
		refreshMouse()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Dock
