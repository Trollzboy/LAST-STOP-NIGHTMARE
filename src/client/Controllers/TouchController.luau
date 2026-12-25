--[[
	Three round buttons around Roblox's jump button, for playing with fingers: run, crouch and flashlight. A finger
	cannot hold a button and turn the view, so each switches something on and off.
	They make way for whatever else needs the bottom of the screen.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Modal = require(UI.Modal)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local FlashlightController = require(script.Parent.FlashlightController)
local MoveController = require(script.Parent.MoveController)

--[[
	Roblox's jump button, in pixels, as its TouchJump script places it: large unless the short side of the screen is
	500 or less. Size, and where its left and upper edge are from the right and the bottom.
]]
local SMALL_SCREEN = 500
local SMALL, LARGE = { size = 70, right = 95, bottom = 90 }, { size = 120, right = 170, bottom = 210 }
local GAP = 12 -- pixels between the buttons
local SIZE = Theme.ButtonHeight + 2

local TouchController = {}

local function round(name: string, icon: string, parent: Instance): TextButton
	local button = Create.button({
		Name = name,
		Icon = icon,
		BackgroundTransparency = 0.3 * GuiService.PreferredTransparency,
		Size = UDim2.fromOffset(SIZE, SIZE),
		Parent = parent,
	});
	(button:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	return button
end

function TouchController.start()
	local gui = Create.screen("Touch", Theme.Layer.Hud, Enum.ScreenInsets.DeviceSafeInsets)
	local run, crouch = round("Run", "Run", gui), round("Crouch", "Crouch", gui)
	local light = round("Light", "Light", gui)
	run.Activated:Connect(MoveController.switchSprint)
	crouch.Activated:Connect(MoveController.switchCrouch)
	light.Activated:Connect(FlashlightController.switch)

	local function place()
		local screen, scale = Responsive.viewport(), Responsive.scale()
		local jump = if math.min(screen.X, screen.Y) <= SMALL_SCREEN then SMALL else LARGE
		local half, size = jump.size / 2, SIZE * scale
		-- From the middle of the jump button: to the left, above, and between those two.
		local reach = half + GAP + size / 2
		local function at(button: TextButton, x: number, y: number)
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Position =
				UDim2.new(1, (half - jump.right + x) / scale, 1, (half - jump.bottom + y) / scale)
		end
		at(run, -reach, half - size / 2)
		at(light, -(half + 2 + size / 2), -(half + 2 + size / 2)) -- corner to corner
		at(crouch, half - size / 2, -reach)
	end
	local function refresh()
		local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			and GuiService.TouchControlsEnabled
		local isTaken = Modal.isAnyOpen()
		for _, name in { "Menu", "Register", "Cameras", "Hiding", "CallOuts", "Title" } do
			isTaken = isTaken or Focus.has(name)
		end
		gui.Enabled = isTouch
			and not isTaken
			and SharedState.get("State") == "Shift"
			and Players.LocalPlayer:GetAttribute("Downed") == nil
		local pace = MoveController.pace()
		Create.setKind(run, if pace == "Sprint" then "Selected" else "Secondary")
		Create.setKind(crouch, if pace == "Crouch" then "Selected" else "Secondary")
		Create.setKind(light, if FlashlightController.isOn() then "Selected" else "Secondary")
		-- With a box or a tray in the hands nobody runs.
		run.Interactable = Players.LocalPlayer:GetAttribute("BoxCount") == nil
			and Players.LocalPlayer:GetAttribute("Tray") == nil
		Icons.set(run:FindFirstChild("Icon") :: Frame, "Run", run.TextColor3)
	end
	Responsive.onResize(place, gui)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	GuiService:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(refresh)
	SharedState.changed("State"):Connect(refresh)
	Modal.onChanged(refresh)
	Focus.onChanged(refresh)
	MoveController.onChanged(refresh)
	FlashlightController.onChanged(refresh)
	for _, name in { "Downed", "BoxCount", "Tray" } do
		Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return TouchController
