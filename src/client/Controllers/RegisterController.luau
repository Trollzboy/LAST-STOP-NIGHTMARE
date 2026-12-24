-- The cash register screen. It draws what the server sends and reports which button was pressed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Money = require(Shared.Logic.Money)
local Net = require(Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local GAP = 8

local RegisterController = {}

function RegisterController.start()
	local scan = Net.remote(Net.Names.RegisterScan)
	local pay = Net.remote(Net.Names.RegisterPay)
	local close = Net.remote(Net.Names.RegisterClose)
	local refuse = Net.remote(Net.Names.RegisterRefuse)
	local report = Net.remote(Net.Names.RegisterReport)

	local gui, scale = Create.screen("Register", 4)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(400, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		TextSize = 20,
		Size = UDim2.new(1, 0, 0, 26),
		Parent = panel,
	})
	local grid = Create.instance("Frame", {
		Name = "Buttons",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = panel,
	})
	local layout = Create.instance("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		CellPadding = UDim2.fromOffset(GAP, GAP),
		Parent = grid,
	})
	local total = Create.label({
		Name = "Total",
		LayoutOrder = 3,
		FontFace = Theme.FontClock,
		TextSize = 22,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = panel,
	})
	-- What to do about the customer at the counter, other than serving them.
	local decide = Create.row({ Name = "Decide", LayoutOrder = 4, Visible = false, Parent = panel }, 2)
	Create.button({
		Name = "Refuse",
		LayoutOrder = 1,
		Text = "Refuse service",
		TextSize = 16,
		Parent = decide,
	}).Activated
		:Connect(function()
			refuse:FireServer()
		end)
	Create.button({
		Name = "Report",
		LayoutOrder = 2,
		Text = "Report",
		TextSize = 16,
		TextColor3 = Theme.Bad,
		Parent = decide,
	}).Activated
		:Connect(function()
			report:FireServer()
		end)
	Create.button({
		Name = "Leave",
		LayoutOrder = 5,
		Text = "Step away",
		TextSize = 16,
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(function()
			close:FireServer()
		end)

	local function setButtons(columns: number, list: { { [string]: any } })
		for _, child in grid:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		layout.CellSize = UDim2.new(1 / columns, -GAP * (columns - 1) / columns, 0, Theme.ButtonHeight)
		local rows = math.ceil(#list / columns)
		grid.Size = UDim2.new(1, 0, 0, math.max(0, rows * (Theme.ButtonHeight + GAP) - GAP))
		for i, spec in list do
			local b = Create.button({
				Name = `Option{i}`,
				LayoutOrder = i,
				Text = spec.text,
				BackgroundColor3 = spec.color or Theme.Accent,
				TextColor3 = spec.textColor or Theme.OnAccent,
				Parent = grid,
			})
			if spec.press then
				b.Activated:Connect(spec.press)
			end
		end
	end

	local function draw(view)
		gui.Enabled = view ~= nil
		if not view then
			setButtons(1, {})
			return
		end
		decide.Visible = view.phase == "Scanning" or view.phase == "Payment"
		if not view.power then
			title.Text = "No power. Reset the generator"
			total.Text = ""
			setButtons(1, {})
		elseif not view.phase then
			title.Text = if view.waiting > 0 then "Next customer is coming up" else "No customers waiting"
			total.Text = ""
			setButtons(1, {})
		elseif view.phase == "Scanning" then
			title.Text = if view.words then view.words.title else "Tap each item to scan it"
			total.Text = `Total {Money.format(view.total)}`
			local list = {}
			for i, item in view.items do
				list[i] = {
					text = if view.words then item.name else `{item.name}  {Money.format(item.price)}`,
					color = if item.scanned then Theme.Button else nil,
					textColor = if item.scanned then Theme.Good else nil,
					press = if item.scanned
						then nil
						else function()
							scan:FireServer(i)
						end,
				}
			end
			setButtons(2, list)
		elseif view.phase == "Payment" then
			total.Text = `Total {Money.format(view.total)}`
			local list = {}
			if view.method == "Card" then
				title.Text = if view.words then view.words.title else "Paying by card"
				list[1] = {
					text = if view.words then view.words.button else `Charge {Money.format(view.total)}`,
					press = function()
						pay:FireServer(1)
					end,
				}
			else
				title.Text = `They paid {Money.format(view.tendered)}. Give change:`
				for i, option in view.options do
					list[i] = {
						text = Money.format(option),
						press = function()
							pay:FireServer(i)
						end,
					}
				end
			end
			setButtons(#list, list)
		else
			title.Text = "Paid"
			total.Text = `Total {Money.format(view.total)}`
			setButtons(1, {})
		end
	end

	Net.remote(Net.Names.RegisterView).OnClientEvent:Connect(draw)
	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return RegisterController
