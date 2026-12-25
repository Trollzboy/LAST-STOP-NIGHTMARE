--[[
	Which keys run, crouch and switch the flashlight on: in the lower corner at the beginning of the first night
	somebody works. Each goes when they have done it once, and all of them after a while. The Handbook has them too.
	On a touch screen there are buttons instead (TouchController).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local FlashlightController = require(script.Parent.FlashlightController)
local MoveController = require(script.Parent.MoveController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Cursor = require(UI.Cursor)
local Focus = require(UI.Focus)
local Theme = require(UI.Theme)

local SECONDS = 75 -- of work, then they are taken away for good
local WIDTH, HEIGHT = 150, 28
local ABOVE = 34 -- what the mouse does is below. See UI/Dock
local HINTS = {
	{ Name = "Run", Text = "Run", Keyboard = "Shift", Gamepad = "L3" },
	{ Name = "Crouch", Text = "Crouch", Keyboard = "Ctrl", Gamepad = "B" },
	{ Name = "Light", Text = "Flashlight", Keyboard = "F", Gamepad = "Up" },
}
local KEY_WIDTHS = { Shift = 46, Ctrl = 40 }

local KeyHintsController = {}

function KeyHintsController.start()
	local gui = Create.screen("KeyHints", Theme.Layer.Hud, Enum.ScreenInsets.DeviceSafeInsets)
	local column = Create.box({
		Name = "Column",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -Theme.Margin, 1, -Theme.Margin - ABOVE),
		Size = UDim2.fromOffset(WIDTH, #HINTS * HEIGHT + (#HINTS - 1) * 4),
		Parent = gui,
	})
	local list = Create.list(4)
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Parent = column
	local rows: { [string]: Frame } = {}
	for i, hint in HINTS do
		local row = Create.box({
			Name = hint.Name,
			LayoutOrder = i,
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Create.hudTransparency(),
			Size = UDim2.new(1, 0, 0, HEIGHT),
			Parent = column,
		})
		Create.corner(Theme.CornerSmall).Parent = row
		Create.label({
			Name = "Text",
			Style = "Small",
			Text = hint.Text,
			TextColor3 = Theme.Text,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -64, 1, 0),
			Parent = row,
		})
		Create.keycap({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -4, 0.5, 0),
			Parent = row,
		})
		rows[hint.Name] = row
	end

	local known, isOver = {} :: { [string]: boolean }, false
	local timer: thread? = nil
	local function refresh()
		local input = UserInputService.PreferredInput
		local isWorking = SharedState.get("State") == "Shift"
			and Players.LocalPlayer:GetAttribute("Downed") == nil
			and not Focus.has("Title")
			and not Cursor.isFree()
		gui.Enabled = isWorking and not isOver and input ~= Enum.PreferredInput.Touch
		for _, hint in HINTS do
			local row = rows[hint.Name]
			row.Visible = not known[hint.Name]
			local key = if input == Enum.PreferredInput.Gamepad then hint.Gamepad else hint.Keyboard
			local cap = row:FindFirstChild("Key") :: TextLabel
			cap.Text = key
			cap.Size = UDim2.fromOffset(KEY_WIDTHS[key] or 26, 22)
		end
		if gui.Enabled and not timer then
			timer = task.delay(SECONDS, function()
				isOver = true
				refresh()
			end)
		end
	end
	local function learn(name: string)
		if not known[name] then
			known[name] = true
			refresh()
		end
	end
	MoveController.onChanged(function()
		local pace = MoveController.pace()
		if pace == "Sprint" then
			learn("Run")
		elseif pace == "Crouch" then
			learn("Crouch")
		end
	end)
	FlashlightController.onChanged(function()
		if FlashlightController.isOn() then
			learn("Light")
		end
	end)
	Cursor.onChanged(refresh)
	Focus.onChanged(refresh)
	SharedState.changed("State"):Connect(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	Players.LocalPlayer:GetAttributeChangedSignal("Downed"):Connect(refresh)
	refresh()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return KeyHintsController
