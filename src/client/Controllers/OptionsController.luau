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

local WORDS = 0.36 -- of the width; the rest is for the buttons
local NAME, DETAIL = 25, 20 -- the heights of the two lines
local ENTRY = Theme.ButtonHeight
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
		Width = 600,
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
			Position = UDim2.new(0, 0, 0.5, -(NAME + DETAIL) / 2),
			Size = UDim2.new(WORDS, -SPACE, 0, NAME),
			Parent = entry,
		})
		Create.label({
			Name = "Detail",
			Style = "Small",
			Text = setting.Detail,
			TextColor3 = Theme.Muted,
			Position = UDim2.new(0, 0, 0.5, NAME - (NAME + DETAIL) / 2),
			Size = UDim2.new(WORDS, -SPACE, 0, DETAIL),
			Parent = entry,
		})
		local row = Create.row({
			Name = "Choices",
			Position = UDim2.fromScale(WORDS, 0),
			Size = UDim2.new(1 - WORDS, 0, 0, ENTRY),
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
