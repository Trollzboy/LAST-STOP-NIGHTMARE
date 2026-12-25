--[[
	The view from a hiding place, and the way out: a button, or jump on any device. The eyes move in and out, and
	the edges of the gap close around the view. With Reduced Motion both are simply there.
]]
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Net = require(Shared.Net)
local SharedState = require(Shared.SharedState)
local ViewPoint = require(script.Parent.ViewPoint)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local EYES = Vector3.new(0, 2.6, 0)
local DEFAULT_VIEW = Vector3.new(0, 0, -10)
local IN_SECONDS, OUT_SECONDS = 0.5, 0.35
local BAR = 0.28 -- of the height of the screen, above and below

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
	local shade = Create.screen("HidingShade", Theme.Layer.World, Enum.ScreenInsets.None)
	shade.Enabled = false
	local bars = {}
	for _, y in { 0, 1 } do
		bars[y] = Create.instance("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, y),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.08,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, BAR),
			Parent = shade,
		})
	end

	local gui = Create.screen("Hiding", Theme.Layer.Work, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		Free = true,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Theme.Margin),
		Size = UDim2.fromOffset(430, Theme.ButtonHeight + 2 * Theme.Pad),
		Parent = gui,
	})
	Icons.new("Eye", 30, Theme.Accent, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 18, 0.5, 0),
	}).Parent =
		panel
	local title = Create.label({
		Name = "Title",
		Style = "Heading",
		Position = UDim2.fromOffset(62, 15),
		Size = UDim2.new(1, -62 - 160, 0, 30),
		Parent = panel,
	})
	local detail = Create.label({
		Name = "Detail",
		Style = "Small",
		Position = UDim2.fromOffset(62, 47),
		Size = UDim2.new(1, -62 - 160, 0, 21),
		Parent = panel,
	})
	local function getOut()
		if localPlayer:GetAttribute("Hiding") then
			leave:FireServer()
		end
	end
	Create.button({
		Name = "Leave",
		Kind = "Primary",
		Icon = "Exit",
		Text = "Get out",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -Theme.Pad, 0.5, 0),
		Size = UDim2.fromOffset(140, Theme.ButtonHeight),
		Parent = panel,
	}).Activated
		:Connect(getOut)
	UserInputService.JumpRequest:Connect(getOut)

	-- The same news as under the clock, as advice.
	local function refreshDetail()
		local isNear = SharedState.get("Danger") ~= nil
		detail.Text = if isNear then "Stay until it has gone" else "It is quiet. You can get out"
		detail.TextColor3 = if isNear then Theme.Accent else Theme.Good
	end
	SharedState.changed("Danger"):Connect(refreshDetail)
	refreshDetail()

	local function gap(isHiding: boolean)
		if isHiding then
			shade.Enabled = true
			for y, bar in bars do
				bar.Position = UDim2.fromScale(0, if y == 0 then -BAR else 1 + BAR)
				Motion.to(bar, IN_SECONDS, { Position = UDim2.fromScale(0, y) })
			end
			return
		end
		for y, bar in bars do
			Motion.to(bar, OUT_SECONDS, { Position = UDim2.fromScale(0, if y == 0 then -BAR else 1 + BAR) })
		end
		task.delay(OUT_SECONDS, function()
			shade.Enabled = localPlayer:GetAttribute("Hiding") ~= nil
		end)
	end

	localPlayer:GetAttributeChangedSignal("Hiding"):Connect(function()
		local label = localPlayer:GetAttribute("Hiding")
		if label and not gui.Enabled then
			Motion.enter(panel, 0, 24)
		end
		if gui.Enabled ~= (label ~= nil) then
			gap(label ~= nil)
		end
		gui.Enabled = label ~= nil
		Focus.set("Hiding", label ~= nil)
		title.Text = `Hiding: {label}`
		local seconds = if label then IN_SECONDS else OUT_SECONDS
		ViewPoint.set(
			label and viewFrom(label),
			nil,
			if GuiService.ReducedMotionEnabled then nil else seconds
		)
	end)

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	shade.Parent = localPlayer.PlayerGui
end

return HidingController
