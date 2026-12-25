--[[
	The pages of the story: reading one, and the list of those found so far, opened from the lobby.
	A page looks like the paper it was found on. It closes by itself when its reader is in danger (UI/Modal).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PageConfig = require(Shared.Config.PageConfig)
local StoryConfig = require(Shared.Config.StoryConfig)
local Story = require(Shared.Logic.Story)
local Net = require(Shared.Net)
local ProgressView = require(script.Parent.Parent.ProgressView)
local PaperController = require(script.Parent.PaperController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local ListScreen = require(UI.ListScreen)
local Modal = require(UI.Modal)
local Theme = require(UI.Theme)

local BUTTON_WIDTH = 120
-- How each kind of paper is written: PageConfig.Look.
local LOOKS = {
	News = { font = Theme.Newsprint, size = 19, paper = Color3.fromRGB(214, 210, 198) },
	Note = { font = Theme.Handwriting, size = 24, paper = Color3.fromRGB(236, 226, 184) },
	Form = { font = Theme.Typewriter, size = 18, paper = Color3.fromRGB(232, 228, 214) },
	Card = { font = Theme.Typewriter, size = 18, paper = Color3.fromRGB(224, 206, 168) },
	Blank = { font = Theme.Handwriting, size = 24, paper = Color3.fromRGB(236, 234, 226) },
	Photo = { font = Theme.Handwriting, size = 24, paper = Color3.fromRGB(240, 238, 230) },
}

local PagesController = {}

local list: ListScreen.ListScreen
local read: (id: string) -> ()

function PagesController.open()
	list.open()
end

local function startReader()
	local modal = Modal.new({
		Name = "Page",
		Title = "",
		Tone = "Paper",
		Width = 560,
		Height = 420,
		Layer = Theme.Layer.Page, -- above the list
	})
	local scroll = Create.scroll({
		Name = "Text",
		Gap = 12,
		ScrollBarImageColor3 = Theme.Ink,
		Size = UDim2.fromScale(1, 1),
		Parent = modal.body,
	})
	function read(id: string)
		local page = Story.page(id)
		if not page then
			return
		end
		local look = LOOKS[page.Look] or LOOKS.Form
		modal.title.Text = page.Title
		modal.panel.BackgroundColor3 = look.paper
		for _, child in scroll:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for i, line in page.Lines do
			Create.paragraph({
				Name = "Line",
				LayoutOrder = i,
				Text = line,
				FontFace = look.font,
				TextColor3 = Theme.Ink,
				TextSize = look.size,
				LineHeight = 1.1,
				Parent = scroll,
			})
		end
		scroll.CanvasPosition = Vector2.zero
		modal:open()
	end
	Net.remote(Net.Names.PageOpen).OnClientEvent:Connect(function(id: string)
		PaperController.take(function()
			read(id)
		end)
	end)
end

local function startList()
	list = ListScreen.new("Pages", "Pages found", 580)
	local refreshers = {}
	for order, page in PageConfig do
		local row, heading, line = ListScreen.row(list.list, page.Id, order, BUTTON_WIDTH + 46)
		for _, label in { heading, line } do
			label.Position += UDim2.fromOffset(40, 0)
		end
		line.Text = Story.nightName(page.Night)
		local icon = Icons.new("Page", 26, Theme.Muted, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Parent = row,
		})
		local button = Create.button({
			Name = "Read",
			Text = "Read",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, Theme.ButtonHeight),
			Parent = row,
		})
		button.Activated:Connect(function()
			read(page.Id)
		end)
		table.insert(refreshers, function(profile)
			local isFound = profile.pages[page.Id] ~= nil
			heading.Text = if isFound then page.Title else "Not found yet"
			heading.TextColor3 = if isFound then Theme.Text else Theme.Muted
			Icons.set(icon, if isFound then "Page" else "Lock", if isFound then Theme.Accent else Theme.Muted)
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
