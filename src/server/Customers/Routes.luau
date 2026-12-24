-- The map's walking routes, read from "Waypoint", "CustomerSpawn" and "Shelf" parts.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local ShelfLayout = require(Shared.Logic.ShelfLayout)
local WaypointGraph = require(Shared.Logic.WaypointGraph)

local Routes = {}

local graph
local spawnIds: { string } = {}

function Routes.start()
	local nodes = {}
	for _, part in CollectionService:GetTagged(MapTags.Waypoint) do
		nodes[part:GetAttribute("WaypointId")] =
			{ position = part.Position, links = part:GetAttribute("Links") or "" }
	end
	graph = WaypointGraph.new(nodes)
	for _, part in CollectionService:GetTagged(MapTags.CustomerSpawn) do
		table.insert(spawnIds, part:GetAttribute("WaypointId"))
	end
	assert(#spawnIds > 0, "The map has no customer spawns")
end

function Routes.position(waypointId: string): Vector3
	return graph.positions[waypointId]
end

function Routes.nearest(position: Vector3): string
	return graph:nearest(position)
end

function Routes.randomSpawn(): string
	return spawnIds[math.random(#spawnIds)]
end

-- The points to walk through from anywhere to a waypoint.
function Routes.between(from: Vector3, waypointId: string): { Vector3 }
	local points = {}
	for _, id in graph:path(graph:nearest(from), waypointId) do
		table.insert(points, graph.positions[id])
	end
	return points
end

-- Where to stand to take something from a display, shifted a little so customers do not overlap.
function Routes.browsingSpot(display: BasePart, height: number): Vector3
	local x, z =
		ShelfLayout.standing(display.Size.X, display.Size.Z, display:GetAttribute("Facing"), math.random)
	local spot = display.CFrame:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(spot.X, height, spot.Z)
end

return Routes
