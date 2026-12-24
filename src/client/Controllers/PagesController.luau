--[[
	The pages of the story: reading one, and the list of those found so far, opened from the lobby.
	A page closes by itself when its reader is in danger.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PageConfig = require(Shared.Config.PageConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local ProgressView = require(script.Parent.Parent.ProgressView)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local ListScreen = require(UI.ListScreen)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local PAPER = Color3.fromRGB(226, 216, 188)
local INK = Color3.fromRGB(46, 38, 30)
local BUTTON_WIDTH = 100

local PagesController = {}

local list: ListScreen.ListScreen
local read: (id: string) -> ()

function PagesController.open()
	list.open()
end

local function startReader()
	local gui, scale = Create.screen("Page", 9) -- above the list
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, 0),
		BackgroundColor3 = PAPER,
		BackgroundTransparency = 0,
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextColor3 = INK,
		TextSize = 20,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 46),
		Parent = panel,
	})
	local scroll = Create.scroll({
		Name = "Text",
		LayoutOrder = 2,
		ScrollBarImageColor3 = INK,
		Size = UDim2.new(1, 0, 0, 250),
		Parent = panel,
	})
	local function close()
		gui.Enabled = false
	end
	Create.button({
		Name = "Close",
		LayoutOrder = 3,
		Text = "Put it away",
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(close)

	function read(id: string)
		local page = Story.page(id)
		if not page then
			return
		end
		title.Text = page.Title
		for _, child in scroll:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for i, line in page.Lines do
			Create.label({
				Name = "Line",
				LayoutOrder = i,
				Text = line,
				TextColor3 = INK,
				TextSize = 18,
				TextWrapped = true,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, -14, 0, 0), -- room for the scroll bar
				Parent = scroll,
			})
		end
		scroll.CanvasPosition = Vector2.zero
		gui.Enabled = true
	end
	Net.remote(Net.Names.PageOpen).OnClientEvent:Connect(read)
	local player = Players.LocalPlayer
	for _, danger in { "Hunted", "Downed" } do
		player:GetAttributeChangedSignal(danger):Connect(function()
			if player:GetAttribute(danger) then
				close()
			end
		end)
	end
	Responsive.track(scale)
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function startList()
	list = ListScreen.new("Pages", "Pages found")
	local refreshers = {}
	for order, page in PageConfig do
		local row, heading, line = ListScreen.row(list.list, page.Id, order, BUTTON_WIDTH + 12)
		local button = Create.button({
			Name = "Read",
			Text = "Read",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, Theme.ButtonHeight),
			TextSize = 16,
			Parent = row,
		})
		button.Activated:Connect(function()
			read(page.Id)
		end)
		table.insert(refreshers, function(profile)
			local isFound = profile.pages[page.Id] ~= nil
			heading.Text = if isFound then page.Title else "Not found yet"
			heading.TextColor3 = if isFound then Theme.Text else Theme.Muted
			line.Text = Story.nightName(page.Night)
			line.TextColor3 = Theme.Muted
			button.Visible = isFound
		end)
	end
	ProgressView.onChanged(function()
		local profile = ProgressView.profile()
		local count = Story.pagesFound({ profile })
		list.detail.Text = if ProgressView.isLoaded()
			then `{count} of {Story.PageCount}. A crew needs {StoryConfig.PagesForTruth} to know the truth`
			else ProgressView.problem() :: string
		for _, refresh in refreshers do
			refresh(profile)
		end
	end)
end

function PagesController.start()
	startReader()
	startList()
end

return PagesController
