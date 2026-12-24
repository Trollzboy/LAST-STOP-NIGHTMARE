--[[
	The cash register screen, at the bottom so that the customer stays in sight. It draws what the server sends
	and reports which button was pressed. A pressed button reacts at once, without waiting for the server; what
	counts is still only what the server sends back.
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
local USUAL_OPTIONS = 4 -- nobody buys more than this now. More buttons are made when they are needed
local ANSWER_SECONDS = 1.5 -- without an answer from the server by then, a pressed button can be pressed again
local PAID_SECONDS = 2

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

	type Option = {
		text: string,
		price: string?,
		icon: string,
		state: "Ready" | "Sent" | "Done" | "Wrong",
		press: () -> (),
	}
	-- The buttons are used again and again, so that a gamepad keeps its place and a finger its button.
	local buttons: { TextButton } = {}
	local options: { Option } = {}
	local function addButton(i: number): TextButton
		local button = Create.button({
			Name = `Option{i}`,
			LayoutOrder = i,
			Icon = "Barcode",
			Text = "",
			Parent = grid,
		})
		local price = Create.label({
			Name = "Price",
			FontFace = Theme.Mono,
			TextSize = 19,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.new(1, -4, 1, 0),
			Parent = button,
		})
		button:GetPropertyChangedSignal("TextColor3"):Connect(function()
			price.TextColor3 = button.TextColor3
		end)
		button.Activated:Connect(function()
			local option = options[i]
			if option and option.state == "Ready" then
				option.press()
			end
		end)
		buttons[i] = button
		return button
	end
	for i = 1, USUAL_OPTIONS do
		addButton(i).Visible = false
	end
	local function setButtons(columns: number, list: { Option })
		options = list
		layout.CellSize =
			UDim2.new(1 / columns, -math.ceil(GAP * (columns - 1) / columns), 0, Theme.ButtonHeight)
		local rows = math.ceil(#list / columns)
		grid.Size = UDim2.new(1, 0, 0, math.max(0, rows * (Theme.ButtonHeight + GAP) - GAP))
		grid.Visible = #list > 0
		for i = 1, math.max(#list, #buttons) do
			local button, option = buttons[i] or addButton(i), list[i]
			button.Visible = option ~= nil
			if not option then
				continue
			end
			button.Text = option.text
			button.Interactable = option.state == "Ready"
			Create.setKind(
				button,
				if option.state == "Ready" then "Primary" else "Secondary",
				if option.state == "Done"
					then Theme.Good
					elseif option.state == "Wrong" then Theme.Bad
					else nil
			)
			-- The name at the left, the price at the right, as on a receipt.
			button.TextXAlignment = if option.price
				then Enum.TextXAlignment.Left
				else Enum.TextXAlignment.Center
			local price = button:FindFirstChild("Price") :: TextLabel
			price.Text = option.price or ""
			local icon = if option.state == "Done"
				then "Check"
				elseif option.state == "Wrong" then "Cross"
				else option.icon
			Icons.set(button:FindFirstChild("Icon") :: Frame, icon, button.TextColor3)
		end
	end

	local view: any = nil -- what the server sent last
	local sent: { [number]: number } = {} -- pressed, and not answered yet
	local serial = 0
	local paid, paidUntil = 0, 0
	local draw: () -> ()

	local function send(remote: RemoteEvent, i: number)
		serial += 1
		local mine = serial
		sent[i] = mine
		remote:FireServer(i)
		draw()
		task.delay(ANSWER_SECONDS, function()
			if sent[i] == mine then -- it never answered: too fast, or something changed on the way
				sent[i] = nil
				draw()
			end
		end)
	end
	local function setTitle(text: string, color: Color3?)
		title.Text, title.TextColor3 = text, color or Theme.Text
	end

	function draw()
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
		local list: { Option } = {}
		local columns = 1
		if not view.power then
			setTitle("No power. Reset the generator", Theme.Bad)
		elseif not view.phase then
			if os.clock() < paidUntil then
				setTitle(`Paid {Money.format(paid)}`, Theme.Good)
			else
				setTitle(if view.waiting > 0 then "Next customer is coming up" else "No customers waiting")
			end
		elseif view.phase == "Scanning" then
			local done = 0
			for i, item in view.items do
				done += if item.scanned then 1 else 0
				list[i] = {
					text = item.name,
					price = if view.words then nil else Money.format(item.price),
					icon = if view.words then "Card" else "Barcode",
					state = if item.scanned then "Done" elseif sent[i] then "Sent" else "Ready",
					press = function()
						send(scan, i)
					end,
				}
			end
			setTitle(
				if view.words then view.words.title else `Tap to scan each item, {done} of {#view.items}`
			)
			columns = 2
		elseif view.phase == "Payment" then
			if view.method == "Card" then
				setTitle(if view.words then view.words.title else "Paying by card")
				list[1] = {
					text = if view.words then view.words.button else `Charge {Money.format(view.total)}`,
					icon = "Card",
					state = if sent[1] then "Sent" else "Ready",
					press = function()
						send(pay, 1)
					end,
				}
			else
				setTitle(`They paid {Money.format(view.tendered)}. Give change:`)
				for i, option in view.options do
					list[i] = {
						text = Money.format(option),
						icon = "Coin",
						state = if table.find(view.wrong, i)
							then "Wrong"
							elseif sent[i] then "Sent"
							else "Ready",
						press = function()
							send(pay, i)
						end,
					}
				end
			end
			columns = #list
		else
			setTitle("Paid")
		end
		setButtons(columns, list)
	end

	Net.remote(Net.Names.RegisterView).OnClientEvent:Connect(function(newView)
		if not newView or not view or newView.phase ~= view.phase then
			table.clear(sent)
		else
			for i in table.clone(sent) do
				local isAnswered = if newView.phase == "Payment"
					then table.find(newView.wrong, i)
					else newView.items[i].scanned
				if isAnswered then
					sent[i] = nil
				end
			end
		end
		view = newView
		-- The sale ends the moment it is paid, so the customer is already on their way out.
		if view and view.paid then
			paid, paidUntil = view.paid, os.clock() + PAID_SECONDS
			task.delay(PAID_SECONDS, function()
				if view then
					draw()
				end
			end)
		end
		draw()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return RegisterController
