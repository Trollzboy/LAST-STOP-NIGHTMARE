--[[
	The dark shapes of people, seen from far away: from LastStopNeglect.fbx, or put together from a few parts
	without it. They have no face, no eyes and no colour. Never solid, and nothing in the game can touch them.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local UneaseConfig = require(Shared.Config.UneaseConfig)
local Props = require(script.Parent.Parent.Props)

local Shapes = {}
Shapes.__index = Shapes

-- The four, in the order they come. `at` is where each stands beside the first: x to the side, z back.
local FAMILY = {
	{ Name = "ShapeMan", Tall = 5.7, Wide = 1.7, at = Vector3.new(0, 0, 0), turn = 0 },
	{ Name = "ShapeWoman", Tall = 5.3, Wide = 1.5, at = Vector3.new(2.4, 0, 0.3), turn = -7 },
	{ Name = "ShapeBoy", Tall = 3.9, Wide = 1.2, at = Vector3.new(-1.9, 0, -0.2), turn = 5 },
	{ Name = "ShapeGirl", Tall = 3.4, Wide = 1.1, at = Vector3.new(4.1, 0, -0.1), turn = 9 },
}

type Piece = { part: BasePart, offset: CFrame }

local function dark(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = UneaseConfig.Figure.Color
end

-- Head, shoulders, a long coat and legs, with the feet at the origin.
local function plain(tall: number, wide: number): { Piece }
	local pieces = {}
	local function add(shape: Enum.PartType, size: Vector3, offset: CFrame)
		local part = Instance.new("Part")
		part.Shape = shape
		part.Size = size
		dark(part)
		table.insert(pieces, { part = part, offset = offset })
	end
	local head = tall * 0.15
	add(Enum.PartType.Ball, Vector3.one * head, CFrame.new(0, tall - head / 2, 0))
	add(Enum.PartType.Block, Vector3.new(wide * 0.3, tall * 0.06, wide * 0.3), CFrame.new(0, tall * 0.84, 0))
	-- Lying cylinders have their round sides at the shoulders.
	add(Enum.PartType.Cylinder, Vector3.new(wide, tall * 0.1, tall * 0.1), CFrame.new(0, tall * 0.79, 0))
	add(Enum.PartType.Block, Vector3.new(wide * 0.86, tall * 0.42, wide * 0.4), CFrame.new(0, tall * 0.58, 0))
	add(
		Enum.PartType.Block,
		Vector3.new(wide * 0.2, tall * 0.4, wide * 0.22),
		CFrame.new(wide * 0.46, tall * 0.56, 0)
	)
	add(
		Enum.PartType.Block,
		Vector3.new(wide * 0.2, tall * 0.4, wide * 0.22),
		CFrame.new(-wide * 0.46, tall * 0.56, 0)
	)
	add(
		Enum.PartType.Block,
		Vector3.new(wide * 0.3, tall * 0.4, wide * 0.3),
		CFrame.new(wide * 0.2, tall * 0.2, 0)
	)
	add(
		Enum.PartType.Block,
		Vector3.new(wide * 0.3, tall * 0.4, wide * 0.3),
		CFrame.new(-wide * 0.2, tall * 0.2, 0)
	)
	return pieces
end

local function shape(spec: any): { Piece }
	if not Props.has(spec.Name) then
		return plain(spec.Tall, spec.Wide)
	end
	local mesh, middle = Props.clone(spec.Name)
	local look = mesh:FindFirstChildOfClass("SurfaceAppearance")
	if look then
		look:Destroy() -- nothing but its outline
	end
	dark(mesh)
	return { { part = mesh, offset = middle } }
end

-- The first `count` of the four. Unseen until show().
function Shapes.new(count: number)
	local folder = Instance.new("Folder")
	folder.Name = "Shapes"
	local self = setmetatable({ _folder = folder, _people = {}, transparency = 1 }, Shapes)
	for i = 1, math.clamp(count, 1, #FAMILY) do
		local spec = FAMILY[i]
		local pieces = shape(spec)
		for _, piece in pieces do
			piece.part.Transparency = 1
			piece.part.Parent = folder
		end
		self._people[i] = { spec = spec, pieces = pieces }
	end
	folder.Parent = workspace
	return self
end

-- `at` is on the ground where the first one stands, looking where they look.
function Shapes:place(at: CFrame)
	for _, person in self._people do
		local own = at * CFrame.new(person.spec.at) * CFrame.Angles(0, math.rad(person.spec.turn), 0)
		for _, piece in person.pieces do
			piece.part.CFrame = own * piece.offset
		end
	end
end

function Shapes:show(transparency: number)
	self.transparency = transparency
	for _, person in self._people do
		for _, piece in person.pieces do
			piece.part.Transparency = transparency
		end
	end
end

function Shapes:destroy()
	self._folder:Destroy()
end

return Shapes
