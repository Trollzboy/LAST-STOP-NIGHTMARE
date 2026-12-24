--[[
	The Options window: one row of buttons for each entry of SettingConfig. A choice counts at once, and the
	world behind the window is not dimmed, so the player sees what it does.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingConfig = require(ReplicatedStorage.Shared.Config.SettingConfig)
local Client = script.Parent.Parent
local Settings = require(Client.Settings)
local Create = require(Client.UI.Create)
local Dock = require(Client.UI.Dock)
local Modal = require(Client.UI.Modal)
local Theme = require(Client.UI.Theme)

local TEXT = 24 -- the height of one line
local ENTRY = TEXT + 4 + Theme.ButtonHeight
local SPACE = 8 -- between two entries
local AROUND = 48 + 10 + 2 * Theme.Pad + 4 -- the title and the edges of the window

local OptionsController = {}

local modal

function OptionsController.open()
	modal:open()
end

function OptionsController.start()
	modal = Modal.new({
		Name = "Options",
		Title = "Options",
		Width = 560,
		Height = AROUND + #SettingConfig * (ENTRY + SPACE) - SPACE,
		IsClear = true,
	})
	-- A small screen may not have the room for all of it.
	local list = Create.scroll({
		Name = "List",
		Size = UDim2.fromScale(1, 1),
		Parent = modal.body,
	})
	local layout = list:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	layout.Padding = UDim.new(0, SPACE)
	for order, setting in SettingConfig do
		local entry = Create.box({
			Name = setting.Id,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, ENTRY),
			Parent = list,
		})
		Create.label({
			Name = "Name",
			Style = "Strong",
			Text = setting.Name,
			Size = UDim2.new(0.36, 0, 0, TEXT),
			Parent = entry,
		})
		Create.label({
			Name = "Detail",
			Text = setting.Detail,
			TextColor3 = Theme.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromScale(0.36, 0),
			Size = UDim2.new(0.64, 0, 0, TEXT),
			Parent = entry,
		})
		local row = Create.row({
			Name = "Choices",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Parent = entry,
		}, #setting.Choices)
		local buttons = {}
		for i, choice in setting.Choices do
			buttons[i] = Create.button({
				Name = `Choice{i}`,
				LayoutOrder = i,
				Text = choice,
				Parent = row,
			})
			buttons[i].Activated:Connect(function()
				Settings.choose(setting.Id, i)
			end)
		end
		Settings.onChanged(function()
			for i, button in buttons do
				Create.setKind(button, if Settings.get(setting.Id) == i then "Selected" else "Secondary")
			end
		end)
	end

	Dock.add({
		Name = "Options",
		Label = "Options",
		Icon = "Sliders",
		Order = 4,
		Key = Enum.KeyCode.O,
		press = function()
			if modal:isOpen() then
				modal:close()
			else
				modal:open()
			end
		end,
	})
end

return OptionsController
