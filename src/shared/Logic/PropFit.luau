--[[
	Works out how an imported model was turned and scaled, from where its pieces ended up. Pure.
	Studio's Importer has settings for units and for which way is up. This way none of them matter.
]]
local PropFit = {}

-- at: where a piece lay in the exported file. seen: where it is now. Both are the middle of the piece.
export type Pair = { at: Vector3, seen: Vector3 }
export type Fit = {
	scale: number, -- studs in the import for each stud there should be
	turn: CFrame, -- rotation from the exported file to the import
	miss: number, -- the furthest any piece is from where this puts it, as a share of the whole model
}

local function axes(a: Vector3, b: Vector3, c: Vector3): CFrame
	local x = (b - a).Unit
	local z = x:Cross(c - a).Unit
	return CFrame.fromMatrix(Vector3.zero, x, z:Cross(x), z)
end

-- Returns nil if there are too few pieces to tell.
function PropFit.fit(pairs: { Pair }): Fit?
	local a = pairs[1]
	if not a then
		return nil
	end
	-- The piece furthest from the first, then the one furthest off the line between them.
	local b, c, reach, off = a, a, 0, 0
	for _, pair in pairs do
		local far = (pair.at - a.at).Magnitude
		if far > reach then
			b, reach = pair, far
		end
	end
	for _, pair in pairs do
		local side = (b.at - a.at):Cross(pair.at - a.at).Magnitude
		if side > off then
			c, off = pair, side
		end
	end
	local spread = (b.seen - a.seen).Magnitude
	if off < 0.01 or spread < 1e-4 or (b.seen - a.seen):Cross(c.seen - a.seen).Magnitude < 1e-6 then
		return nil
	end
	local scale = spread / reach
	local turn = axes(a.seen, b.seen, c.seen) * axes(a.at, b.at, c.at):Inverse()
	local miss = 0
	for _, pair in pairs do
		local expected = a.seen + turn:VectorToWorldSpace(pair.at - a.at) * scale
		miss = math.max(miss, (expected - pair.seen).Magnitude / (reach * scale))
	end
	return { scale = scale, turn = turn, miss = miss }
end

-- A box's size along the model's own axes, when the box is turned by `turn` inside it.
function PropFit.bounds(size: Vector3, turn: CFrame): Vector3
	local x, y, z = turn.RightVector * size.X, turn.UpVector * size.Y, turn.LookVector * size.Z
	return Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	)
end

-- Stretches such a box by `scale` along the model's axes. Exact while `turn` is made of right angles.
function PropFit.stretch(size: Vector3, turn: CFrame, scale: Vector3): Vector3
	return Vector3.new(
		size.X * (turn.RightVector * scale).Magnitude,
		size.Y * (turn.UpVector * scale).Magnitude,
		size.Z * (turn.LookVector * scale).Magnitude
	)
end

return PropFit
