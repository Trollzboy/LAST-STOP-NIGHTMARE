--[[
	Sliding entrance doors. Parts tagged "AutoDoor" slide by their SlideOffset attribute (studs along the
	part's X axis) when anyone is close. They are never solid, so this is purely visual.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)

local CHECK_SECONDS = 0.2
local OPEN_RANGE = 9
local SLIDE = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local AutoDoorController = {}

local function isAnyoneNear(position: Vector3): boolean
	local function near(model: Instance?): boolean
		local root = model and model:FindFirstChild("HumanoidRootPart")
		return root ~= nil and (root.Position - position).Magnitude < OPEN_RANGE
	end
	for _, player in Players:GetPlayers() do
		if near(player.Character) then
			return true
		end
	end
	for _, tag in { RuntimeTags.Customer, RuntimeTags.Attendant, RuntimeTags.Creature } do
		for _, body in CollectionService:GetTagged(tag) do
			if near(body) then
				return true
			end
		end
	end
	return false
end

function AutoDoorController.start()
	local panels = {}
	local function add(part: BasePart)
		local closed = part.CFrame
		table.insert(panels, {
			part = part,
			closed = closed,
			opened = closed * CFrame.new(part:GetAttribute("SlideOffset") or 0, 0, 0),
			isOpen = false,
		})
	end
	for _, part in CollectionService:GetTagged(MapTags.AutoDoor) do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.AutoDoor):Connect(add)

	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for _, panel in panels do
				local shouldOpen = isAnyoneNear(panel.closed.Position)
				if shouldOpen ~= panel.isOpen then
					panel.isOpen = shouldOpen
					panel.part:SetAttribute("IsOpen", shouldOpen) -- only here, for what is heard through it
					local goal = { CFrame = if shouldOpen then panel.opened else panel.closed }
					TweenService:Create(panel.part, SLIDE, goal):Play()
				end
			end
		end
	end)
end

return AutoDoorController
