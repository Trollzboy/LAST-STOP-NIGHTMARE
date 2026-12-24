--[[
	The cash register screen, at the bottom so that the customer stays in sight. It draws what the server sends
	and reports which button was pressed.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Money = require(Shared.Logic.Money)
local Net = require(Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local WIDTH = 560
local GAP = Theme.Gap
local DISPLAY_WIDTH = 190

local RegisterController = {}

function RegisterController.start()
	local scan = Net.remote(Net.Names.RegisterScan)
	local pay = Net.remote(Net.Names.RegisterPay)
	local close = Net.remote(Net.Names.RegisterClose)
	local refuse = Net.remote(Net.Names.RegisterRefuse)
	local report = Net.remote(Net.Names.RegisterReport)

	local gui = Create.screen("Register", Theme.Layer.Work, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin),
		Size = UDim2.fromOffset(WIDTH, 0),
		Parent = gui,
	})
	local header = Create.box({
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	})
	Create.stripe({
		Name = "Stripe",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(9, 30),
		Parent = header,
	})
	local title = Create.label({
		Name = "Title",
		Style = "Heading",
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -20 - 160, 1, 0),
		TextWrapped = true,
		Parent = header,
	})
	Create.button({
		Name = "Leave",
		Kind = "Quiet",
		Icon = "Exit",
		Text = "Step away",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(150, Theme.ButtonHeight),
		Parent = header,
	}).Activated
		:Connect(function()
			close:FireServer()
		end)
	local grid = Create.box({
		Name = "Buttons",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		Parent = panel,
	})
	local layout = Create.instance("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		CellPadding = UDim2.fromOffset(GAP, GAP),
		Parent = grid,
	})

	-- The total on the till's own display, and what to do about the customer other than serving them.
	local bottom = Create.box({
		Name = "Bottom",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Visible = false,
		Parent = panel,
	})
	local display = Create.instance("Frame", {
		Name = "Display",
		BackgroundColor3 = Theme.Sunk,
		BorderSizePixel = 0,
		Size = UDim2.new(0, DISPLAY_WIDTH, 1, 0),
		Parent = bottom,
	}, { Create.corner(Theme.CornerSmall), Create.stroke(Theme.Line, Theme.LineTransparency) })
	Create.label({
		Name = "Caption",
		Style = "Small",
		Text = "Total",
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(0, 44, 1, 0),
		Parent = display,
	})
	local total = Create.label({
		Name = "Total",
		Style = "Number",
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(56, 0),
		Size = UDim2.new(1, -68, 1, 0),
		Parent = display,
	})
	local decide = Create.row({
		Name = "Decide",
		Position = UDim2.fromOffset(DISPLAY_WIDTH + GAP, 0),
		Size = UDim2.new(1, -DISPLAY_WIDTH - GAP, 1, 0),
		Visible = false,
		Parent = bottom,
	}, 2)
	Create.button({
		Name = "Refuse",
		LayoutOrder = 1,
		Icon = "Refuse",
		Text = "Refuse service",
		Parent = decide,
	}).Activated
		:Connect(function()
			refuse:FireServer()
		end)
	Create.button({
		Name = "Report",
		Kind = "Danger",
		LayoutOrder = 2,
		Icon = "Flag",
		Text = "Report",
		Parent = decide,
	}).Activated
		:Connect(function()
			report:FireServer()
		end)

	type Option = { text: string, price: string?, icon: string?, isDone: boolean?, press: (() -> ())? }
	local function setButtons(columns: number, list: { Option })
		for _, child in grid:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		layout.CellSize =
			UDim2.new(1 / columns, -math.ceil(GAP * (columns - 1) / columns), 0, Theme.ButtonHeight)
		local rows = math.ceil(#list / columns)
		grid.Size = UDim2.new(1, 0, 0, math.max(0, rows * (Theme.ButtonHeight + GAP) - GAP))
		grid.Visible = #list > 0
		for i, option in list do
			local button = Create.button({
				Name = `Option{i}`,
				Kind = if option.isDone then "Secondary" else "Primary",
				LayoutOrder = i,
				Icon = option.icon,
				Text = option.text,
				Interactable = option.press ~= nil,
				Parent = grid,
			})
			if option.price then
				-- The name at the left, the price at the right, as on a receipt.
				button.TextXAlignment = Enum.TextXAlignment.Left
				Create.label({
					Name = "Price",
					Text = option.price,
					FontFace = Theme.Mono,
					TextSize = 19,
					TextColor3 = button.TextColor3,
					TextXAlignment = Enum.TextXAlignment.Right,
					Size = UDim2.new(1, -4, 1, 0),
					Parent = button,
				})
			end
			if option.isDone then
				button.TextColor3 = Theme.Good
				Icons.set(button:FindFirstChild("Icon") :: Frame, "Check", Theme.Good)
			end
			if option.press then
				button.Activated:Connect(option.press)
			end
		end
	end

	local function draw(view)
		local wasOpen = gui.Enabled
		gui.Enabled = view ~= nil
		Focus.set("Register", view ~= nil)
		if not view then
			setButtons(1, {})
			return
		end
		if not wasOpen then
			Motion.enter(panel, 0, 24)
		end
		decide.Visible = view.phase == "Scanning" or view.phase == "Payment"
		bottom.Visible = view.power and view.phase ~= nil
		total.Text = if view.total then Money.format(view.total) else ""
		if not view.power then
			title.Text = "No power. Reset the generator"
			setButtons(1, {})
		elseif not view.phase then
			title.Text = if view.waiting > 0 then "Next customer is coming up" else "No customers waiting"
			setButtons(1, {})
		elseif view.phase == "Scanning" then
			title.Text = if view.words then view.words.title else "Tap each item to scan it"
			local list: { Option } = {}
			for i, item in view.items do
				list[i] = {
					text = item.name,
					price = if view.words then nil else Money.format(item.price),
					icon = if view.words then "Card" else "Barcode",
					isDone = item.scanned,
					press = if item.scanned
						then nil
						else function()
							scan:FireServer(i)
						end,
				}
			end
			setButtons(2, list)
		elseif view.phase == "Payment" then
			local list: { Option } = {}
			if view.method == "Card" then
				title.Text = if view.words then view.words.title else "Paying by card"
				list[1] = {
					text = if view.words then view.words.button else `Charge {Money.format(view.total)}`,
					icon = "Card",
					press = function()
						pay:FireServer(1)
					end,
				}
			else
				title.Text = `They paid {Money.format(view.tendered)}. Give change:`
				for i, option in view.options do
					list[i] = {
						text = Money.format(option),
						icon = "Coin",
						press = function()
							pay:FireServer(i)
						end,
					}
				end
			end
			setButtons(#list, list)
		else
			title.Text = "Paid"
			setButtons(1, {})
		end
	end

	Net.remote(Net.Names.RegisterView).OnClientEvent:Connect(draw)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return RegisterController
