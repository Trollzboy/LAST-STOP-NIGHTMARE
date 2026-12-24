-- Studio only: buttons that start any event, tell or guest, give progress or skip to dawn, to test without waiting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Customers = require(Shared.Config.Customers)
local EventConfig = require(Shared.Config.EventConfig)
local Net = require(Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)

local BUTTON_HEIGHT = 40
local BUTTON_WIDTH = 170

local DebugController = {}

function DebugController.start()
	if not RunService:IsStudio() then
		return
	end
	local commands = { "Down", "Coins", "Nights", "Pages", "Dawn" }
	for name in EventConfig.Events do
		table.insert(commands, `Event:{name}`)
	end
	for _, rule in AnomalyConfig.Rules do
		table.insert(commands, `Tell:{rule.Id}`)
	end
	for name, archetype in Customers do
		if archetype.Case then
			table.insert(commands, `Guest:{name}`)
		end
	end
	table.sort(commands)

	local run = Net.remote(Net.Names.DebugRun)
	local gui, scale = Create.screen("Debug", 8)
	local panel = Create.instance("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 150, 1, -12),
		Size = UDim2.fromOffset(2 * BUTTON_WIDTH + 6, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, {
		Create.instance("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellPadding = UDim2.fromOffset(6, 6),
			CellSize = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT - 6),
		}),
	})
	for i, command in commands do
		Create.button({
			Name = command,
			LayoutOrder = i,
			Text = command,
			TextSize = 13,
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
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return DebugController
