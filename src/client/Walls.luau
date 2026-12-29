--[[
	Looks for the solid parts of the map, and nothing else, on a line.
	The map may reach a player after the scripts have started, so it is looked up when it is needed, never before.
]]
local Walls = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
local known: Instance? = nil

-- Nothing while the map is not there yet.
function Walls.hit(from: Vector3, way: Vector3): RaycastResult?
	local map = workspace:FindFirstChild("Map")
	if not map then
		return nil
	end
	if map ~= known then
		known = map
		params.FilterDescendantsInstances = { map }
	end
	return workspace:Raycast(from, way, params)
end

return Walls
