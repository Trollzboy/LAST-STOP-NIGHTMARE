-- Short messages from the server, stacked at the left of the screen under Roblox's own buttons.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local SHOW_SECONDS = 4
local WARNING_SECONDS = 7 -- something is about to happen, so it stays longer
local MOST_SHOWN, MOST_ON_PHONE = 3, 2 -- on a phone the register needs the room below
local WIDTH = 262
local LETTERS_IN_LINE = 24 -- at least this many fit
local LINE_HEIGHT = 20
-- "Call" is a message from another player.
local TONES = {
	Good = { color = Theme.Good, icon = "Check" },
	Bad = { color = Theme.Bad, icon = "Cross" },
	Info = { color = Theme.Text, icon = "Info" },
	Warning = { color = Theme.Accent, icon = "Warning" },
	Call = { color = Theme.Call, icon = "Speech" },
}

local NoticeController = {}

local show: (string, string) -> ()

-- Shows a message from this client's own code.
function NoticeController.show(text: string, tone: string)
	show(text, tone)
end

function NoticeController.start()
	local gui = Create.screen("Notices", Theme.Layer.Notices, Enum.ScreenInsets.DeviceSafeInsets)
	local list = Create.box({
		Name = "List",
		Position = UDim2.fromOffset(Theme.Margin, Theme.TopBar + 4),
		Size = UDim2.fromOffset(WIDTH, 230),
		Parent = gui,
	}, { Create.list(6) })

	local shown: { TextLabel } = {}
	local serial = 0
	local function remove(label: TextLabel)
		local index = table.find(shown, label)
		if index then
			table.remove(shown, index)
			label:Destroy()
		end
	end

	-- When there is no room, messages from players go first and warnings last, so nothing can push one out.
	local function trim()
		while #shown > (if Responsive.isCompact() then MOST_ON_PHONE else MOST_SHOWN) do
			local first, best = shown[1], math.huge
			for _, label in shown do -- the oldest one first
				local tone = label:GetAttribute("Tone")
				local rank = if tone == "Call" then 1 elseif tone == "Warning" then 3 else 2
				if rank < best then
					first, best = label, rank
				end
			end
			remove(first)
		end
	end
	Responsive.onResize(trim)
	Focus.onChanged(function()
		gui.Enabled = not Focus.has("Menu")
	end)

	function show(text: string, tone: string)
		for _, label in shown do -- the same message again takes the place of the first
			if label.Text == text and label:GetAttribute("Tone") == tone then
				remove(label)
				break
			end
		end
		serial += 1
		local look = TONES[tone] or TONES.Info
		local lines = math.ceil((utf8.len(text) or #text) / LETTERS_IN_LINE)
		local label = Create.instance("TextLabel", {
			Name = "Notice",
			LayoutOrder = serial,
			BackgroundColor3 = Theme.Panel,
			BorderSizePixel = 0,
			FontFace = Theme.Font,
			Text = text,
			TextColor3 = look.color,
			TextSize = 17,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = 0.7,
			Size = UDim2.new(1, 0, 0, 20 + LINE_HEIGHT * lines),
			Parent = list,
		}, {
			Create.corner(Theme.CornerSmall),
			Create.stroke(Theme.Line, Theme.LineTransparency),
			Create.instance("UIPadding", { PaddingLeft = UDim.new(0, 44), PaddingRight = UDim.new(0, 10) }),
			Create.instance("Frame", {
				Name = "Tone",
				BackgroundColor3 = look.color,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(-38, 8),
				Size = UDim2.new(0, 3, 1, -16),
			}),
			Icons.new(look.icon, 20, look.color, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, -28, 0.5, 0),
			}),
		})
		label:SetAttribute("Tone", tone)
		Motion.fadeIn(label, Theme.PanelTransparency)
		Motion.to(label, Theme.Smooth, { TextTransparency = 0 })
		table.insert(shown, label)
		trim()
		task.delay(if tone == "Warning" then WARNING_SECONDS else SHOW_SECONDS, remove, label)
	end
	Net.remote(Net.Names.Notice).OnClientEvent:Connect(show)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return NoticeController
