--[[
	Whether the mouse turns the view or points at things. In first person Roblox holds it in the middle of the
	screen. It is let go while there is something to click: a window, the register, the cameras, a hiding place,
	the lobby. Then the right button held down still turns the view. Calling out needs no mouse, because it has
	number keys. Tab lets it go at any time, and takes it back.

	Roblox does this itself for as long as a button with Modal = true is visible, so nothing here fights its scripts.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local Create = require(script.Parent.Create)
local Focus = require(script.Parent.Focus)
local Modal = require(script.Parent.Modal)
local Theme = require(script.Parent.Theme)

local NEEDS_MOUSE = { "Menu", "Register", "Cameras", "Hiding" }

local Cursor = {}

local listeners: { () -> () } = {}
local isAsked = false -- with Tab
local isFree = true
local isNeeded = true

-- Whether the mouse can point at things now.
function Cursor.isFree(): boolean
	return isFree
end

-- Whether that is only because the player pressed Tab.
function Cursor.isAsked(): boolean
	return isAsked and not isNeeded
end

function Cursor.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function Cursor.start()
	local gui = Create.screen("Cursor", Theme.Layer.World, Enum.ScreenInsets.None)
	local release = Create.instance("TextButton", {
		Name = "Release",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Modal = true,
		Selectable = false,
		Size = UDim2.fromOffset(1, 1),
		Text = "",
		Parent = gui,
	})
	local function refresh()
		local needs = Modal.isAnyOpen() or SharedState.get("State") ~= "Shift"
		for _, name in NEEDS_MOUSE do
			needs = needs or Focus.has(name)
		end
		local now = needs or isAsked
		release.Visible = now
		-- While it is held in the middle there is nothing to point with: a small dot marks the place instead.
		UserInputService.MouseIconEnabled = now
		if now ~= isFree or needs ~= isNeeded then
			isFree, isNeeded = now, needs
			for _, listener in listeners do
				listener()
			end
		end
	end
	UserInputService.InputBegan:Connect(function(input: InputObject)
		-- `isUsed` is no help: Roblox's own player list listens to Tab, although it is switched off.
		if input.KeyCode == Enum.KeyCode.Tab and not UserInputService:GetFocusedTextBox() then
			isAsked = not isAsked
			refresh()
		end
	end)
	Modal.onChanged(refresh)
	Focus.onChanged(refresh)
	SharedState.changed("State"):Connect(function()
		isAsked = false
		refresh()
	end)
	refresh()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Cursor
