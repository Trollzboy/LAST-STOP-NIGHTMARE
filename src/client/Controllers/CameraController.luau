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
local SoundController = require(script.Parent.SoundController)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local LINES = 24
local TAP_PIXELS = 70 -- how close to a customer a tap must be
local BLACK = Color3.new(0, 0, 0)

local CameraController = {}

local painted: { [BasePart]: { color: Color3, material: Enum.Material } } = {}

-- Makes these bodies solid black, and puts back any that no longer are.
local function paint(models: { Model })
	for part, look in painted do
		part.Color, part.Material = look.color, look.material
	end
	table.clear(painted)
	for _, model in models do
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				painted[part] = { color = part.Color, material = part.Material }
				part.Color, part.Material = BLACK, Enum.Material.Neon -- black Neon reflects nothing
			end
		end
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

	-- The look of an old monitor. Still, not moving.
	local screen = Create.screen("CameraScreen", 0)
	screen.IgnoreGuiInset = true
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
	local noSignal = Create.label({
		Name = "NoSignal",
		Text = "NO SIGNAL",
		FontFace = Theme.FontClock,
		TextSize = 40,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(1, 0.2),
		Parent = screen,
	})

	local gui, scale = Create.screen("Cameras", 4)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(440, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontClock,
		TextColor3 = Theme.Accent,
		TextSize = 20,
		Parent = panel,
	})
	Create.label({
		Name = "Hint",
		LayoutOrder = 2,
		Text = "Tap a customer to mark them for everyone",
		TextColor3 = Theme.Muted,
		TextSize = 15,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = panel,
	})
	local row = Create.row({ Name = "Buttons", LayoutOrder = 3, Parent = panel }, 3)
	for i, spec in
		{
			{
				"Previous",
				function()
					switch:FireServer(-1)
				end,
			},
			{
				"Next",
				function()
					switch:FireServer(1)
				end,
			},
			{
				"Close",
				function()
					close:FireServer()
				end,
			},
		}
	do
		Create.button({ Name = spec[1], LayoutOrder = i, Text = spec[1], Parent = row }).Activated
			:Connect(spec[2])
	end

	local view = nil
	local function draw()
		gui.Enabled = view ~= nil
		screen.Enabled = view ~= nil
		local hasSignal = not SharedState.get("CamerasDown")
		SoundController.loop("Static", view ~= nil, if hasSignal then 1 else 1.4)
		if view then
			title.Text = `CAM {view.camera}  {view.label}`
			noSignal.Visible = not hasSignal
			tint.BackgroundTransparency = if hasSignal then 0.86 else 0
		end
		paint(if view and hasSignal then view.wrong else {})
		showDouble(if view and hasSignal then view.double else nil)
		ViewPoint.set(view and view.cframe)
	end
	Net.remote(Net.Names.CameraView).OnClientEvent:Connect(function(newView)
		view = newView
		draw()
	end)
	SharedState.changed("CamerasDown"):Connect(function()
		if view then
			draw()
		end
	end)

	local mark = Net.remote(Net.Names.CameraMark)
	local function tap(x: number, y: number)
		local model = view and not SharedState.get("CamerasDown") and customerAt(x, y)
		if model then
			mark:FireServer(model:GetAttribute("VisitId"))
		end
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

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen.Parent = Players.LocalPlayer.PlayerGui
end

return CameraController
