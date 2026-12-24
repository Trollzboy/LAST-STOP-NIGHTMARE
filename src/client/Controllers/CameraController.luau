--[[
	The security cameras. Watching one moves this player's own camera to it.
	The server says which customers look wrong on camera, only while watching; they are painted black here.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local SoundController = require(script.Parent.SoundController)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local LINES = 24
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
	local row = Create.row({ Name = "Buttons", LayoutOrder = 2, Parent = panel }, 3)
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

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen.Parent = Players.LocalPlayer.PlayerGui
end

return CameraController
