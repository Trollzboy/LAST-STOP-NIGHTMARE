--[[
	Choosing a job, opened from the lobby: the four of them, who has which, and what each is about. The same one can be
	taken by several. The server decides; until it has, the button waits.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local JobConfig = require(Shared.Config.JobConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Icons = require(UI.Icons)
local ListScreen = require(UI.ListScreen)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local BUTTON_WIDTH = 136
local ICON_ROOM = 46

local JobController = {}

local screen: ListScreen.ListScreen

function JobController.open()
	screen.open()
end

function JobController.start()
	screen = ListScreen.new("Jobs", "Choose your job", 444)
	screen.detail.Text = "Everyone can do everything. In your own job you are faster and earn a small bonus."
	local remote = Net.remote(Net.Names.ChooseJob)
	local localPlayer = Players.LocalPlayer
	local refreshers: { (Player?) -> () } = {}
	for number, job in JobConfig.Jobs do
		local row, heading, line = ListScreen.row(screen.list, job.Id, number, BUTTON_WIDTH + 6)
		for _, label in { heading, line } do
			label.Position += UDim2.fromOffset(ICON_ROOM - 10, 0)
			label.Size -= UDim2.fromOffset(ICON_ROOM - 10, 0)
		end
		local icon = Icons.new(job.Icon, 26, Theme.Muted, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Parent = row,
		})
		local button = Create.button({
			Name = "Choose",
			Text = "Choose",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(BUTTON_WIDTH, Theme.ButtonHeight),
			Parent = row,
		})
		button.Activated:Connect(function()
			remote:FireServer(number)
		end)
		table.insert(refreshers, function(leaving: Player?)
			local names = {}
			for _, player in Players:GetPlayers() do
				if player ~= leaving and player ~= localPlayer and player:GetAttribute("Trade") == job.Id then
					table.insert(names, shortName(player.DisplayName))
				end
			end
			local isOwn = localPlayer:GetAttribute("Trade") == job.Id
			heading.Text = if #names > 0 then `{job.Name}, also {table.concat(names, ", ")}` else job.Name
			local isLater = (SharedState.get("Night") or 1) < job.FromNight
			line.Text = if isLater then `From night {job.FromNight}. {job.Short}` else job.Short
			button.Text = if isOwn then "Your job" else "Choose"
			button.Interactable = not isOwn
			Create.setKind(button, if isOwn then "Secondary" else "Primary")
			Icons.set(icon, job.Icon, if isOwn then Theme.Accent else Theme.Muted)
		end)
	end
	local function refresh(leaving: Player?)
		for _, refreshRow in refreshers do
			refreshRow(leaving)
		end
	end
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Trade"):Connect(function()
			refresh()
		end)
		refresh()
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(refresh)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	SharedState.changed("Night"):Connect(function()
		refresh()
	end)
end

return JobController
