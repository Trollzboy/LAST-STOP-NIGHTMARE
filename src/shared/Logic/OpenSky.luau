--[[
	Where it can rain: a square on the ground without the roofs in it, as rectangles. Pure.
	Roofs are upright boxes seen from above. A turned roof counts as the rectangle around it.
]]
local OpenSky = {}

export type Area = { x0: number, x1: number, z0: number, z1: number }

local TOO_THIN = 0.5 -- studs

-- The rectangle under a part.
function OpenSky.under(at: CFrame, size: Vector3): Area
	local right, up, back = at.RightVector * size.X, at.UpVector * size.Y, at.LookVector * size.Z
	local halfX = (math.abs(right.X) + math.abs(up.X) + math.abs(back.X)) / 2
	local halfZ = (math.abs(right.Z) + math.abs(up.Z) + math.abs(back.Z)) / 2
	local middle = at.Position
	return { x0 = middle.X - halfX, x1 = middle.X + halfX, z0 = middle.Z - halfZ, z1 = middle.Z + halfZ }
end

function OpenSky.size(area: Area): number
	return (area.x1 - area.x0) * (area.z1 - area.z0)
end

function OpenSky.covers(roofs: { Area }, x: number, z: number): boolean
	for _, roof in roofs do
		if x > roof.x0 and x < roof.x1 and z > roof.z0 and z < roof.z1 then
			return true
		end
	end
	return false
end

local function keep(list: { Area }, x0: number, x1: number, z0: number, z1: number)
	if x1 - x0 > TOO_THIN and z1 - z0 > TOO_THIN then
		table.insert(list, { x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
end

-- What is left of `area` without the roofs. The rectangles never overlap.
function OpenSky.cut(area: Area, roofs: { Area }): { Area }
	local open = { area }
	for _, roof in roofs do
		local left = {}
		for _, piece in open do
			if roof.x1 <= piece.x0 or roof.x0 >= piece.x1 or roof.z1 <= piece.z0 or roof.z0 >= piece.z1 then
				table.insert(left, piece)
				continue
			end
			local z0, z1 = math.max(piece.z0, roof.z0), math.min(piece.z1, roof.z1)
			keep(left, piece.x0, piece.x1, piece.z0, z0)
			keep(left, piece.x0, piece.x1, z1, piece.z1)
			keep(left, piece.x0, math.max(piece.x0, roof.x0), z0, z1)
			keep(left, math.min(piece.x1, roof.x1), piece.x1, z0, z1)
		end
		open = left
	end
	return open
end

-- Halves the biggest ones across their longer side until none is larger than `largest`.
function OpenSky.split(areas: { Area }, largest: number): { Area }
	local done, waiting = {}, table.clone(areas)
	while #waiting > 0 do
		local area = table.remove(waiting) :: Area
		if OpenSky.size(area) <= largest then
			table.insert(done, area)
		elseif area.x1 - area.x0 > area.z1 - area.z0 then
			local middle = (area.x0 + area.x1) / 2
			table.insert(waiting, { x0 = area.x0, x1 = middle, z0 = area.z0, z1 = area.z1 })
			table.insert(waiting, { x0 = middle, x1 = area.x1, z0 = area.z0, z1 = area.z1 })
		else
			local middle = (area.z0 + area.z1) / 2
			table.insert(waiting, { x0 = area.x0, x1 = area.x1, z0 = area.z0, z1 = middle })
			table.insert(waiting, { x0 = area.x0, x1 = area.x1, z0 = middle, z1 = area.z1 })
		end
	end
	return done
end

return OpenSky
