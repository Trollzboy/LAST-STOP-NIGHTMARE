--[[
	Now and then a car passes on the new highway: two small lights far away, and a low rush. Nobody out there
	stops. The old road in front of the station stays empty, as docs/STORY.md says.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local Traffic = require(Shared.Logic.Traffic)
local SharedState = require(Shared.SharedState)
local Sounds = require(script.Parent.Parent.Audio.Sounds)
local EffectsController = require(script.Parent.EffectsController)
local ShiftClock = require(script.Parent.ShiftClock)

local LENGTH = 13 -- studs from its head lights to its tail lights
local WHITE, RED = Color3.fromRGB(255, 232, 196), Color3.fromRGB(150, 26, 20)

local HighwayController = {}

local lights: { BasePart }? = nil
local heard: number? = nil -- the last car that had its sound

local function build(): { BasePart }
	local folder = Instance.new("Folder")
	folder.Name = "HighwayCar"
	local list = {}
	for i, color in { WHITE, RED } do
		local part = Instance.new("Part")
		part.Name = if i == 1 then "Head" else "Tail"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = color
		part.Size = if i == 1 then Vector3.new(1.4, 1.2, 5) else Vector3.new(0.8, 0.9, 4.6)
		part.Parent = folder
		list[i] = part
	end
	folder.Parent = workspace
	return list
end

local function clear()
	if lights then
		(lights[1].Parent :: Instance):Destroy()
		lights = nil
	end
end

local function step()
	local highway = CollectionService:GetTagged(MapTags.Highway)[1]
	local car, along, way = Traffic.at(workspace:GetServerTimeNow(), ShiftClock.hour() or 0)
	-- When he is there nothing else is heard, and nothing takes the eye away.
	if not car or not highway or SharedState.get("Danger") then
		clear()
		return
	end
	local middle = highway.Position + Vector3.new(0, highway.Size.Y / 2 + 2.4, way * highway.Size.Z * 0.22)
	if heard ~= car then
		if along * way < -0.8 * highway.Size.X / 2 then -- not in the middle of its way
			Sounds.play("Highway", { at = middle })
		end
		heard = car
	end
	if not EffectsController.isMoving() then
		clear()
		return
	end
	lights = lights or build()
	for i, part in lights :: { BasePart } do
		part.CFrame = CFrame.new(middle + Vector3.new(along + way * LENGTH * (1.5 - i), 0, 0))
	end
end

function HighwayController.start()
	RunService.RenderStepped:Connect(step)
end

return HighwayController
