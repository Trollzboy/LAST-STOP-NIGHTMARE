--[[
	Where a hand goes to use a thing: a door by its lever, the generator by the switch on its panel, and anything
	else at the side that is nearest. Pure.
]]
local Handles = {}

--[[
	By the name of the prop, from the middle of its block: { x, y, z }. They fit the models in tools/props/rooms.py.
	TwoSides  the same on the other side, for things that are used from both
]]
local PLACES = {
	Door = { At = Vector3.new(1.75, -0.4, 0.4), TwoSides = true },
	RearDoor = { At = Vector3.new(1.4, -0.5, 0.43), Behind = Vector3.new(1.95, -0.45, -0.42) },
	Generator = { At = Vector3.new(0.82, -0.3, 2.2) },
}
local CHEST = 0.4 -- studs over the middle of a player's body: where hands like to work

-- `from` is where the player's root part is.
function Handles.localOf(size: Vector3, name: string?, from: Vector3): Vector3
	local place = name and PLACES[name]
	if place then
		local at = place.At
		if from.Z * at.Z < 0 then
			if place.TwoSides then
				return Vector3.new(at.X, at.Y, -at.Z)
			end
			return place.Behind or at
		end
		return at
	end
	local half = size / 2
	-- Never quite at an edge, where a hand would hold on to nothing.
	local function near(value: number, most: number): number
		return math.clamp(value, -most * 0.85, most * 0.85)
	end
	local at = Vector3.new(near(from.X, half.X), near(from.Y + CHEST, half.Y), near(from.Z, half.Z))
	-- On the side the player stands at
	local out = Vector3.new(math.abs(from.X) - half.X, 0, math.abs(from.Z) - half.Z)
	if out.X > out.Z then
		return Vector3.new(half.X * math.sign(from.X), at.Y, at.Z)
	end
	return Vector3.new(at.X, at.Y, half.Z * math.sign(from.Z))
end

function Handles.of(part: BasePart, from: Vector3): Vector3
	local place = part.CFrame:PointToObjectSpace(from)
	return part.CFrame * Handles.localOf(part.Size, part:GetAttribute("Prop"), place)
end

return Handles
