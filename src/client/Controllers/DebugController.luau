-- Studio only: buttons that start any event, tell or guest, give progress or skip to dawn, to test without waiting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local Customers = require(Shared.Config.Customers)
local EventConfig = require(Shared.Config.EventConfig)
local WeatherConfig = require(Shared.Config.WeatherConfig)
local Net = require(Shared.Net)
local UI = script.Parent.Parent.UI
local Chat = require(UI.Chat)
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local HauntConfig = require(Shared.Config.HauntConfig)
local UneaseConfig = require(Shared.Config.UneaseConfig)
local NoticeController = require(script.Parent.NoticeController)
local HauntController = require(script.Parent.HauntController)
local UneaseController = require(script.Parent.UneaseController)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local BUTTON_HEIGHT = 36
local BUTTON_WIDTH = 140
local COLUMNS = 5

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
		if not rule.Regulars then
			table.insert(commands, `Tell:{rule.Id}`)
		end
	end
	for name, archetype in Customers do
		if archetype.Case and not archetype.IsRegular then
			table.insert(commands, `Guest:{name}`)
		end
	end
	table.insert(commands, "Resident:Everyone")
	table.insert(commands, "Regular:Next")
	table.insert(commands, "False:Next")
	table.insert(commands, "Coffee:Next")
	table.insert(commands, "Motel:Next")
	table.insert(commands, "Mechanic:Next")
	table.insert(commands, "Ghost:Next")
	table.insert(commands, "Weather:Own")
	table.insert(commands, "Weather:None")
	for name in WeatherConfig.Plans do
		table.insert(commands, `Weather:{name}`)
	end
	for kind in UneaseConfig.Kinds do
		table.insert(commands, `Quiet:{kind}`)
	end
	for kind in HauntConfig.Kinds do
		table.insert(commands, `Scare:{kind}`)
	end
	table.sort(commands)

	local run = Net.remote(Net.Names.DebugRun)
	local gui = Create.screen("Debug", Theme.Layer.Debug)
	local panel = Create.instance("Frame", {
		Name = "Panel",
		Size = UDim2.fromOffset(COLUMNS * (BUTTON_WIDTH + 6), 0),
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
				local quiet = command:match("^Quiet:(%a+)$")
				local loud = command:match("^Scare:(%a+)$")
				if quiet or loud then -- only on this screen, so the server has no part in it
					panel.Visible = false
					task.wait(0.1)
					local isFine = if quiet
						then UneaseController.force(quiet)
						else HauntController.force(loud)
					NoticeController.show(
						if isFine then `Test: {quiet or loud}` else `{quiet or loud} does not fit here`,
						"Info"
					)
				else
					run:FireServer(command)
				end
			end)
	end
	local toggle = Create.button({
		Name = "Toggle",
		Text = "Test menu",
		TextSize = 14,
		Size = UDim2.fromOffset(130, BUTTON_HEIGHT),
		Parent = gui,
	})
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	Focus.onChanged(function()
		gui.Enabled = not Focus.has("Menu")
	end)
	-- At the bottom, on the side where the chat is not.
	Responsive.onResize(function()
		local side = if Chat.isAtBottom() then 1 else 0
		local inward = 1 - 2 * side
		toggle.AnchorPoint = Vector2.new(side, 1)
		toggle.Position = UDim2.new(side, 12 * inward, 1, -12)
		panel.AnchorPoint = Vector2.new(side, 1)
		panel.Position = UDim2.new(side, 150 * inward, 1, -12)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return DebugController
