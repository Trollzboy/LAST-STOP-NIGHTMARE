--[[
	The security cameras. Watching one moves this player's own camera to it.
	Tapping a customer on the picture marks them for the whole crew.
	The server says which customers look wrong on camera, only while watching; they are painted black here.
	It can also say where this player seems to be standing. That is a copy of their character, only here.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ViewPoint = require(script.Parent.ViewPoint)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local LINES = 24
local PANEL_WIDTH = 560
local TAP_PIXELS = 70 -- how close to a customer a tap must be
local HINT_SECONDS = 2
local HINT = "Tap a customer to mark them for everyone"
local BLACK = Color3.new(0, 0, 0)

local CameraController = {}

local painted: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
local watching: { RBXScriptConnection } = {} -- for what these bodies put on or pick up meanwhile

local function blacken(part: Instance)
	if part:IsA("BasePart") and not painted[part] then
		painted[part] = { color = part.Color, material = part.Material }
		part.Color, part.Material = BLACK, Enum.Material.Neon -- black Neon reflects nothing
	end
end

-- Makes these bodies solid black, and puts back any that no longer are.
local function paint(models: { Model })
	for part, look in painted do
		part.Color, part.Material = look.color, look.material
	end
	table.clear(painted)
	for _, connection in watching do
		connection:Disconnect()
	end
	table.clear(watching)
	for _, model in models do
		for _, part in model:GetDescendants() do
			blacken(part)
		end
		table.insert(watching, model.DescendantAdded:Connect(blacken))
	end
end

local double: Model? = nil
local doubleAt: CFrame? = nil

-- Shows a copy of this player's own character with its feet at `place`, or takes it away.
local function showDouble(place: CFrame?)
	if place == doubleAt then
		return
	end
	doubleAt = place
	if double then
		double:Destroy()
		double = nil
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not place or not humanoid or not root then
		return
	end
	local wasArchivable = character.Archivable
	character.Archivable = true -- characters cannot be copied otherwise
	local copy = character:Clone()
	character.Archivable = wasArchivable
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("ProximityPrompt") or item:IsA("BillboardGui") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		end
	end
	copy.Name = "Double"
	copy:FindFirstChildOfClass("Humanoid").DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	copy:PivotTo(place * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	copy.Parent = workspace
	double = copy
end

-- The customer drawn nearest to this place on the screen.
local function customerAt(x: number, y: number): Model?
	local nearest, best = nil, TAP_PIXELS
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and model:GetAttribute("VisitId") then
			local at, isVisible = workspace.CurrentCamera:WorldToScreenPoint(root.Position)
			local distance = Vector2.new(at.X - x, at.Y - y).Magnitude
			if isVisible and distance <= best then
				nearest, best = model, distance
			end
		end
	end
	return nearest
end

function CameraController.start()
	local switch = Net.remote(Net.Names.CameraSwitch)
	local close = Net.remote(Net.Names.CameraClose)

	-- The look of an old monitor: lines across the picture and brackets in its corners. Still, not moving.
	local screen = Create.screen("CameraScreen", Theme.Layer.World, Enum.ScreenInsets.None)
	screen.Enabled = false
	local tint = Create.instance("Frame", {
		Name = "Tint",
		BackgroundColor3 = Color3.fromRGB(10, 26, 18),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = screen,
	})
	for i = 1, LINES do
		Create.instance("Frame", {
			Name = "Line",
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, (i - 1) / LINES),
			Size = UDim2.fromScale(1, 0.4 / LINES),
			Parent = screen,
		})
	end

	local gui = Create.screen("Cameras", Theme.Layer.Work, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	-- The brackets keep clear of the clock above, the messages at the left and the buttons below.
	local brackets: { { corner: Vector2, frame: Frame } } = {}
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, size in { UDim2.fromOffset(34, 3), UDim2.fromOffset(3, 34) } do
			local frame = Create.instance("Frame", {
				Name = "Bracket",
				AnchorPoint = corner,
				BackgroundColor3 = Theme.Text,
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
				Size = size,
				Parent = gui,
			})
			table.insert(brackets, { corner = corner, frame = frame })
		end
	end
	Responsive.onResize(function()
		-- What is beside them: the messages, and on a large screen the crew list.
		local side = if Responsive.isCompact() then 285 else 410
		local reach = math.clamp(Responsive.room(gui).X / 2 - side, 150, 440)
		for _, bracket in brackets do
			local corner = bracket.corner
			local y = if corner.Y == 0 then 128 else -166
			bracket.frame.Position = UDim2.new(0.5, (corner.X * 2 - 1) * reach, corner.Y, y)
		end
	end, gui)
	local noSignal = Create.label({
		Name = "NoSignal",
		Style = "Number",
		Text = "NO SIGNAL",
		TextSize = 40,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(400, 60),
		Parent = gui,
	})
	local panel = Create.panel({
		Name = "Panel",
		Free = true,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin),
		Size = UDim2.fromOffset(PANEL_WIDTH, 132),
		Parent = gui,
	})
	Icons.new("Camera", 26, Theme.Accent, { Position = UDim2.fromOffset(18, 14) }).Parent = panel
	local title = Create.label({
		Name = "Title",
		Style = "Number",
		TextColor3 = Theme.Accent,
		TextSize = 24,
		Position = UDim2.fromOffset(56, 11),
		Size = UDim2.new(1, -56 - 150, 0, 32),
		Parent = panel,
	})
	Create.label({
		Name = "Place",
		Style = "Small",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Theme.Pad, 0, 16),
		Size = UDim2.fromOffset(130, 21),
		Text = "Security cameras",
		Parent = panel,
	})
	local row = Create.box({
		Name = "Buttons",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, Theme.Pad, 1, -Theme.Pad),
		Size = UDim2.new(1, -2 * Theme.Pad, 0, Theme.ButtonHeight),
		Parent = panel,
	})
	local function step(name: string, x: number, by: number)
		Create.button({
			Name = name,
			Icon = if by < 0 then "Left" else "Right",
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(76, Theme.ButtonHeight),
			Parent = row,
		}).Activated
			:Connect(function()
				switch:FireServer(by)
			end)
	end
	step("Previous", 0, -1)
	step("Next", 84, 1)
	local hint = Create.label({
		Name = "Hint",
		Style = "Small",
		Text = HINT,
		TextWrapped = true,
		Position = UDim2.fromOffset(174, 0),
		Size = UDim2.new(1, -174 - 140, 1, 0),
		Parent = row,
	})
	Create.button({
		Name = "Close",
		Kind = "Quiet",
		Icon = "Exit",
		Text = "Leave",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(130, Theme.ButtonHeight),
		Parent = row,
	}).Activated
		:Connect(function()
			close:FireServer()
		end)

	local view = nil
	local answer: string?, answerColor = nil, Theme.Muted -- to the last tap, for a moment
	local function refreshHint()
		hint.Text = answer
			or if SharedState.get("CamerasDown") then "Leave, then reset the cameras at this desk" else HINT
		hint.TextColor3 = if answer then answerColor else Theme.Muted
	end
	local function draw()
		if view and not gui.Enabled then
			Motion.enter(panel, 0, 24)
		end
		gui.Enabled = view ~= nil
		screen.Enabled = view ~= nil
		Focus.set("Cameras", view ~= nil)
		local hasSignal = not SharedState.get("CamerasDown")
		Sounds.loop(
			"Static",
			if view then (if hasSignal then 0.45 else 1) else 0,
			if hasSignal then 1 else 1.15
		)
		if view then
			title.Text = `CAM {view.camera}  {view.label}`
			noSignal.Visible = not hasSignal
			refreshHint()
			tint.BackgroundTransparency = if hasSignal then 0.86 else 0
		end
		paint(if view and hasSignal then view.wrong else {})
		showDouble(if view and hasSignal then view.double else nil)
		ViewPoint.set(view and view.cframe)
	end
	Net.remote(Net.Names.CameraView).OnClientEvent:Connect(function(newView)
		if newView and (not view or view.camera ~= newView.camera) then
			Sounds.play("CameraCut")
		end
		view = newView
		draw()
	end)
	SharedState.changed("CamerasDown"):Connect(function()
		if view then
			draw()
		end
	end)

	local mark = Net.remote(Net.Names.CameraMark)
	local answers = 0
	local function tap(x: number, y: number)
		if not view or SharedState.get("CamerasDown") then
			return
		end
		local model = customerAt(x, y)
		local isMine = false -- marked by this player already: then the server takes the mark away
		if model then
			local names = model:GetAttribute("MarkedBy") or ""
			isMine = names:find(Players.LocalPlayer.DisplayName, 1, true) ~= nil
			mark:FireServer(model:GetAttribute("VisitId"))
			Sounds.play("Press")
		end
		answer = if not model
			then "Nobody there. Tap on a customer"
			elseif isMine then "Your mark is gone"
			else "Marked for everyone"
		answerColor = if model then Theme.Good else Theme.Accent
		refreshHint()
		answers += 1
		local mine = answers
		task.delay(HINT_SECONDS, function()
			if answers == mine then
				answer = nil
				refreshHint()
			end
		end)
	end
	UserInputService.TouchTap:Connect(function(positions: { Vector2 }, isUsed: boolean)
		if not isUsed then
			tap(positions[1].X, positions[1].Y)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not isUsed then
			tap(input.Position.X, input.Position.Y)
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen.Parent = Players.LocalPlayer.PlayerGui
end

return CameraController
