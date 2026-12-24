-- Shortest routes between named points. Pure: positions only need `-` and `.Magnitude`.
local WaypointGraph = {}
WaypointGraph.__index = WaypointGraph

-- nodes: { [id] = { position, links = "OtherId,AnotherId" } }. Links apply in both directions.
function WaypointGraph.new(nodes: { [string]: { position: Vector3, links: string } })
	local self = setmetatable({ positions = {}, _links = {} }, WaypointGraph)
	for id, node in nodes do
		self.positions[id] = node.position
		self._links[id] = {}
	end
	for id, node in nodes do
		for other in string.gmatch(node.links, "[^,%s]+") do
			assert(nodes[other], `Waypoint {id} links to unknown waypoint {other}`)
			self._links[id][other] = true
			self._links[other][id] = true
		end
	end
	return self
end

function WaypointGraph:nearest(position: Vector3): string
	local best, bestDistance = nil, math.huge
	for id, other in self.positions do
		local distance = (other - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = id, distance
		end
	end
	return assert(best, "The map has no waypoints")
end

-- The ids from `from` to `to`, including both.
function WaypointGraph:path(from: string, to: string): { string }
	local distance = { [from] = 0 }
	local previous, done = {}, {}
	while not done[to] do
		local current, currentDistance = nil, math.huge
		for id, d in distance do
			if not done[id] and d < currentDistance then
				current, currentDistance = id, d
			end
		end
		assert(current, `No route from {from} to {to}`)
		done[current] = true
		for other in self._links[current] do
			local d = currentDistance + (self.positions[other] - self.positions[current]).Magnitude
			if d < (distance[other] or math.huge) then
				distance[other] = d
				previous[other] = current
			end
		end
	end
	local path = { to }
	while path[1] ~= from do
		table.insert(path, 1, previous[path[1]])
	end
	return path
end

return WaypointGraph
