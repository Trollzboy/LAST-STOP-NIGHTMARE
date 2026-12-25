--[[
	Which poses a body is in, and how far into each. Poses come and go smoothly and may overlap: someone can
	hold a box, look at their watch and be talking. See MotionConfig.Poses.
]]
local Layers = {}
Layers.__index = Layers

export type Layer = {
	name: string,
	pose: any,
	weight: number, -- 0 to 1, already smooth
	age: number,
	at: Vector3?, -- the thing being used, in the world
	isHeld: boolean,
	_through: number,
}

function Layers.new(poses: { [string]: any })
	return setmetatable({ poses = poses, list = {} :: { Layer } }, Layers)
end

function Layers:find(name: string): Layer?
	for _, layer in self.list do
		if layer.name == name then
			return layer
		end
	end
	return nil
end

function Layers:_get(name: string): Layer
	local layer = self:find(name)
	if not layer then
		local pose = assert(self.poses[name], `Unknown pose "{name}"`)
		layer = { name = name, pose = pose, weight = 0, age = 0, at = nil, isHeld = false, _through = 0 }
		table.insert(self.list, layer)
		table.sort(self.list, function(a: Layer, b: Layer)
			if a.pose.Order == b.pose.Order then
				return a.name < b.name
			end
			return a.pose.Order < b.pose.Order
		end)
	end
	return layer
end

-- Stays in a pose until release(). Safe to call in every frame.
function Layers:hold(name: string, at: Vector3?)
	local layer = self:_get(name)
	layer.isHeld = true
	layer.at = at
end

function Layers:release(name: string)
	local layer = self:find(name)
	if layer then
		layer.isHeld = false
	end
end

-- Holds a pose or releases it.
function Layers:set(name: string, isHeld: boolean, at: Vector3?)
	if isHeld then
		self:hold(name, at)
	else
		self:release(name)
	end
end

-- Plays a pose once. Again while it is still going makes it last longer, without a jump.
function Layers:play(name: string, at: Vector3?)
	local layer = self:_get(name)
	layer.age = layer._through * layer.pose.In
	layer.at = at
end

function Layers:clear()
	table.clear(self.list)
end

-- `isFrozen`: poses still come and go, but nothing in them moves.
function Layers:update(dt: number, isFrozen: boolean?)
	for i = #self.list, 1, -1 do
		local layer = self.list[i]
		local pose = layer.pose
		if not isFrozen or pose.Seconds then
			layer.age += dt
		end
		local isOn = layer.isHeld or (pose.Seconds ~= nil and layer.age < pose.Seconds - pose.Out)
		if isOn then
			layer._through = math.min(layer._through + dt / pose.In, 1)
		else
			layer._through = math.max(layer._through - dt / pose.Out, 0)
			if layer._through == 0 then
				table.remove(self.list, i)
			end
		end
		local t = layer._through
		layer.weight = t * t * (3 - 2 * t)
	end
end

return Layers
