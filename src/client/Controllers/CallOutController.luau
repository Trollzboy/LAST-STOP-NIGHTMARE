--[[
	Quick messages for players who cannot type or talk, and the marks players put on customers.
	A message shows as a notice and above the head of whoever sent it.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local TeamConfig = require(Shared.Config.TeamConfig)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local NoticeController = require(script.Parent.NoticeController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local SHOW_SECONDS = 6
local PART_TIMEOUT = 10

local CallOutController = {}

local function onCalledOut(userId: number, number: number)
	local callOut = TeamConfig.CallOuts[number]
	for _, player in Players:GetPlayers() do
		if player.UserId ~= userId then
			continue
		end
		NoticeController.show(`{shortName(player.DisplayName)}: {callOut.Text}`, "Call")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		-- Someone hiding is under the floor, and their own message needs no marker.
		if root and player ~= Players.LocalPlayer and not player:GetAttribute("Hiding") then
			local old = root:FindFirstChild("CallMarker")
			if old then
				old:Destroy()
			end
			local marker = Create.marker("CallMarker", root, Theme.Call, 4.5)
			marker:FindFirstChild("Text").Text = callOut.Text
			task.delay(SHOW_SECONDS, marker.Destroy, marker)
		end
	end
end

-- Shows who marked this customer, for as long as they are marked.
local function watchMark(model: Model)
	local head = model:WaitForChild(model:GetAttribute("BubblePart") or "Head", PART_TIMEOUT)
	if not head then
		return -- left before it finished loading
	end
	local function refresh()
		local marker = head:FindFirstChild("MarkedBy")
		local names = model:GetAttribute("MarkedBy")
		if not names then
			if marker then
				marker:Destroy()
			end
			return
		end
		marker = marker or Create.marker("MarkedBy", head, Theme.Call, 5)
		marker:FindFirstChild("Text").Text = `Marked by {names}`
	end
	model:GetAttributeChangedSignal("MarkedBy"):Connect(refresh)
	refresh()
end

function CallOutController.start()
	local remote = Net.remote(Net.Names.CallOut)
	local gui, scale = Create.screen("CallOuts", 7)
	gui.Enabled = false
	local open = Create.button({
		Name = "Open",
		Text = "Call out",
		TextSize = 16,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 144),
		Size = UDim2.fromOffset(130, Theme.ButtonHeight),
		Parent = gui,
	})
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -154, 0, 144),
		Size = UDim2.fromOffset(200, 0),
		BackgroundTransparency = 0.04,
		Visible = false,
		Parent = gui,
	})
	open.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	for i, callOut in TeamConfig.CallOuts do
		Create.button({
			Name = `Call{i}`,
			LayoutOrder = i,
			Text = callOut.Button,
			TextSize = 16,
			Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
			Parent = panel,
		}).Activated
			:Connect(function()
				panel.Visible = false
				remote:FireServer(i)
			end)
	end
	Net.remote(Net.Names.CalledOut).OnClientEvent:Connect(onCalledOut)

	CollectionService:GetInstanceAddedSignal(RuntimeTags.Customer):Connect(watchMark)
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		task.spawn(watchMark, model)
	end

	-- With nobody else here there is nobody to call.
	local function refresh(leaving: Player?)
		local others = #Players:GetPlayers() - 1 - if leaving then 1 else 0
		gui.Enabled = SharedState.get("State") == "Shift" and others > 0
		if not gui.Enabled then
			panel.Visible = false
		end
	end
	Players.PlayerAdded:Connect(function()
		refresh()
	end)
	Players.PlayerRemoving:Connect(refresh)
	SharedState.changed("State"):Connect(function()
		refresh()
	end)
	refresh()

	Responsive.track(scale)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return CallOutController
