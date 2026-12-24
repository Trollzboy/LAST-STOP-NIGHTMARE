-- The view from a hiding place, and the way out: a button, or jump on any device.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

local EYES = Vector3.new(0, 2.6, 0)
local DEFAULT_VIEW = Vector3.new(0, 0, -10)

local HidingController = {}

local function viewFrom(label: string): CFrame?
	for _, spot in CollectionService:GetTagged(MapTags.HidingSpot) do
		if spot:GetAttribute("Label") == label then
			local eyes = spot.Position + EYES
			return CFrame.lookAt(eyes, spot:GetAttribute("View") or eyes + DEFAULT_VIEW)
		end
	end
	return nil
end

function HidingController.start()
	local localPlayer = Players.LocalPlayer
	local leave = Net.remote(Net.Names.HideLeave)

	-- Dark bars above and below, like looking out through a gap.
	local shade = Create.screen("HidingShade", 0)
	shade.IgnoreGuiInset = true
	shade.Enabled = false
	for _, y in { 0, 0.72 } do
		Create.instance("Frame", {
			Name = "Bar",
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.08,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, 0.28),
			Parent = shade,
		})
	end

	local gui, scale = Create.screen("Hiding", 4)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(300, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Accent,
		Parent = panel,
	})
	local function getOut()
		if localPlayer:GetAttribute("Hiding") then
			leave:FireServer()
		end
	end
	Create.button({
		Name = "Leave",
		LayoutOrder = 2,
		Text = "Get out",
		Size = UDim2.new(1, 0, 0, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(getOut)
	UserInputService.JumpRequest:Connect(getOut)

	localPlayer:GetAttributeChangedSignal("Hiding"):Connect(function()
		local label = localPlayer:GetAttribute("Hiding")
		gui.Enabled = label ~= nil
		shade.Enabled = label ~= nil
		title.Text = `Hiding: {label}`
		ViewPoint.set(label and viewFrom(label))
	end)

	Responsive.track(scale)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	shade.Parent = localPlayer.PlayerGui
end

return HidingController
