-- Asks which Handbook rule a reported customer broke. The server opens and closes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local NightConfig = require(Shared.Config.NightConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local ReportController = {}

function ReportController.start()
	local submit = Net.remote(Net.Names.ReportSubmit)
	local gui, scale = Create.screen("Report", 6)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 0),
		Parent = gui,
	})
	Create.label({
		Name = "Title",
		LayoutOrder = 0,
		Text = "Which rule did they break?",
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextSize = 20,
		Size = UDim2.new(1, 0, 0, 26),
		Parent = panel,
	})
	local function choose(number: number)
		gui.Enabled = false
		submit:FireServer(number)
	end
	local buttons = {}
	for i, rule in AnomalyConfig.Rules do
		buttons[i] = Create.button({
			Name = `Rule{i}`,
			LayoutOrder = i,
			Text = `{i}. {rule.Title}`,
			TextSize = 17,
			BackgroundColor3 = Theme.Accent,
			TextColor3 = Theme.OnAccent,
			Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
			Parent = panel,
		})
		buttons[i].Activated:Connect(function()
			choose(i)
		end)
	end
	Create.button({
		Name = "Cancel",
		LayoutOrder = 100,
		Text = "Never mind",
		TextSize = 16,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			choose(0)
		end)

	Net.remote(Net.Names.ReportView).OnClientEvent:Connect(function(isOpen: boolean)
		for i, button in buttons do
			button.Visible = i <= NightConfig[SharedState.get("Night")].Rules
		end
		gui.Enabled = isOpen
	end)
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return ReportController
