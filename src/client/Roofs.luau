-- What keeps the rain out: the parts with the tag Roof, seen from above.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MapTags = require(Shared.Config.MapTags)
local OpenSky = require(Shared.Logic.OpenSky)

local Roofs = {}

export type Roof = OpenSky.Area & { part: BasePart, bottom: number }

local roofs: { Roof } = {}
local version = 0

local function read()
	roofs = {}
	version += 1
	for _, part in CollectionService:GetTagged(MapTags.Roof) do
		local roof: any = OpenSky.under(part.CFrame, part.Size)
		roof.part, roof.bottom = part, part.Position.Y - part.Size.Y / 2
		table.insert(roofs, roof)
	end
end

function Roofs.all(): { Roof }
	return roofs
end

-- Another number whenever the roofs have changed.
function Roofs.version(): number
	return version
end

-- Whether there is a roof somewhere above a position.
function Roofs.isOver(position: Vector3): boolean
	for _, roof in roofs do
		if position.Y < roof.bottom and OpenSky.covers({ roof }, position.X, position.Z) then
			return true
		end
	end
	return false
end

function Roofs.start()
	CollectionService:GetInstanceAddedSignal(MapTags.Roof):Connect(read)
	CollectionService:GetInstanceRemovedSignal(MapTags.Roof):Connect(read)
	read()
end

return Roofs
