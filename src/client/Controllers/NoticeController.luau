--[[
	Short messages from the server, stacked at the left of the screen under Roblox's own buttons. Good news goes
	first when there is no room, and a warning last. The same message twice counts: "x2".
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local SHOW_SECONDS = 4
local WARNING_SECONDS = 7 -- something is about to happen, so it stays longer
local CAPTION_SECONDS = 2.5
-- Which one goes first when there is no room: the lowest, and of those the oldest.
local RANKS = { Sound = 0, Call = 1, Info = 2, Good = 2, Bad = 3, Warning = 4 }
local COUNTED = { Good = true, Bad = true } -- happened once more. The others were only said again
local MOST_SHOWN, MOST_ON_PHONE = 3, 2 -- on a phone the register needs the room below
local WIDTH = 262
local LETTERS_IN_LINE = 24 -- at least this many fit
local LINE_HEIGHT = 20
-- "Call" is a message from another player. "Sound" is the caption of a sound, for players who want those.
local TONES = {
	Good = { color = Theme.Good, icon = "Check" },
	Bad = { color = Theme.Bad, icon = "Cross" },
	Info = { color = Theme.Text, icon = "Info" },
	Warning = { color = Theme.Accent, icon = "Warning" },
	Call = { color = Theme.Call, icon = "Speech" },
	Sound = { color = Theme.Muted, icon = "Sound" },
}

-- Information is an answer to something the player did, and that has a sound already. A warning comes with its own:
-- see EventConfig.
local SOUNDS = { Good = "Good", Bad = "Bad", Call = "Call" }
local SOUND_WAITS = 0.12 -- seconds, in case something more important is heard at the same time
local ALERT_COUNTS = 0.6 -- ...within these seconds, and then a message makes no sound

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
	-- `isOver` when it was there long enough: then it fades. Otherwise another one needs its place now.
	local function remove(label: TextLabel, isOver: boolean?)
		local index = table.find(shown, label)
		if index then
			table.remove(shown, index)
			if isOver then
				label.Name = "Gone" -- only its picture is still there
				Motion.fadeAway(label, Theme.Smooth)
			else
				label:Destroy()
			end
		end
	end

	local function trim()
		while #shown > (if Responsive.isCompact() then MOST_ON_PHONE else MOST_SHOWN) do
			local first, best = shown[1], math.huge
			for _, label in shown do -- the oldest one first
				local rank = RANKS[label:GetAttribute("Tone")] or RANKS.Info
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
		local count = 1
		for _, label in shown do -- the same message again takes the place of the first
			if label:GetAttribute("Message") == text and label:GetAttribute("Tone") == tone then
				count = label:GetAttribute("Count") + (if COUNTED[tone] then 1 else 0)
				remove(label)
				break
			end
		end
		serial += 1
		local message = text
		if count > 1 then
			text ..= `  x{count}`
		end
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
		label:SetAttribute("Message", message)
		label:SetAttribute("Count", count)
		Motion.fadeIn(label, Theme.PanelTransparency)
		Motion.to(label, Theme.Smooth, { TextTransparency = 0 })
		table.insert(shown, label)
		trim()
		local seconds = if tone == "Warning"
			then WARNING_SECONDS
			elseif tone == "Sound" then CAPTION_SECONDS
			else SHOW_SECONDS
		task.delay(seconds, remove, label, true)
		if SOUNDS[tone] then
			task.delay(SOUND_WAITS, function()
				if Sounds.sinceGroup("Alerts") > ALERT_COUNTS then
					Sounds.play(SOUNDS[tone])
				end
			end)
		end
	end
	Net.remote(Net.Names.Notice).OnClientEvent:Connect(show)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return NoticeController
