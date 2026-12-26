--[[
	A battery, a wheel and a can of oil, as real parts for somebody's hands. Each is an unseen block with its pieces
	welded to it, and the detailed one of LastStopWork.fbx where that has been imported.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)

local rgb = Color3.fromRGB
local Material = Enum.Material

-- Size of the block, the name of its prop, and { size, place, color, material, isRound } for each piece.
local THINGS = {
	Battery = {
		size = Vector3.new(1.3, 1, 0.8),
		prop = "CarBattery",
		pieces = {
			{ Vector3.new(1.3, 0.78, 0.8), CFrame.new(0, -0.11, 0), rgb(30, 31, 34), Material.SmoothPlastic },
			{
				Vector3.new(1.32, 0.12, 0.82),
				CFrame.new(0, 0.3, 0),
				rgb(122, 34, 30),
				Material.SmoothPlastic,
			},
			{
				Vector3.new(0.14, 0.16, 0.16),
				CFrame.new(-0.42, 0.42, 0),
				rgb(150, 148, 142),
				Material.Metal,
				true,
			},
			{
				Vector3.new(0.14, 0.16, 0.16),
				CFrame.new(0.42, 0.42, 0),
				rgb(150, 148, 142),
				Material.Metal,
				true,
			},
		},
	},
	Tyre = { -- it lies in the arms
		size = Vector3.new(2.2, 0.8, 2.2),
		prop = "SpareWheel",
		pieces = {
			{ Vector3.new(0.8, 2.2, 2.2), CFrame.identity, rgb(26, 26, 28), Material.Rubber, true },
			{ Vector3.new(0.82, 1.2, 1.2), CFrame.identity, rgb(138, 136, 130), Material.Metal, true },
			{ Vector3.new(0.88, 0.34, 0.34), CFrame.identity, rgb(74, 72, 70), Material.Metal, true },
		},
	},
	Oil = {
		size = Vector3.new(0.9, 1.3, 0.55),
		prop = "OilCan",
		pieces = {
			{
				Vector3.new(0.9, 1.06, 0.55),
				CFrame.new(0, -0.12, 0),
				rgb(188, 138, 40),
				Material.SmoothPlastic,
			},
			{
				Vector3.new(0.92, 0.42, 0.57),
				CFrame.new(0, -0.14, 0),
				rgb(38, 34, 32),
				Material.SmoothPlastic,
			},
			{
				Vector3.new(0.24, 0.26, 0.26),
				CFrame.new(-0.24, 0.52, 0),
				rgb(34, 32, 32),
				Material.SmoothPlastic,
				true,
			},
		},
	},
}
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X

local RepairThings = {}

-- By a name in RepairConfig.Parts. Its middle is its CFrame, and it stands upright.
function RepairThings.make(name: string): BasePart
	local thing = THINGS[name]
	local block = Instance.new("Part")
	block.Name = "CarPart"
	block.Size, block.Transparency = thing.size, 1
	block:SetAttribute("Prop", thing.prop)
	block:SetAttribute("PropShadow", false)
	local all: { BasePart } = { block }
	for _, piece in thing.pieces do
		local part = Instance.new("Part")
		part.Name = "Piece"
		part.Size, part.Color, part.Material = piece[1], piece[3], piece[4]
		if piece[5] then
			part.Shape = Enum.PartType.Cylinder
		end
		part:SetAttribute("CoveredBy", thing.prop)
		CollectionService:AddTag(part, MapTags.PropCover)
		local weld = Instance.new("Weld")
		weld.C0 = if piece[5] then piece[2] * UPRIGHT else piece[2]
		weld.Part0, weld.Part1 = block, part
		weld.Parent = part
		part.Parent = block
		table.insert(all, part)
	end
	for _, part in all do
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow, part.Massless = false, true
	end
	CollectionService:AddTag(block, MapTags.Prop)
	return block
end

return RepairThings
