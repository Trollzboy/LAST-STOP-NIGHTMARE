-- The Employee Handbook: always one button away, and also a book on the counter.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local HandbookText = require(Shared.Config.HandbookText)
local Net = require(Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local HandbookController = {}

local function writePages(parent: Instance)
	local order = 0
	local function write(text: string, properties: { [string]: any }?)
		order += 1
		local label = Create.label({
			Name = "Text",
			LayoutOrder = order,
			Text = text,
			TextSize = 16,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Left,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, -14, 0, 0), -- room for the scroll bar
			Parent = parent,
		})
		for name, value in properties or {} do
			(label :: any)[name] = value
		end
	end
	local heading = { FontFace = Theme.FontBold, TextColor3 = Theme.Accent, TextSize = 18 }
	write(HandbookText.Intro)
	for i, rule in AnomalyConfig.Rules do
		write(`{i}. {rule.Title}`, heading)
		write(rule.Detail)
	end
	for _, section in HandbookText.Sections do
		write(section.Title, heading)
		for _, line in section.Lines do
			write(`-  {line}`)
		end
	end
end

function HandbookController.start()
	local gui, scale = Create.screen("Handbook", 7)
	local openButton = Create.button({
		Name = "Open",
		Text = "Read the Handbook",
		TextSize = 16,
		BackgroundColor3 = Theme.Accent,
		TextColor3 = Theme.OnAccent,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(130, Theme.ButtonHeight),
		Parent = gui,
	})
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 0),
		BackgroundTransparency = 0.04,
		Visible = false,
		Parent = gui,
	})
	Create.label({
		Name = "Title",
		LayoutOrder = 1,
		Text = "Employee Handbook",
		FontFace = Theme.FontBold,
		TextSize = 22,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = panel,
	})
	local pages = Create.instance("ScrollingFrame", {
		Name = "Pages",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 290),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		Parent = panel,
	}, {
		Create.instance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
	})
	writePages(pages)

	local function setOpen(isOpen: boolean)
		panel.Visible = isOpen
		openButton.Visible = not isOpen
		if isOpen then
			-- Read once, so it no longer needs to stand out.
			openButton.Text = "Handbook"
			openButton.BackgroundColor3 = Theme.Button
			openButton.TextColor3 = Theme.Text
		end
	end
	openButton.Activated:Connect(function()
		setOpen(true)
	end)
	Create.button({
		Name = "Close",
		LayoutOrder = 3,
		Text = "Close",
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			setOpen(false)
		end)
	Net.remote(Net.Names.HandbookOpen).OnClientEvent:Connect(function()
		setOpen(true)
	end)

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return HandbookController
