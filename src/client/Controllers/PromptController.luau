--[[
	The buttons for things in the world that can be used: a key, a gamepad button or a place to touch, with what
	it does and what it is. Roblox still decides when one shows and whether it was really used.

	They are always in the same place, just under the middle of the view, so they never cover the thing or the hand
	that uses it. A small ring on the thing itself says which one is meant.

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
local Handles = require(Shared.Logic.Handles)
local PromptHints = require(Shared.Logic.PromptHints)
local Trades = require(Shared.Logic.Trades)
local SharedState = require(Shared.SharedState)
local Client = script.Parent.Parent
local Sounds = require(Client.Audio.Sounds)
local Tasks = require(Client.Tasks)
local MarkController = require(script.Parent.MarkController)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = Client.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local WIDTH = 236
local HEIGHT, TOUCH_HEIGHT = 50, Theme.ButtonHeight
local KEY = 34
local UNDER = 44 -- units from the middle of the screen down to the first one
local ASIDE = 100 -- and to the right on a phone, where a thumb reaches it
local OVER_WORK = 272 -- units from the bottom: above the buttons of the register
local RING = 16
local GLOW_SECONDS = 0.5 -- the outline keeps its colour this long after a press
local ADVICE_SECONDS = 1.4 -- how long "Keep holding" stays
local ALMOST = 0.05 -- of a second: letting go this early still counts for Roblox

local PromptController = {}

-- Those on the screen now.
local shown: { [ProximityPrompt]: { refresh: () -> (), close: () -> (), frame: Frame, height: number } } = {}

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
		tray = localPlayer:GetAttribute("Tray"),
		wants = part and part:GetAttribute("Wants"),
		key = localPlayer:GetAttribute("Key"),
		hasLinen = localPlayer:GetAttribute("Linen") == true,
		room = part and part:GetAttribute("Room"),
		roomState = part and part:GetAttribute("State"),
		part = localPlayer:GetAttribute("Part"),
		lies = part and part:GetAttribute("Part"),
		cups = part and part:GetAttribute("Cups"),
		isBrewing = part and part:GetAttribute("Brewing") == true,
	})
end

-- In their own job a player's hands are quicker. How long a button is held is up to the player's device.
local function setPace(prompt: ProximityPrompt)
	local seconds = prompt:GetAttribute("HoldSeconds")
	if seconds then
		local trade = Players.LocalPlayer:GetAttribute("Trade")
		prompt.HoldDuration = seconds * Trades.holdShare(trade, prompt:GetAttribute("Kind"))
	end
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
		return Icons.new("Touch", KEY, Theme.Accent, place)
	end
	return Create.keycap({
		FontFace = Theme.Display,
		Text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode),
		TextSize = 22,
		AnchorPoint = place.AnchorPoint,
		Position = place.Position,
		Size = UDim2.fromOffset(KEY, KEY),
	})
end

-- One under the other. The second one of the same thing (UIOffset) comes last.
local function arrange()
	local list = {}
	for prompt, item in shown do
		table.insert(list, { prompt = prompt, item = item })
	end
	table.sort(list, function(a, b)
		if a.prompt.UIOffset.Y ~= b.prompt.UIOffset.Y then
			return a.prompt.UIOffset.Y < b.prompt.UIOffset.Y
		end
		return a.prompt.KeyboardKeyCode.Value < b.prompt.KeyboardKeyCode.Value
	end)
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local x = if isTouch and Responsive.isCompact() then ASIDE else 0
	local y = UNDER
	for _, entry in list do
		local item = entry.item
		if Focus.has("Register") then
			item.frame.AnchorPoint = Vector2.new(0.5, 1)
			item.frame.Position = UDim2.new(0.5, 0, 1, -OVER_WORK + UNDER - y)
		else
			item.frame.AnchorPoint = Vector2.new(0.5, 0)
			item.frame.Position = UDim2.new(0.5, x, 0.5, y)
		end
		if item.frame.Visible then
			y += item.height + 6
		end
	end
end

-- A small ring where the hand will go.
local function createRing(part: BasePart): BillboardGui
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local at = if root and part:IsA("BasePart")
		then Handles.of(part, root.Position) - part.Position
		else Vector3.zero
	local board = Create.board({
		Name = "PromptRing",
		Adornee = part,
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(RING + 4, RING + 4),
		StudsOffsetWorldSpace = at,
		Parent = part,
	})
	Create.instance("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(RING / 2 + 2, RING / 2 + 2),
		Size = UDim2.fromOffset(RING, RING),
		Parent = board,
	}, {
		Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create.stroke(Theme.Accent, 0.1, 2),
	})
	return board
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, parent: Instance)
	local part = prompt.Parent
	if not part or not part:IsA("BasePart") then
		return -- it went in the same moment
	end
	local isTouch = inputType == Enum.ProximityPromptInputType.Touch
	local height = if isTouch then TOUCH_HEIGHT else HEIGHT
	local board = Create.box({
		Name = "Prompt",
		Active = isTouch,
		Size = UDim2.fromOffset(WIDTH, height),
		Parent = parent,
	})
	local ring = createRing(part)
	local panel = Create.panel({
		Name = "Panel",
		Free = true,
		Active = false, -- the button on top takes the taps
		BackgroundTransparency = Create.hudTransparency(),
		Size = UDim2.fromScale(1, 1),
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
			Position = UDim2.fromOffset(KEY + 21, y),
			Size = UDim2.new(1, -KEY - 29, 0, 22),
			Parent = panel,
		})
	end
	local middle = height / 2 - 3 -- of the two lines
	local object, action = label("Object", "Small", middle - 20), label("Action", "Heading", middle - 1)
	action.TextSize = 20
	-- Fills while the button is held.
	local hold = Create.meter({
		Name = "Hold",
		Position = UDim2.new(0, 11, 1, -6),
		Size = UDim2.new(1, -22, 0, 3),
		Parent = panel,
	})
	hold.BackgroundColor3 = Theme.RaisedHover -- empty, it still tells that this one is held
	local fill = hold:FindFirstChild("Fill") :: Frame

	local hint: PromptHints.Hint? = nil
	local heldSince: number? = nil
	local advice: number? = nil -- since when it says "Keep holding"
	local function refresh()
		setPace(prompt)
		hint = hintFor(prompt)
		local isBlocked = hint ~= nil and hint.isBlocked == true
		local isAdvising = advice ~= nil and not isBlocked
		object.Text = hint and hint.object or prompt.ObjectText
		action.Text = if isAdvising then "Keep holding" else hint and hint.action or prompt.ActionText
		action.TextColor3 = if isBlocked then Theme.Muted else Theme.Text
		-- With only one text, it goes in the middle.
		action.Position = UDim2.fromOffset(KEY + 21, if object.Text == "" then middle - 10 else middle - 1)
		dimKey(key, isBlocked)
		hold.Visible = prompt.HoldDuration > 0 and not isBlocked
		-- Whoever works the register does not need to be told how to begin.
		local isThere = prompt:GetAttribute("Kind") == "Register" and Focus.has("Register")
		-- Roblox takes all of them away while they are switched off, but not in the same moment.
		board.Visible = not isThere and not ViewPoint.isElsewhere()
		ring.Enabled = board.Visible and not isBlocked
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
		prompt:GetAttributeChangedSignal("HoldSeconds"):Connect(refresh),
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
	for _, name in { "Stock", "Wants", "Brewing", "Cups", "State" } do -- of whatever it is on
		table.insert(connections, part:GetAttributeChangedSignal(name):Connect(refresh))
	end

	local isHeld = false -- with a finger or the mouse on the prompt itself
	if isTouch or prompt.ClickablePrompt then
		local button = Create.instance("TextButton", {
			Name = "Press",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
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
		ring:Destroy()
		arrange()
	end
	if shown[prompt] then
		shown[prompt].close() -- the same one with another key or a finger
	end
	shown[prompt] = { refresh = refresh, close = close, frame = board, height = height }
	arrange()
	table.insert(connections, prompt.PromptHidden:Connect(close))
	table.insert(connections, prompt.Destroying:Connect(close))
end

function PromptController.start()
	local gui = Create.screen("Prompts", Theme.Layer.Prompts, Enum.ScreenInsets.None)
	Responsive.track(Create.instance("UIScale", { Parent = gui }))
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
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
		arrange()
	end
	Responsive.onResize(arrange)
	for _, name in { "BoxCount", "Tray", "Linen", "Key", "Part", "Trade" } do
		Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(refreshAll)
	end
	SharedState.changed("Upgrades"):Connect(refreshAll)
	Tasks.onChanged(refreshAll) -- also when somebody starts or leaves the register
	Focus.onChanged(refreshAll)
end

return PromptController
