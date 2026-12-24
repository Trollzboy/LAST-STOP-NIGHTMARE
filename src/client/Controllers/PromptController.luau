--[[
	The buttons at things in the world that can be used: a key, a gamepad button or a place to touch, with what
	it does and what it is. Roblox still decides when one shows and whether it was really used.

	The style is chosen here and not on the server, so if this script ever fails, players get Roblox's own
	buttons and can still play.
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local WIDTH, HEIGHT = 250, 64
local KEY = 42

local PromptController = {}

-- Shows what to press: the picture of a gamepad button, a finger, or a key.
local function createKey(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): GuiObject
	local place = { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) }
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return Create.instance("ImageLabel", {
			Name = "Key",
			AnchorPoint = place.AnchorPoint,
			BackgroundTransparency = 1,
			Image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode),
			Position = place.Position,
			Size = UDim2.fromOffset(KEY, KEY),
		})
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return Icons.new("Touch", KEY - 4, Theme.Accent, place)
	end
	return Create.keycap({
		FontFace = Theme.Display,
		Text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode),
		TextSize = 26,
		AnchorPoint = place.AnchorPoint,
		Position = place.Position,
		Size = UDim2.fromOffset(KEY, KEY),
	})
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, parent: Instance)
	local board = Create.board({
		Name = "Prompt",
		Active = true,
		Adornee = prompt.Parent,
		AlwaysOnTop = true,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		-- The second prompt of the same thing sits above the first.
		SizeOffset = Vector2.new(prompt.UIOffset.X / WIDTH, prompt.UIOffset.Y / HEIGHT),
		Parent = parent,
	})
	local panel = Create.panel({
		Name = "Panel",
		Free = true,
		Active = false, -- the button on top takes the taps
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.fromOffset(WIDTH - 4, HEIGHT - 4),
		Parent = board,
	})
	createKey(prompt, inputType).Parent = panel
	local function label(name: string, style: string, y: number): TextLabel
		return Create.label({
			Name = name,
			Style = style,
			Position = UDim2.fromOffset(KEY + 23, y),
			Size = UDim2.new(1, -KEY - 33, 0, 25),
			Parent = panel,
		})
	end
	local object, action = label("Object", "Small", 7), label("Action", "Heading", 27)
	action.TextSize = 21
	-- Fills while the button is held.
	local hold = Create.meter({
		Name = "Hold",
		Position = UDim2.new(0, 11, 1, -7),
		Size = UDim2.new(1, -22, 0, 4),
		Visible = prompt.HoldDuration > 0,
		Parent = panel,
	})
	hold.BackgroundColor3 = Theme.RaisedHover -- empty, it still tells that this one is held
	local fill = hold:FindFirstChild("Fill") :: Frame

	local function refresh()
		object.Text, action.Text = prompt.ObjectText, prompt.ActionText
		-- With only one text, it goes in the middle.
		action.Position = UDim2.fromOffset(KEY + 23, if prompt.ObjectText == "" then 17 else 27)
	end
	refresh()
	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh),
		prompt.PromptButtonHoldBegan:Connect(function()
			-- Not an animation but how long is left, so it also moves for players who ask for less motion.
			Create.setMeter(hold, 0)
			TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.fromScale(1, 1) })
				:Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			Motion.to(fill, Theme.Quick, { Size = UDim2.fromScale(0, 1) })
		end),
	}

	if inputType == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		local button = Create.instance("TextButton", {
			Name = "Press",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(WIDTH, HEIGHT),
			Text = "",
			ZIndex = 2,
			Parent = board,
		})
		local isHeld = false
		button.InputBegan:Connect(function(input: InputObject)
			local isPress = input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			if isPress and input.UserInputState ~= Enum.UserInputState.Change then
				isHeld = true
				prompt:InputHoldBegin()
			end
		end)
		button.InputEnded:Connect(function(input: InputObject)
			local isPress = input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			if isPress and isHeld then
				isHeld = false
				prompt:InputHoldEnd()
			end
		end)
	end

	local function close()
		for _, connection in connections do
			connection:Disconnect()
		end
		board:Destroy()
	end
	table.insert(connections, prompt.PromptHidden:Connect(close))
	table.insert(connections, prompt.Destroying:Connect(close))
end

function PromptController.start()
	local gui = Create.instance("ScreenGui", { -- only holds the prompts
		Name = "Prompts",
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local function restyle(item: Instance)
		if item:IsA("ProximityPrompt") then
			item.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			show(prompt, inputType, gui)
		end
	end)
	workspace.DescendantAdded:Connect(restyle)
	for _, item in workspace:GetDescendants() do
		restyle(item)
	end
end

return PromptController
