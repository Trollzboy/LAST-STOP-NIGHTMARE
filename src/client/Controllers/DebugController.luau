-- Studio only: buttons that start any event or customer tell, to test them without waiting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local EventConfig = require(Shared.Config.EventConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)

local BUTTON_HEIGHT = 40

local DebugController = {}

function DebugController.start()
	if not RunService:IsStudio() then
		return
	end
	local commands = { "Down" }
	for name in EventConfig.Events do
		table.insert(commands, `Event:{name}`)
	end
	for _, rule in AnomalyConfig.Rules do
		table.insert(commands, `Tell:{rule.Id}`)
	end
	table.sort(commands)

	local run = Net.remote(Net.Names.DebugRun)
	local gui, scale = Create.screen("Debug", 8)
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 150, 1, -12),
		Size = UDim2.fromOffset(190, 0),
		Visible = false,
		Parent = gui,
	})
	for i, command in commands do
		Create.button({
			Name = command,
			LayoutOrder = i,
			Text = command,
			TextSize = 13,
			Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT - 12),
			Parent = panel,
		}).Activated
			:Connect(function()
				run:FireServer(command)
			end)
	end
	local toggle = Create.button({
		Name = "Toggle",
		Text = "Test menu",
		TextSize = 14,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.fromOffset(130, BUTTON_HEIGHT),
		Parent = gui,
	})
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	local function refresh()
		gui.Enabled = SharedState.get("State") == "Shift"
	end
	SharedState.changed("State"):Connect(refresh)
	refresh()

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return DebugController
