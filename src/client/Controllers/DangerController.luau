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
local Responsive = require(UI.Responsive)
local Theme = require(UI.Theme)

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
		marker = Create.instance("BillboardGui", {
			Name = "DownMarker",
			Adornee = root,
			AlwaysOnTop = true, -- seen through walls, so teammates can find them
			Size = UDim2.fromOffset(190, 44),
			StudsOffsetWorldSpace = Vector3.new(0, 3, 0),
			Parent = root,
		})
		Create.label({
			Name = "Text",
			FontFace = Theme.FontBold,
			TextColor3 = Theme.Bad,
			TextSize = 16,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			Parent = marker,
		})
	end
	marker:FindFirstChild("Text").Text = `{player.DisplayName} is down  {secondsLeft(player)}s`
end

function DangerController.start()
	local localPlayer = Players.LocalPlayer
	local overlay = Create.screen("DangerEdges", 0)
	overlay.IgnoreGuiInset = true
	overlay.Enabled = false
	local edges = buildEdges(overlay)

	local gui, scale = Create.screen("Danger", 6)
	gui.Enabled = false
	local panel = Create.panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(420, 0),
		Parent = gui,
	})
	local title = Create.label({
		Name = "Title",
		LayoutOrder = 1,
		FontFace = Theme.FontBold,
		TextColor3 = Theme.Bad,
		TextSize = 30,
		Size = UDim2.new(1, 0, 0, 36),
		Parent = panel,
	})
	local detail = Create.label({ Name = "Detail", LayoutOrder = 2, Parent = panel })

	local function refresh()
		local isDown = localPlayer:GetAttribute("Downed") ~= nil
		local isHunted = localPlayer:GetAttribute("Hunted") == true
		gui.Enabled = isDown or isHunted
		overlay.Enabled = gui.Enabled
		for _, edge in edges do
			edge.BackgroundColor3 = if isDown then Color3.new(0, 0, 0) else Theme.Bad
		end
		if isDown then
			title.Text = `You are down  {secondsLeft(localPlayer)}s`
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

	Responsive.track(scale)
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
