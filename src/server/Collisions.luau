--[[
	Collision groups. Customers pass through players, each other and the map edge,
	so nobody can block a customer, by accident or on purpose.
]]
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)

local Collisions = {}

function Collisions.start()
	for _, group in { "Players", "Customers", "Boundary" } do
		PhysicsService:RegisterCollisionGroup(group)
	end
	for _, group in { "Players", "Customers", "Boundary" } do
		PhysicsService:CollisionGroupSetCollidable("Customers", group, false)
	end
	for _, part in CollectionService:GetTagged(MapTags.Boundary) do
		part.CollisionGroup = "Boundary"
	end
end

-- Puts a whole character in a group, including parts that load later.
function Collisions.apply(model: Model, group: string)
	local function set(instance: Instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = group
		end
	end
	for _, descendant in model:GetDescendants() do
		set(descendant)
	end
	model.DescendantAdded:Connect(set)
end

return Collisions
