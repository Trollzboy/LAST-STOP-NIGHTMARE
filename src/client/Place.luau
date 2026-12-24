--[[
	Which place the camera is in, from the boxes in the map with the tag LightZone. The camera counts, not the
	character, so a security camera and the title's shots have the look of the place they show.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local LookConfig = require(Shared.Config.LookConfig)
local MapTags = require(Shared.Config.MapTags)
local Look = require(Shared.Logic.Look)

local Place = {}

local boxes: { Look.Box } = {}
local weights: { [string]: number } = {}
local main: string = Look.Outside
local lastAt: Vector3? = nil
local version = 0

local A_STEP = 0.2 -- studs. Less than this changes nothing worth working out

local function readBoxes()
	boxes, lastAt = {}, nil
	version += 1
	for _, part in CollectionService:GetTagged(MapTags.LightZone) do
		table.insert(boxes, { place = part:GetAttribute("Place"), at = part.CFrame, half = part.Size / 2 })
	end
end

-- Returns whether the camera has moved enough to look again.
function Place.update(): boolean
	local camera = workspace.CurrentCamera
	local at = camera and camera.CFrame.Position
	if not at or (lastAt and (at - lastAt).Magnitude < A_STEP) then
		return false
	end
	lastAt = at
	weights = Look.places(boxes, at, LookConfig.SoftEdge)
	main = Look.main(weights, main)
	return true
end

-- How much of each place we are in. See Look.places.
function Place.weights(): { [string]: number }
	return weights
end

function Place.main(): string
	return main
end

-- The same for any other position, such as where the player's ears are.
function Place.around(position: Vector3): { [string]: number }
	return Look.places(boxes, position, LookConfig.SoftEdge)
end

-- The one place a position is in. `current` is where it was before, if it moves.
function Place.of(position: Vector3, current: string?): string
	return Look.main(Look.places(boxes, position, LookConfig.SoftEdge), current or Look.Outside)
end

-- Another number whenever the boxes have changed, for those who keep what they found out with Place.of.
function Place.version(): number
	return version
end

function Place.start()
	CollectionService:GetInstanceAddedSignal(MapTags.LightZone):Connect(readBoxes)
	CollectionService:GetInstanceRemovedSignal(MapTags.LightZone):Connect(readBoxes)
	readBoxes()
end

return Place
