-- Asks which Handbook rule a reported customer broke. The server opens and closes it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local NightConfig = require(Shared.Config.NightConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Modal = require(UI.Modal)
local Theme = require(UI.Theme)

local WIDTH = 520
local AROUND = 48 + 10 + 2 * Theme.Pad -- the title and the edges of the window
local NUMBER = 40
local LEAST_GAP = 2

local ReportController = {}

function ReportController.start()
	local submit = Net.remote(Net.Names.ReportSubmit)
	local modal =
		Modal.new({ Name = "Report", Title = "Which rule did they break?", Width = WIDTH, Height = 400 })
	local list = Create.list(Theme.Gap)
	list.Parent = modal.body
	local shown = 0
	-- On the lowest phones five rules only fit if they stand closer together.
	local function fit()
		if shown > 1 then
			local room = modal.panel.Size.Y.Offset - AROUND - shown * Theme.ButtonHeight
			list.Padding = UDim.new(0, math.clamp(math.floor(room / (shown - 1)), LEAST_GAP, Theme.Gap))
		end
	end
	modal.panel:GetPropertyChangedSignal("Size"):Connect(fit)

	local isAnswered = true -- or nobody has asked yet
	local function answer(number: number)
		if not isAnswered then
			isAnswered = true
			submit:FireServer(number)
		end
		modal:close()
	end
	-- Closing it means "never mind". However that happens, the server is told.
	modal.onClosed = function()
		answer(0)
	end

	local buttons = {}
	for i, rule in AnomalyConfig.Rules do
		local button = Create.button({
			Name = `Rule{i}`,
			LayoutOrder = i,
			Text = rule.Title,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = modal.body,
		});
		(button:FindFirstChildOfClass("UIPadding") :: UIPadding).PaddingLeft = UDim.new(0, NUMBER + 22)
		-- The number is how the Handbook and the results name the rule.
		Create.instance("TextLabel", {
			Name = "Number",
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Theme.Red,
			BorderSizePixel = 0,
			FontFace = Theme.Display,
			Position = UDim2.new(0, -NUMBER - 12, 0.5, 0),
			Size = UDim2.fromOffset(NUMBER, NUMBER),
			Text = tostring(i),
			TextColor3 = Theme.OnRed,
			TextSize = 24,
			Parent = button,
		}, { Create.corner(Theme.CornerSmall) })
		button.Activated:Connect(function()
			answer(i)
		end)
		buttons[i] = button
	end
	Net.remote(Net.Names.ReportView).OnClientEvent:Connect(function(isOpen: boolean)
		if not isOpen then
			isAnswered = true -- the server has closed it, so it needs no answer
			modal:close()
			return
		end
		local rules = NightConfig[SharedState.get("Night")].Rules
		for i, button in buttons do
			button.Visible = i <= rules
		end
		shown = rules
		modal:setHeight(AROUND + rules * (Theme.ButtonHeight + Theme.Gap) - Theme.Gap)
		fit()
		isAnswered = false
		modal:open()
	end)
end

return ReportController
