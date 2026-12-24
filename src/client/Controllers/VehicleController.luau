-- Moves cars smoothly along their lanes. The server only says when each leg started and how long it takes.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local RuntimeTags = require(Shared.Config.RuntimeTags)
local LanePath = require(Shared.Logic.LanePath)
local VehicleLanes = require(Shared.VehicleLanes)

local VehicleController = {}

-- Cars that are moving.
local moving: { [Model]: boolean } = {}

local function watch(model: Model)
	local function legChanged()
		moving[model] = true
	end
	model:GetAttributeChangedSignal("LegStartedAt"):Connect(legChanged)
	legChanged()
end

local function step()
	local now = workspace:GetServerTimeNow()
	for model in moving do
		local leg, startedAt = model:GetAttribute("Leg"), model:GetAttribute("LegStartedAt")
		local duration = model:GetAttribute("LegDuration")
		-- PrimaryPart is missing until the car has fully loaded.
		if not leg or not startedAt or not duration or not model.PrimaryPart then
			continue
		end
		local path = VehicleLanes.get(model:GetAttribute("Lane"))[leg]
		local t = (now - startedAt) / duration
		local position, forward = path:at(LanePath.ease(leg, t) * path.length)
		model:PivotTo(CFrame.lookAt(position, position + forward))
		if t >= 1 then
			moving[model] = nil
		end
	end
end

function VehicleController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Vehicle):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(RuntimeTags.Vehicle):Connect(function(model)
		moving[model] = nil
	end)
	for _, model in CollectionService:GetTagged(RuntimeTags.Vehicle) do
		watch(model)
	end
	RunService.RenderStepped:Connect(step)
end

return VehicleController
