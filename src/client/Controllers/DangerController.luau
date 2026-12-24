--[[
	Tells the player about the worst things: being chased, being down, and teammates who are down.
	Everything here is also in words, never only a sound or a colour. Nothing flashes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedState = require(ReplicatedStorage.Shared.SharedState)
local SoundController = require(script.Parent.SoundController)
local UI = script.Parent.Parent.UI
local Create = require(UI.Create)
local Focus = require(UI.Focus)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local shortName = require(UI.shortName)

local UPDATE_SECONDS = 0.2
local EDGE = 0.22 -- how far the dark edges reach into the screen

local DangerController = {}

local function secondsLeft(player: Player): number
	return math.max(0, math.ceil(player:GetAttribute("Downed") - workspace:GetServerTimeNow()))
end

-- Coloured edges around the screen.
local function buildEdges(parent: Instance): { Frame }
	local edges = {}
	for i, side in
		{
			{ UDim2.fromScale(EDGE, 1), UDim2.fromScale(0, 0), 0 },
			{ UDim2.fromScale(EDGE, 1), UDim2.fromScale(1 - EDGE, 0), 180 },
			{ UDim2.fromScale(1, EDGE), UDim2.fromScale(0, 0), 90 },
			{ UDim2.fromScale(1, EDGE), UDim2.fromScale(0, 1 - EDGE), 270 },
		}
	do
		edges[i] = Create.instance("Frame", {
			Name = "Edge",
			BorderSizePixel = 0,
			Size = side[1],
			Position = side[2],
			Parent = parent,
		}, {
			Create.instance("UIGradient", {
				Rotation = side[3],
				Transparency = NumberSequence.new(0.35, 1),
			}),
		})
	end
	return edges
end

local function refreshMarker(player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local marker = root:FindFirstChild("DownMarker")
	if not player:GetAttribute("Downed") then
		if marker then
			marker:Destroy()
		end
		return
	end
	if not marker then
		marker = Create.marker("DownMarker", root, Theme.Bad, 3, "Aid")
	end
	marker:FindFirstChild("Text").Text = `{shortName(player.DisplayName)} is down  {secondsLeft(player)}s`
end

function DangerController.start()
	local localPlayer = Players.LocalPlayer
	local overlay = Create.screen("DangerEdges", Theme.Layer.World, Enum.ScreenInsets.None)
	overlay.Enabled = false
	local edges = buildEdges(overlay)

	local gui = Create.screen("Danger", Theme.Layer.Danger, Enum.ScreenInsets.DeviceSafeInsets)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		Free = true,
		Active = false, -- nothing to press, so taps go through
		-- Under the clock, not in the middle: what they are running from is there.
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.fromOffset(340, 92),
		Parent = gui,
	})
	local line = panel:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color, line.Transparency, line.Thickness = Theme.Bad, 0.2, 2
	local icon = Icons.new("Warning", 38, Theme.Bad, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 15, 0.5, 0),
		Parent = panel,
	})
	local title = Create.label({
		Name = "Title",
		Style = "Title",
		TextColor3 = Theme.Bad,
		Position = UDim2.fromOffset(66, 10),
		Size = UDim2.new(1, -66 - 72, 0, 38),
		Parent = panel,
	})
	local detail = Create.label({
		Name = "Detail",
		Position = UDim2.fromOffset(66, 50),
		Size = UDim2.new(1, -66 - 6, 0, 26),
		Parent = panel,
	})
	local clock = Create.label({
		Name = "Seconds",
		Style = "Number",
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(66, 38),
		Parent = panel,
	})

	local function refresh()
		local isDown = localPlayer:GetAttribute("Downed") ~= nil
		local isHunted = localPlayer:GetAttribute("Hunted") == true
		local isInDanger = isDown or isHunted
		if isInDanger and not gui.Enabled then
			Motion.enter(panel, 0, -24)
		end
		gui.Enabled = isInDanger
		overlay.Enabled = isInDanger
		Focus.set("Danger", isInDanger)
		clock.Text = if isDown then `{secondsLeft(localPlayer)}s` else ""
		Icons.set(icon, if isDown then "Aid" else "Warning", Theme.Bad)
		for _, edge in edges do
			edge.BackgroundColor3 = if isDown then Color3.new(0, 0, 0) else Theme.Red
		end
		if isDown then
			title.Text = "You are down"
			detail.Text = if #Players:GetPlayers() > 1
				then "A teammate can help you up"
				else "You will come to in a moment"
		elseif isHunted then
			title.Text = "It sees you. Run!"
			detail.Text = "Get out of its sight. You are faster"
		end
		local danger = SharedState.get("Danger")
		SoundController.loop("Heartbeat", danger ~= nil and not isDown, if isHunted then 1.6 else 1)
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				refreshMarker(player)
			end
		end
	end

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	overlay.Parent = localPlayer.PlayerGui
	localPlayer:GetAttributeChangedSignal("Hunted"):Connect(refresh)
	localPlayer:GetAttributeChangedSignal("Downed"):Connect(refresh)
	task.spawn(function()
		while true do
			refresh()
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return DangerController
