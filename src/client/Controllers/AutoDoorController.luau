--[[
	Sliding entrance doors. Parts tagged "AutoDoor" slide by their SlideOffset attribute (studs along the
	part's X axis) when anyone is close. They are never solid, so this is purely visual.

	They open for whoever comes near and shut when everybody is a little further away, and not sooner than STAYS: a door
	that changes its mind all the time looks broken.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)

local CHECK_SECONDS = 0.1
local OPEN_RANGE, SHUT_RANGE = 9, 11.5
local STAYS = 1.4 -- seconds
local SPEED = 7.5 -- how quickly it slides. It slows down before it is there
local DONE = 1e-3

local AutoDoorController = {}

type Panel = {
	part: BasePart,
	closed: CFrame,
	slide: number, -- studs
	at: number, -- as it is drawn: 0 shut, 1 open
	speed: number,
	isOpen: boolean,
	changedAt: number,
}
local panels: { [BasePart]: Panel } = {}

local function isAnyoneNear(position: Vector3, range: number): boolean
	local function near(model: Instance?): boolean
		local root = model and model:FindFirstChild("HumanoidRootPart")
		return root ~= nil and (root.Position - position).Magnitude < range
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

-- Before the props are drawn, which follow the doors: otherwise the frame would run after the glass.
local function step(dt: number)
	dt = math.min(dt, 0.1)
	for part, panel in panels do
		local goal = if panel.isOpen then 1 else 0
		if panel.at == goal and panel.speed == 0 then
			continue
		end
		-- As a spring that never goes past its end.
		local gap = panel.at - goal
		local push = panel.speed + SPEED * gap
		local fall = math.exp(-SPEED * dt)
		panel.at = goal + (gap + push * dt) * fall
		panel.speed = (panel.speed - SPEED * push * dt) * fall
		if math.abs(panel.at - goal) < DONE and math.abs(panel.speed) < DONE * 10 then
			panel.at, panel.speed = goal, 0
		end
		part.CFrame = panel.closed * CFrame.new(panel.slide * panel.at, 0, 0)
	end
end

local function add(part: BasePart)
	panels[part] = panels[part]
		or {
			part = part,
			closed = part.CFrame,
			slide = part:GetAttribute("SlideOffset") or 0,
			at = 0,
			speed = 0,
			isOpen = false,
			changedAt = -math.huge,
		}
end

function AutoDoorController.start()
	for _, part in CollectionService:GetTagged(MapTags.AutoDoor) do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal(MapTags.AutoDoor):Connect(add)
	CollectionService:GetInstanceRemovedSignal(MapTags.AutoDoor):Connect(function(part)
		panels[part] = nil -- it comes back shut
	end)
	RunService.RenderStepped:Connect(step)

	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for part, panel in panels do
				local isNear =
					isAnyoneNear(panel.closed.Position, if panel.isOpen then SHUT_RANGE else OPEN_RANGE)
				if isNear ~= panel.isOpen and (isNear or os.clock() - panel.changedAt > STAYS) then
					panel.isOpen, panel.changedAt = isNear, os.clock()
					part:SetAttribute("IsOpen", isNear) -- only here, for what is heard through it
				end
			end
		end
	end)
end

return AutoDoorController
