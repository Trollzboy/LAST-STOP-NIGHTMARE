--[[
	Bends an arm or a leg so that its end is at a given place: two bones with one hinge between them.
	Everything is in the space of the body. An unbent limb hangs straight down.
]]
local Limb = {}

local STRAIGHTEST = 0.998 -- of its full length. A perfectly straight limb would snap when it bends again
-- Close to its full length, a tiny change of distance bends the limb a lot, and it would seem to snap. So the
-- last bit of its length is given out slowly, and the end stays a hair short of a place that is far away.
local EASE = 0.07
local UP = Vector3.yAxis

-- The turn of a bone that points along `along`, with its hinge along `hinge`.
local function boneTurn(along: Vector3, hinge: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, hinge, -along, along:Cross(hinge))
end

-- `right`, made square to `along`. If they are the same, up or down takes over.
local function hingeFor(along: Vector3, right: Vector3): Vector3
	local side = along:Dot(right)
	local hinge = right - along * side
	if hinge.Magnitude < 0.02 then
		return if side > 0 then UP else -UP
	end
	return hinge.Unit
end

--[[
	from    where the limb starts, to: where its end should be
	upper, lower  the lengths of the two bones
	aside   how far the upper bone starts beside its joint, along the hinge. Shoulders have this, hips do not
	right   roughly which way the hinge should point: to the right of the body
	bend    1 to bend forward, like a knee; -1 to bend back, like an elbow
	ease    how much of its length is given out slowly, if not EASE. Little of it: stiff, and straight
	Returns how both bones are turned. If the place is out of reach, the limb points at it.
]]
function Limb.solve(
	from: Vector3,
	to: Vector3,
	upper: number,
	lower: number,
	aside: number,
	right: Vector3,
	bend: number,
	ease: number?
): (CFrame, CFrame)
	local gap = to - from
	local far = gap.Magnitude
	local hinge, along, distance = right, -UP, 0
	if far > 1e-4 then
		-- The hinge is square to the limb, and the limb starts `aside` along it: that fixes its angle to the gap.
		local way = gap / far
		local cosine = math.clamp(aside / far, -0.98, 0.98)
		hinge = way * cosine + hingeFor(way, right) * math.sqrt(1 - cosine * cosine)
		local rest = gap - hinge * aside
		rest -= hinge * rest:Dot(hinge) -- only for a place closer than the shoulder is wide
		distance = rest.Magnitude
		along = if distance > 1e-4 then rest / distance else hingeFor(hinge, -UP)
	end
	local length = upper + lower
	local slow = ease or EASE
	local free = length * (1 - slow)
	if distance > free then
		distance = free + length * slow * (1 - math.exp((free - distance) / (length * slow)))
	end
	distance = math.clamp(distance, math.abs(upper - lower) + 0.01, length * STRAIGHTEST)
	local cosine = (upper * upper + distance * distance - lower * lower) / (2 * upper * distance)
	cosine = math.clamp(cosine, -1, 1)
	local forward = hinge:Cross(along)
	local upperAlong = along * cosine + forward * (bend * math.sqrt(1 - cosine * cosine))
	local lowerAlong = (along * distance - upperAlong * upper).Unit
	return boneTurn(upperAlong, hinge), boneTurn(lowerAlong, hinge)
end

return Limb
