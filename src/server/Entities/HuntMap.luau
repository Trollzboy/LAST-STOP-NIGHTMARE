--[[
	Where the Attendant can walk and what it can see. Built from invisible parts tagged "HuntNode":
	two nodes are linked when nothing solid is between them. Add a node in Studio and it is used.
	Shut doors do not break a link, because the Attendant can open them.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local WaypointGraph = require(Shared.Logic.WaypointGraph)

local LONGEST_LINK = 45
local HALF_WIDTH = 1.1 -- of the body, for walking past things
local KNEES = Vector3.new(0, -2, 0) -- below the height it walks at. A pile of pallets is lower than that
local SEE_THROUGH = 0.3 -- parts more transparent than this do not block sight

local HuntMap = {}

local graph
local walkHeight: number
local walls: RaycastParams -- what stops it walking
local blinds: RaycastParams -- what stops it seeing

local function only(parts: { BasePart }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	return params
end

local function flat(position: Vector3): Vector3
	return Vector3.new(position.X, walkHeight, position.Z)
end

local function isClear(from: Vector3, to: Vector3): boolean
	local line = to - from
	if line.Magnitude < 0.1 then
		return true
	end
	local side = Vector3.new(-line.Z, 0, line.X).Unit * HALF_WIDTH
	for _, offset in { Vector3.zero, side, -side } do
		if
			workspace:Raycast(from + offset, line, walls)
			or workspace:Raycast(from + offset + KNEES, line, walls)
		then
			return false
		end
	end
	return true
end

-- Done once, the first time it is needed.
local function build()
	if graph then
		return
	end
	local solid, opaque = {}, {}
	for _, part in workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not part:HasTag(MapTags.Boundary) then
			if not part:HasTag(MapTags.Door) then
				table.insert(solid, part)
			end
			if part.Transparency < SEE_THROUGH then
				table.insert(opaque, part)
			end
		end
	end
	walls, blinds = only(solid), only(opaque)

	local parts = CollectionService:GetTagged(MapTags.HuntNode)
	walkHeight = parts[1].Position.Y
	local nodes = {}
	for i, part in parts do
		local links = {}
		for j = 1, i - 1 do
			local gap = (parts[j].Position - part.Position).Magnitude
			if gap <= LONGEST_LINK and isClear(flat(part.Position), flat(parts[j].Position)) then
				table.insert(links, tostring(j))
			end
		end
		nodes[tostring(i)] = { position = part.Position, links = table.concat(links, ",") }
	end
	graph = WaypointGraph.new(nodes)
end

function HuntMap.canWalk(from: Vector3, to: Vector3): boolean
	build()
	return isClear(flat(from), flat(to))
end

function HuntMap.canSee(eye: Vector3, target: Vector3): boolean
	build()
	return workspace:Raycast(eye, target - eye, blinds) == nil
end

-- The ground under a point.
function HuntMap.floor(position: Vector3): Vector3
	build()
	local hit = workspace:Raycast(position, Vector3.new(0, -20, 0), blinds)
	return if hit then hit.Position else position
end

-- The closest node it can walk straight to from here.
local function nodeFrom(position: Vector3): string
	local best, bestDistance = nil, math.huge
	for id, node in graph.positions do
		local distance = (flat(node) - flat(position)).Magnitude
		if distance < bestDistance and isClear(flat(position), flat(node)) then
			best, bestDistance = id, distance
		end
	end
	return best or graph:nearest(position)
end

-- The points to walk through to get from one place to another.
function HuntMap.route(from: Vector3, to: Vector3): { Vector3 }
	build()
	if HuntMap.canWalk(from, to) then
		return { to }
	end
	local last = nodeFrom(to)
	local points = {}
	for _, id in graph:path(nodeFrom(from), last) do
		table.insert(points, graph.positions[id])
	end
	if isClear(flat(graph.positions[last]), flat(to)) then
		table.insert(points, to)
	end
	-- Not to the closest node first if a later one can be reached from here: it may lie behind them, and whoever plans
	-- a new way every moment would go back to it again and again, and never arrive.
	while points[2] and isClear(flat(from), flat(points[2])) do
		table.remove(points, 1)
	end
	return points
end

-- A random node, more often one near `towards`.
function HuntMap.wander(towards: Vector3?): Vector3
	build()
	local parts = CollectionService:GetTagged(MapTags.HuntNode)
	local best, bestDistance = nil, math.huge
	for _ = 1, if towards then 3 else 1 do
		local position = parts[math.random(#parts)].Position
		local distance = if towards then (position - towards).Magnitude else 0
		if distance < bestDistance then
			best, bestDistance = position, distance
		end
	end
	return best
end

return HuntMap
