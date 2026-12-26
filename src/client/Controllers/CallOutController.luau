--[[
	Quick messages for players who cannot type or talk, and the marks players put on customers.
	A message shows as a notice and above the head of whoever sent it, who also makes a gesture.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local ImpostorConfig = require(Shared.Config.ImpostorConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)
local TeamConfig = require(Shared.Config.TeamConfig)
local Residents = require(Shared.Logic.Residents)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local MotionController = require(script.Parent.MotionController)
local NoticeController = require(script.Parent.NoticeController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Dock = require(UI.Dock)
local Focus = require(UI.Focus)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local SHOW_SECONDS = 6
local PART_TIMEOUT = 10
local WIDTH = 230
local JUMP = 44 -- on a phone the list reaches as low as the jump button, so it stands this much further left
local KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}
local ICONS = { "Aid", "Eye", "Right", "Warning", "Person" } -- for TeamConfig.CallOuts

local CallOutController = {}

-- Whether this message is of any use tonight.
local function isUseful(callOut: any): boolean
	return not callOut.Names or SharedState.get("Night") >= ImpostorConfig.FromNight
end

local function wordsOf(callOut: any, name: string?): string
	local person = name and ResidentConfig.People[name]
	if callOut.Names and not person then
		return callOut.Nobody
	end
	return (callOut.Text:gsub("{name}", if person then Residents.shortName(person) else ""))
end

local function onCalledOut(userId: number, number: number, name: string?)
	local callOut = TeamConfig.CallOuts[number]
	local text = wordsOf(callOut, name)
	for _, player in Players:GetPlayers() do
		if player.UserId ~= userId then
			continue
		end
		NoticeController.show(`{shortName(player.DisplayName)}: {text}`, "Call")
		MotionController.callOut(player, number)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		-- Someone hiding is under the floor, and their own message needs no marker.
		if root and player ~= Players.LocalPlayer and not player:GetAttribute("Hiding") then
			local old = root:FindFirstChild("CallMarker")
			if old then
				old:Destroy()
			end
			local marker = Create.marker("CallMarker", root, Theme.Call, 4.5, "Speech")
			marker:FindFirstChild("Text").Text = text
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
		marker = marker or Create.marker("MarkedBy", head, Theme.Call, 5, "Eye")
		marker:FindFirstChild("Text").Text = `Marked by {names}`
	end
	model:GetAttributeChangedSignal("MarkedBy"):Connect(refresh)
	refresh()
end

function CallOutController.start()
	local remote = Net.remote(Net.Names.CallOut)
	local gui = Create.screen("CallOuts", Theme.Layer.Work, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
		Parent = gui,
	})
	Responsive.onResize(function()
		panel.Position = UDim2.new(1, -Dock.WorkWidth - (if Responsive.isCompact() then JUMP else 0), 0, 80)
	end)
	local tile: TextButton
	local function setOpen(isOpen: boolean)
		gui.Enabled = isOpen
		Create.setKind(tile, if isOpen then "Selected" else "Secondary")
		Focus.set("CallOuts", isOpen)
	end
	tile = Dock.add({
		Name = "CallOuts",
		Label = "Call out",
		Icon = "Speech",
		Order = 3,
		Key = Enum.KeyCode.Q,
		press = function()
			setOpen(not gui.Enabled)
		end,
	})
	local function call(number: number)
		setOpen(false)
		remote:FireServer(number)
	end
	local keys, buttons = {}, {}
	for i, callOut in TeamConfig.CallOuts do
		local button = Create.button({
			Name = `Call{i}`,
			LayoutOrder = i,
			Icon = ICONS[i],
			Text = callOut.Button,
			Parent = panel,
		})
		button.Activated:Connect(function()
			call(i)
		end)
		buttons[i] = button
		keys[i] = Create.keycap({
			Text = tostring(i),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Parent = button,
		})
	end
	local function refreshButtons()
		for i, button in buttons do
			button.Visible = isUseful(TeamConfig.CallOuts[i])
		end
	end
	SharedState.changed("Night"):Connect(refreshButtons)
	refreshButtons()
	local function refreshKeys()
		for _, key in keys do
			key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshKeys)
	refreshKeys()
	-- With the number keys nobody has to take their eyes off anything.
	UserInputService.InputBegan:Connect(function(input: InputObject, isUsed: boolean)
		local number = KEYS[input.KeyCode]
		if number and gui.Enabled and not isUsed and buttons[number] and buttons[number].Visible then
			call(number)
		end
	end)
	Net.remote(Net.Names.CalledOut).OnClientEvent:Connect(onCalledOut)

	CollectionService:GetInstanceAddedSignal(RuntimeTags.Customer):Connect(watchMark)
	for _, model in CollectionService:GetTagged(RuntimeTags.Customer) do
		task.spawn(watchMark, model)
	end

	-- With nobody else here there is nobody to call.
	local function refresh(leaving: Player?)
		local others = #Players:GetPlayers() - 1 - if leaving then 1 else 0
		tile.Visible = SharedState.get("State") == "Shift" and others > 0
		if not tile.Visible then
			setOpen(false)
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
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return CallOutController
