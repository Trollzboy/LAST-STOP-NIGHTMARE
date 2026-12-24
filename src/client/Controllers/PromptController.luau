--[[
	The buttons at things in the world that can be used: a key, a gamepad button or a place to touch, with what
	it does and what it is. Roblox still decides when one shows and whether it was really used.

	The style is chosen here and not on the server, so if this script ever fails, players get Roblox's own
	buttons and can still play.

	A prompt answers at once: it lights up while it is pressed and when it was used, says "Keep holding" when it is
	let go too early, and says beforehand when something is missing (Logic/PromptHints).
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local StationConfig = require(Shared.Config.StationConfig)
local PromptHints = require(Shared.Logic.PromptHints)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Tasks = require(Client.Tasks)
local MarkController = require(script.Parent.MarkController)
local UI = Client.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local WIDTH, HEIGHT = 250, 64
local KEY = 42
local GLOW_SECONDS = 0.5 -- the outline keeps its colour this long after a press
local ADVICE_SECONDS = 1.4 -- how long "Keep holding" stays
local ALMOST = 0.05 -- of a second: letting go this early still counts for Roblox

local PromptController = {}

-- Those on the screen now.
local shown: { [ProximityPrompt]: { refresh: () -> (), close: () -> () } } = {}

local function hintFor(prompt: ProximityPrompt): PromptHints.Hint?
	local localPlayer = Players.LocalPlayer
	local part = prompt.Parent
	local cashier = Tasks.workerAt("Register", localPlayer)
	return PromptHints.of(prompt:GetAttribute("Kind"), {
		box = localPlayer:GetAttribute("BoxCount"),
		capacity = Tasks.boxCapacity(),
		stock = part and part:GetAttribute("Stock") or 0,
		shelfCapacity = StationConfig.ShelfCapacity,
		cashier = cashier and shortName(cashier.DisplayName),
	})
end

-- Dimmed when pressing it would not do anything yet.
local function dimKey(key: GuiObject, isDim: boolean)
	if key:IsA("ImageLabel") then
		key.ImageTransparency = if isDim then 0.6 else 0
	elseif key:IsA("TextLabel") then
		key.BackgroundColor3 = if isDim then Theme.Muted else Theme.Text
	else
		Icons.set(key :: Frame, "Touch", if isDim then Theme.Muted else Theme.Accent)
	end
end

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
	local outline = panel:FindFirstChildOfClass("UIStroke") :: UIStroke
	local thin = outline.Thickness
	local key = createKey(prompt, inputType)
	key.Parent = panel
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
		Parent = panel,
	})
	hold.BackgroundColor3 = Theme.RaisedHover -- empty, it still tells that this one is held
	local fill = hold:FindFirstChild("Fill") :: Frame

	local hint: PromptHints.Hint? = nil
	local heldSince: number? = nil
	local advice: number? = nil -- since when it says "Keep holding"
	local function refresh()
		hint = hintFor(prompt)
		local isBlocked = hint ~= nil and hint.isBlocked == true
		local isAdvising = advice ~= nil and not isBlocked
		object.Text = hint and hint.object or prompt.ObjectText
		action.Text = if isAdvising then "Keep holding" else hint and hint.action or prompt.ActionText
		action.TextColor3 = if isBlocked then Theme.Muted else Theme.Text
		-- With only one text, it goes in the middle.
		action.Position = UDim2.fromOffset(KEY + 23, if object.Text == "" then 17 else 27)
		dimKey(key, isBlocked)
		hold.Visible = prompt.HoldDuration > 0 and not isBlocked
		-- Whoever works the register does not need to be told how to begin.
		board.Enabled = not (prompt:GetAttribute("Kind") == "Register" and Focus.has("Register"))
	end
	refresh()

	-- The outline takes a colour, and gives it back slowly.
	local function glow(color: Color3)
		outline.Color, outline.Transparency, outline.Thickness = color, 0, 2.5
		Motion.to(outline, GLOW_SECONDS, {
			Color = Theme.Line,
			Transparency = Theme.LineTransparency,
			Thickness = thin,
		})
	end
	local function light(isOn: boolean)
		Motion.to(panel, Theme.Quick, {
			BackgroundColor3 = if isOn then Theme.RaisedHover else Theme.Panel,
		})
	end
	-- Something is missing: say so now, and show where it is. The server's message follows.
	local function refuse()
		glow(Theme.Bad)
		Sounds.play("No")
		if hint and hint.needs then
			MarkController.point(hint.needs)
		end
	end
	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh),
		prompt.PromptButtonHoldBegan:Connect(function()
			heldSince = os.clock()
			advice = nil
			refresh()
			if hint and hint.isBlocked then
				refuse()
				return
			end
			light(true)
			-- Not an animation but how long is left, so it also moves for players who ask for less motion.
			Create.setMeter(hold, 0)
			TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.fromScale(1, 1) })
				:Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			light(false)
			Motion.to(fill, Theme.Quick, { Size = UDim2.fromScale(0, 1) })
			if heldSince and os.clock() - heldSince < prompt.HoldDuration - ALMOST then
				local now = os.clock()
				advice = now
				refresh()
				task.delay(ADVICE_SECONDS, function()
					if advice == now then
						advice = nil
						if shown[prompt] and shown[prompt].refresh == refresh then
							refresh()
						end
					end
				end)
			end
			heldSince = nil
		end),
		prompt.Triggered:Connect(function(player: Player)
			if player ~= Players.LocalPlayer then
				return
			end
			heldSince = nil
			if hint and hint.isBlocked then
				if prompt.HoldDuration == 0 then
					refuse()
				end
			else
				glow(Theme.Accent)
			end
		end),
	}
	if prompt.Parent and prompt.Parent:GetAttribute("Stock") then
		table.insert(connections, prompt.Parent:GetAttributeChangedSignal("Stock"):Connect(refresh))
	end

	local isHeld = false -- with a finger or the mouse on the prompt itself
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
		if not shown[prompt] or shown[prompt].refresh ~= refresh then
			return
		end
		shown[prompt] = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		if isHeld then -- the finger can no longer be lifted from it, so let go now
			isHeld = false
			prompt:InputHoldEnd()
		end
		board:Destroy()
	end
	if shown[prompt] then
		shown[prompt].close() -- the same one with another key or a finger
	end
	shown[prompt] = { refresh = refresh, close = close }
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

	local function refreshAll()
		for _, prompt in shown do
			prompt.refresh()
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("BoxCount"):Connect(refreshAll)
	SharedState.changed("Upgrades"):Connect(refreshAll)
	Tasks.onChanged(refreshAll) -- also when somebody starts or leaves the register
	Focus.onChanged(refreshAll)
end

return PromptController
