-- What this player can see, and who is about. For the quiet scares.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local RuntimeTags = require(Shared.Config.RuntimeTags)

local Sight = {}

local WIRE = { Fence = true, Gate = true }
local BESIDE_VIEW = 58 -- degrees from the middle: surely off the screen, however wide it is

local LIST_SECONDS = 5

-- What the eye goes through and a ray would not: panes, wire fences and the invisible edge of the map.
local clear: { Instance } = {}
local clearAt = -math.huge
local function seeThrough(): { Instance }
	if os.clock() - clearAt > LIST_SECONDS then
		clearAt = os.clock()
		clear = {}
		for _, tag in { MapTags.Window, MapTags.AutoDoor, MapTags.Boundary } do
			for _, part in CollectionService:GetTagged(tag) do
				table.insert(clear, part)
			end
		end
		for _, part in CollectionService:GetTagged(MapTags.Prop) do
			if WIRE[part:GetAttribute("Prop")] then
				table.insert(clear, part)
			end
		end
	end
	local all = table.clone(clear)
	table.insert(all, Players.LocalPlayer.Character :: any)
	return all
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

function Sight.eye(): Vector3
	return workspace.CurrentCamera.CFrame.Position
end

function Sight.distance(position: Vector3): number
	return (position - Sight.eye()).Magnitude
end

-- Degrees between the middle of the view and a position.
function Sight.angle(position: Vector3): number
	local camera = workspace.CurrentCamera.CFrame
	local way = position - camera.Position
	if way.Magnitude < 0.01 then
		return 0
	end
	return math.deg(math.acos(math.clamp(camera.LookVector:Dot(way.Unit), -1, 1)))
end

-- Whether nothing solid is in between. Trees in the distance and customers count as solid.
function Sight.isClear(position: Vector3): boolean
	ray.FilterDescendantsInstances = seeThrough()
	local eye = Sight.eye()
	return workspace:Raycast(eye, (position - eye) * 0.98, ray) == nil
end

-- Whether it could be on the screen now.
function Sight.sees(position: Vector3): boolean
	return Sight.angle(position) < BESIDE_VIEW and Sight.isClear(position)
end

local function rootOf(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Whether anyone else is near a position: customers, the crew, and him.
function Sight.isAnyoneNear(position: Vector3, reach: number): boolean
	for _, tag in { RuntimeTags.Customer, RuntimeTags.Attendant, RuntimeTags.Creature } do
		for _, model in CollectionService:GetTagged(tag) do
			local root = rootOf(model)
			if root and (root.Position - position).Magnitude < reach then
				return true
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local root = player ~= Players.LocalPlayer and rootOf(player.Character)
		if root and (root.Position - position).Magnitude < reach then
			return true
		end
	end
	return false
end

-- The parts of the map with the tag UneaseSpot for one kind.
function Sight.spots(kind: string): { BasePart }
	local list = {}
	for _, part in CollectionService:GetTagged(MapTags.UneaseSpot) do
		if part:GetAttribute("Kind") == kind then
			table.insert(list, part)
		end
	end
	return list
end

-- One of a list by chance, or nil.
function Sight.any<T>(list: { T }): T?
	return if #list > 0 then list[math.random(#list)] else nil
end

return Sight
