-- Reads the map's "VehicleNode" markers. Used by the server (timing) and clients (drawing).
local CollectionService = game:GetService("CollectionService")

local MapTags = require(script.Parent.Config.MapTags)
local LanePath = require(script.Parent.Logic.LanePath)

local VehicleLanes = {}

local cache = {}

-- The drive from the road to the pump, and from the pump back to the road.
function VehicleLanes.get(pumpId: number)
	if cache[pumpId] then
		return cache[pumpId]
	end
	local nodes = {}
	for _, node in CollectionService:GetTagged(MapTags.VehicleNode) do
		if node:GetAttribute("PumpId") == pumpId then
			table.insert(nodes, node)
		end
	end
	table.sort(nodes, function(a, b)
		return a:GetAttribute("Order") < b:GetAttribute("Order")
	end)
	local arriving, leaving = {}, {}
	local stopped = false
	for _, node in nodes do
		if not stopped then
			table.insert(arriving, node.Position)
		end
		stopped = stopped or node:GetAttribute("Stop") == true
		if stopped then
			table.insert(leaving, node.Position)
		end
	end
	assert(stopped, `The lane for pump {pumpId} has no node with Stop = true`)
	cache[pumpId] = { Arriving = LanePath.new(arriving), Leaving = LanePath.new(leaving) }
	return cache[pumpId]
end

return VehicleLanes
