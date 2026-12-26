--[[
	Smoke from under the hood of a car without oil, so that everybody sees what is wrong with it. For looks only. That it
	leans over a flat tire, and that its lights are weak without a battery, comes from the server: see Vehicle.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local EffectConfig = require(Shared.Config.EffectConfig)
local RuntimeTags = require(Shared.Config.RuntimeTags)

local HOOD = Vector3.new(0, 1, -5) -- from the middle of the car

local RepairController = {}

local function watch(car: Instance)
	local mount: Attachment? = nil
	local function refresh()
		local smokes = car:GetAttribute("Fault") == "Oil"
		local chassis = (car :: Model).PrimaryPart
		if smokes and not mount and chassis then
			local place = Instance.new("Attachment")
			place.Name, place.Position = "Hood", HOOD
			local emitter = Instance.new("ParticleEmitter")
			for property, value in EffectConfig.Emitters.HoodSmoke do
				(emitter :: any)[property] = value
			end
			emitter.Parent = place
			place.Parent = chassis
			mount = place
		elseif not smokes and mount then
			-- What is in the air already drifts away.
			(mount:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter).Enabled = false
		end
	end
	car:GetAttributeChangedSignal("Fault"):Connect(refresh)
	car:GetPropertyChangedSignal("PrimaryPart"):Connect(refresh) -- it can arrive after the car
	refresh()
end

function RepairController.start()
	CollectionService:GetInstanceAddedSignal(RuntimeTags.Vehicle):Connect(watch)
	for _, car in CollectionService:GetTagged(RuntimeTags.Vehicle) do
		watch(car)
	end
end

return RepairController
