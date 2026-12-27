--[[
	A way on foot: straight pieces, one after another, each with the server time it begins. The server tells it, and
	every device draws it by itself, so nobody walks in jerks because of the network. Pure.

	All pieces go in one value. As several values some could be lost: of two changes within a frame Roblox may send
	only the last.
]]
local Legs = {}

export type Leg = { from: Vector3, to: Vector3, at: number, seconds: number }

--[[
	Seconds. A person does not turn on one spot from one line to the next. Their place is the middle of where they
	would be a little earlier and a little later, so they cut the corner, and start and stop softly. It is why a way
	begins SOFT seconds after it is told, and is over SOFT seconds after its last piece.
]]
Legs.Soft = 0.3
local SAMPLES = 4 -- to each side
local TOO_SHORT = 0.05 -- studs

local FLAT = Vector3.new(1, 0, 1)

-- The pieces from a place through these points.
function Legs.along(from: Vector3, points: { Vector3 }, at: number, speed: number): { Leg }
	local legs: { Leg } = {}
	for _, to in points do
		local distance = ((to - from) * FLAT).Magnitude
		if distance > TOO_SHORT then
			local seconds = distance / speed
			table.insert(legs, { from = from, to = to, at = at, seconds = seconds })
			from, at = to, at + seconds
		end
	end
	return legs
end

function Legs.pack(legs: { Leg }): string
	local rows = {}
	for i, leg in legs do
		local a, b = leg.from, leg.to
		rows[i] = string.format(
			"%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f",
			leg.at,
			leg.seconds,
			a.X,
			a.Y,
			a.Z,
			b.X,
			b.Y,
			b.Z
		)
	end
	return table.concat(rows, ";")
end

function Legs.read(text: string?): { Leg }
	local legs: { Leg } = {}
	for row in (text or ""):gmatch("[^;]+") do
		local n = {}
		for number in row:gmatch("[^,]+") do
			table.insert(n, tonumber(number) or 0)
		end
		if #n == 8 then
			table.insert(legs, {
				at = n[1],
				seconds = n[2],
				from = Vector3.new(n[3], n[4], n[5]),
				to = Vector3.new(n[6], n[7], n[8]),
			})
		end
	end
	return legs
end

-- Exactly on the line. Before it begins: at its start. After: at its end.
function Legs.place(legs: { Leg }, now: number): Vector3
	local leg = legs[1]
	for _, other in legs do
		if other.at > now then
			break
		end
		leg = other
	end
	return leg.from:Lerp(leg.to, math.clamp((now - leg.at) / math.max(leg.seconds, 1e-3), 0, 1))
end

-- As a person walks it: where they are, and the way they go (almost zero while they stand).
function Legs.soft(legs: { Leg }, now: number): (Vector3, Vector3)
	local sum = Vector3.zero
	for i = -SAMPLES, SAMPLES do
		sum += Legs.place(legs, now + Legs.Soft * i / SAMPLES)
	end
	local way = Legs.place(legs, now + Legs.Soft) - Legs.place(legs, now - Legs.Soft)
	return sum / (2 * SAMPLES + 1), way * FLAT
end

-- The same way, but only until this time.
function Legs.cut(legs: { Leg }, now: number): { Leg }
	local short: { Leg } = {}
	for _, leg in legs do
		if leg.at + leg.seconds <= now then
			table.insert(short, leg)
		elseif leg.at < now then
			local seconds = now - leg.at
			local to = leg.from:Lerp(leg.to, seconds / leg.seconds)
			table.insert(short, { from = leg.from, to = to, at = leg.at, seconds = seconds })
		end
	end
	return short
end

-- When the last piece ends.
function Legs.ends(legs: { Leg }): number
	local last = legs[#legs]
	return if last then last.at + last.seconds else -math.huge
end

return Legs
