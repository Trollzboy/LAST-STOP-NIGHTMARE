--[[
	The Employee Handbook: always one button away, and also a book on the counter.
	It has only the rules and advice for the chosen night.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AnomalyConfig = require(Shared.Config.AnomalyConfig)
local HandbookText = require(Shared.Config.HandbookText)
local ImpostorConfig = require(Shared.Config.ImpostorConfig)
local NightConfig = require(Shared.Config.NightConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local Residents = require(Shared.Logic.Residents)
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

-- What to press, on what the player holds now.
local function keysFor(keys: { [string]: string }): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return keys.Touch
	end
	return if input == Enum.PreferredInput.Gamepad then keys.Gamepad else keys.Keyboard
end

-- One line for each regular: what is always so with them.
local function knownLines(): { string }
	local lines = {}
	for name, text in ImpostorConfig.Known do
		table.insert(lines, `{Residents.shortName(ResidentConfig.People[name])}: {text}`)
	end
	table.sort(lines)
	return lines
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
			local lines = table.clone(section.Lines)
			if section.Keys then
				table.insert(lines, 1, keysFor(section.Keys))
			end
			if section.HasRegulars then
				for _, known in knownLines() do
					table.insert(lines, known)
				end
			end
			for _, line in lines do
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
	local function refreshPages()
		writePages(pages)
	end
	SharedState.changed("Night"):Connect(refreshPages)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshPages)
	refreshPages()

	local tile: TextButton
	-- It stands out until it was read once, but not in bright yellow in front of someone who works at night.
	local isRead = false
	local function refreshTile()
		local loud = if SharedState.get("State") == "Shift" then "Selected" else "Primary"
		Create.setKind(tile, if isRead then "Secondary" else loud)
	end
	function open()
		modal:open()
		isRead = true
		refreshTile()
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
	SharedState.changed("State"):Connect(refreshTile)
	refreshTile()
	Net.remote(Net.Names.HandbookOpen).OnClientEvent:Connect(open)
end

return HandbookController
