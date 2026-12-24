--[[
	The Employee Handbook: always one button away, and also a book on the counter.
	It has only the rules and advice for the chosen night.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local HandbookText = require(Shared.Config.HandbookText)
local NightConfig = require(Shared.Config.NightConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Dock = require(UI.Dock)
local Modal = require(UI.Modal)
local Theme = require(UI.Theme)

local HandbookController = {}

local open: () -> ()

function HandbookController.open()
	open()
end

local function writePages(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local number = SharedState.get("Night")
	local rules = NightConfig[number].Rules
	local order = 0
	local function write(text: string, properties: { [string]: any }?): TextLabel
		order += 1
		local all =
			{ Name = "Text", LayoutOrder = order, Text = text, TextColor3 = Theme.Ink, Parent = parent }
		for name, value in properties or {} do
			(all :: any)[name] = value
		end
		return Create.paragraph(all)
	end
	local rule = { Style = "Heading", TextColor3 = Theme.InkRed }
	local heading = { Style = "Heading" }
	write(HandbookText.Intro)
	for i, entry in AnomalyConfig.Rules do
		if i <= rules then
			write(`{i}. {entry.Title}`, rule)
			write(entry.Detail)
		end
	end
	if rules < #AnomalyConfig.Rules then
		write(HandbookText.Torn, { TextColor3 = Theme.InkMuted })
	end
	for _, section in HandbookText.Sections do
		if number >= (section.FromNight or 1) then
			write(section.Title, heading)
			for _, line in section.Lines do
				local label = write(line)
				Create.instance("UIPadding", { PaddingLeft = UDim.new(0, 18), Parent = label })
				Create.instance("Frame", { -- the bullet
					Name = "Bullet",
					BackgroundColor3 = Theme.InkRed,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(-14, 9),
					Size = UDim2.fromOffset(6, 6),
					Parent = label,
				})
			end
		end
	end
end

function HandbookController.start()
	local modal = Modal.new({
		Name = "Handbook",
		Title = "Employee Handbook",
		Tone = "Paper",
		Width = 640,
		Height = 600,
	})
	local pages = Create.scroll({
		Name = "Pages",
		ScrollBarImageColor3 = Theme.Ink,
		Size = UDim2.fromScale(1, 1),
		Parent = modal.body,
	})
	SharedState.changed("Night"):Connect(function()
		writePages(pages)
	end)
	writePages(pages)

	local tile: TextButton
	function open()
		modal:open()
		Create.setKind(tile, "Secondary") -- read once, so it no longer needs to stand out
	end
	tile = Dock.add({
		Name = "Handbook",
		Label = "Handbook",
		Icon = "Book",
		Order = 1,
		Key = Enum.KeyCode.H,
		press = function()
			if modal:isOpen() then
				modal:close()
			else
				open()
			end
		end,
	})
	Create.setKind(tile, "Primary")
	Net.remote(Net.Names.HandbookOpen).OnClientEvent:Connect(open)
end

return HandbookController
