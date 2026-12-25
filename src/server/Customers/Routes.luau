--[[
	The map's walking routes, read from "Waypoint", "CustomerSpawn" and "Shelf" parts. Whoever is not on a route
	gets to it, and from it to where they want to be, only where nothing solid is in between.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local ShelfLayout = require(Shared.Logic.ShelfLayout)
local WaypointGraph = require(Shared.Logic.WaypointGraph)

local Routes = {}

local HALF_WIDTH = 1.4 -- of somebody who walks, with room to cut a corner
local KNEES = 1.2 -- how high they are in the map. Everything that can be in the way is there

local graph
local walls: RaycastParams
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

	local solid = {}
	for _, part in workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			if not part:HasTag(MapTags.Boundary) and not part:HasTag(MapTags.Door) then
				table.insert(solid, part)
			end
		end
	end
	walls = RaycastParams.new()
	walls.FilterType = Enum.RaycastFilterType.Include
	walls.FilterDescendantsInstances = solid
end

function Routes.position(waypointId: string): Vector3
	return graph.positions[waypointId]
end

-- Whether somebody can walk from one place to the other in a straight line.
function Routes.isClear(from: Vector3, to: Vector3): boolean
	local start = Vector3.new(from.X, KNEES, from.Z)
	local line = Vector3.new(to.X, KNEES, to.Z) - start
	if line.Magnitude < 0.1 then
		return true
	end
	local side = Vector3.new(-line.Z, 0, line.X).Unit * HALF_WIDTH
	for _, offset in { Vector3.zero, side, -side } do
		if workspace:Raycast(start + offset, line, walls) then
			return false
		end
	end
	return true
end

-- The nearest waypoint that can be walked to. Not simply the nearest: that can be behind a shelf.
function Routes.nearest(position: Vector3): string
	return graph:nearest(position, function(other: Vector3): boolean
		return Routes.isClear(position, other)
	end)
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

-- The points to walk through from anywhere to anywhere, ending there.
function Routes.way(from: Vector3, to: Vector3): { Vector3 }
	if Routes.isClear(from, to) then
		return { to }
	end
	local points = Routes.between(from, Routes.nearest(to))
	-- Not first back to a waypoint behind them, and not past where they want to be.
	if #points > 1 and Routes.isClear(from, points[2]) then
		table.remove(points, 1)
	end
	if #points > 1 and Routes.isClear(points[#points - 1], to) then
		table.remove(points)
	end
	table.insert(points, to)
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
