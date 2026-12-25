--[[
	A small dot in the middle of the view: where the player looks, and where the flashlight points. It is there only
	while the view turns with the mouse, a finger or a stick, and it never changes, so it says nothing about
	anybody. Without it, turning the head in a dark room makes some players feel sick.
]]
local Players = game:GetService("Players")

local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Cursor = require(UI.Cursor)
local Focus = require(UI.Focus)
local Theme = require(UI.Theme)

local SIZE = 5

local ReticleController = {}

function ReticleController.start()
	local gui = Create.screen("Reticle", Theme.Layer.Prompts, Enum.ScreenInsets.None)
	Create.instance("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Text,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SIZE, SIZE),
		Parent = gui,
	}, {
		Create.instance("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create.stroke(Color3.new(0, 0, 0), 0.6),
	})
	local localPlayer = Players.LocalPlayer
	local function refresh()
		gui.Enabled = not Cursor.isFree()
			and localPlayer:GetAttribute("Downed") == nil
			and not Focus.has("Cameras")
			and not Focus.has("Hiding")
	end
	Cursor.onChanged(refresh)
	Focus.onChanged(refresh)
	localPlayer:GetAttributeChangedSignal("Downed"):Connect(refresh)
	refresh()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return ReticleController
