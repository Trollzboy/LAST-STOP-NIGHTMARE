--[[
	Draws the detailed props over the map's simple blocks. Attributes of a part tagged "Prop":
	  Prop       which prop
	  PropTurn   degrees around the upright axis
	  PropScale  stretch along the prop's own axes, before turning
	  PropCount, PropStep   several in a row, this far apart, centred on the part
	  PropKeep   true if the part itself stays visible (glass, lights, walls)
	Parts tagged "PropCover" disappear along with the blocks of the prop named in CoveredBy.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapTags = require(ReplicatedStorage.Shared.Config.MapTags)
local Props = require(script.Parent.Parent.Props)

local PropController = {}

type Piece = { mesh: MeshPart, offset: CFrame }
local dressed: { [BasePart]: { Piece } } = {}
local moving: { [BasePart]: { Piece } } = {} -- doors, and boxes in someone's hands

local function dress(part: BasePart)
	local name = part:GetAttribute("Prop")
	if dressed[part] or not Props.has(name) then
		return
	end
	local turn = CFrame.Angles(0, math.rad(part:GetAttribute("PropTurn") or 0), 0)
	local count, step = part:GetAttribute("PropCount") or 1, part:GetAttribute("PropStep") or Vector3.zero
	local pieces = {}
	for i = 1, count do
		local mesh, middle = Props.clone(name, part:GetAttribute("PropScale"))
		local offset = CFrame.new(step * (i - (count + 1) / 2)) * turn * middle
		mesh.CFrame = part.CFrame * offset
		mesh.Parent = part
		table.insert(pieces, { mesh = mesh, offset = offset })
	end
	if not part:GetAttribute("PropKeep") then
		Props.hide(part)
	end
	dressed[part] = pieces
	if not part.Anchored or part:HasTag(MapTags.Door) or part:HasTag(MapTags.AutoDoor) then
		moving[part] = pieces
	end
end

-- Parts far away are taken out of the game and can come back later.
local function undress(part: BasePart)
	for _, piece in dressed[part] or {} do
		piece.mesh:Destroy()
	end
	dressed[part], moving[part] = nil, nil
end

local function cover(part: BasePart)
	if Props.has(part:GetAttribute("CoveredBy")) then
		Props.hide(part)
	end
end

local function step()
	for part, pieces in moving do
		for _, piece in pieces do
			piece.mesh.CFrame = part.CFrame * piece.offset
		end
	end
end

function PropController.start()
	CollectionService:GetInstanceAddedSignal(MapTags.Prop):Connect(dress)
	CollectionService:GetInstanceRemovedSignal(MapTags.Prop):Connect(undress)
	CollectionService:GetInstanceAddedSignal(MapTags.PropCover):Connect(cover)
	for _, part in CollectionService:GetTagged(MapTags.Prop) do
		dress(part)
	end
	for _, part in CollectionService:GetTagged(MapTags.PropCover) do
		cover(part)
	end
	RunService.RenderStepped:Connect(step)
end

return PropController
