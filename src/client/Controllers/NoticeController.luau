-- Short messages from the server, stacked at the left of the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local SHOW_SECONDS = 4
local MOST_SHOWN = 3
-- "Call" is a message from another player.
local TONES =
	{ Good = Theme.Good, Bad = Theme.Bad, Info = Theme.Text, Warning = Theme.Accent, Call = Theme.Call }
local WARNING_SECONDS = 7 -- something is about to happen, so it stays longer

local NoticeController = {}

local show: (string, string) -> ()

-- Shows a message from this client's own code.
function NoticeController.show(text: string, tone: string)
	show(text, tone)
end

function NoticeController.start()
	local gui, scale = Create.screen("Notices", 5)
	local list = Create.instance("Frame", {
		Name = "List",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 64), -- below the Roblox menu buttons
		Size = UDim2.fromOffset(280, 200),
		Parent = gui,
	}, {
		Create.instance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
	})

	local shown: { TextLabel } = {}
	local serial = 0
	local function remove(label: TextLabel)
		local index = table.find(shown, label)
		if index then
			table.remove(shown, index)
			label:Destroy()
		end
	end

	-- When there is no room, messages from players go first, so nobody can push out a warning.
	local function makeRoom()
		for _, label in shown do
			if label:GetAttribute("Tone") == "Call" then
				remove(label)
				return
			end
		end
		remove(shown[1])
	end

	function show(text: string, tone: string)
		serial += 1
		local label = Create.label({
			Name = "Notice",
			LayoutOrder = serial,
			Text = text,
			TextColor3 = TONES[tone] or Theme.Text,
			TextSize = 16,
			TextWrapped = true,
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			Size = UDim2.new(1, 0, 0, 44),
			Parent = list,
		})
		Create.instance("UICorner", { CornerRadius = Theme.Corner, Parent = label })
		label:SetAttribute("Tone", tone)
		table.insert(shown, label)
		if #shown > MOST_SHOWN then
			makeRoom()
		end
		task.delay(if tone == "Warning" then WARNING_SECONDS else SHOW_SECONDS, remove, label)
	end
	Net.remote(Net.Names.Notice).OnClientEvent:Connect(show)

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return NoticeController
