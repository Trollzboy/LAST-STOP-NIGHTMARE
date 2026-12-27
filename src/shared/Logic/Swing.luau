--[[
	How a door turns. It hangs on the edge of the face it opens towards, as a real one does: around its middle it would
	go through its own frame. It can open to both sides, so that it always opens away from whoever uses it. Pure.

	  size    of the leaf, offset: from its middle to the hinge along X, angle: how far it opens, in degrees
	  way     1 as the map says, -1 to the other side
]]
local Swing = {}

-- To which side of the leaf it opens: 1 towards its Z, -1 against it.
function Swing.side(offset: number, angle: number, way: number): number
	return math.sign(offset) * math.sign(angle) * way
end

-- Where the hinge is, seen from the middle of the shut leaf.
function Swing.hinge(size: Vector3, offset: number, angle: number, way: number): CFrame
	return CFrame.new(offset, 0, Swing.side(offset, angle, way) * size.Z / 2)
end

-- Where the leaf is after turning by `turn` radians, seen from where it is shut.
function Swing.at(hinge: CFrame, turn: number): CFrame
	return hinge * CFrame.Angles(0, turn, 0) * hinge:Inverse()
end

-- Which way it opens for somebody at `from`, seen from the shut leaf: away from them.
function Swing.awayFrom(offset: number, angle: number, from: Vector3): number
	return if from.Z * Swing.side(offset, angle, 1) > 0 then -1 else 1
end

return Swing
