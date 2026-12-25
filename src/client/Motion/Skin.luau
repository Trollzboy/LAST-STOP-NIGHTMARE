--[[
	The detailed body of one of the eight people: a mesh on each of the fifteen limbs the server made, which are
	then hidden from this player. Only when every piece has been imported. Otherwise the plain limbs stay, dressed
	like a customer (OutfitConfig). See server/Residents/Cast.

	There are three heads: one that looks, one with its eyes shut and one that talks. One is seen at a time.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CastManifest = require(ReplicatedStorage.Shared.Config.CastManifest)
local Props = require(script.Parent.Parent.Props)

local WAIT_FOR_LIMBS = 10

local Skin = {}

export type Heads = { Plain: BasePart, Blink: BasePart, Talk: BasePart }

local function hang(prop: string, limb: BasePart, folder: Instance): BasePart
	local mesh, offset = Props.clone(prop)
	mesh.Name = "Skin"
	mesh.Anchored = false
	mesh.Massless = true
	mesh.CastShadow = true
	mesh.CFrame = limb.CFrame * offset
	local weld = Instance.new("Weld")
	weld.C0 = offset
	weld.Part0, weld.Part1 = limb, mesh
	weld.Parent = mesh
	mesh.Parent = folder
	return mesh
end

-- Whether this is one of the eight, with every piece of the detailed body there.
function Skin.has(name: string?): boolean
	local manifest = CastManifest[name :: string]
	if not manifest then
		return false
	end
	for limb in manifest.Limbs do
		if not Props.has(name .. limb) then
			return false
		end
	end
	return Props.has(`{name}HeadBlink`) and Props.has(`{name}HeadTalk`)
end

-- Hangs the meshes on the limbs and puts them in `folder`. Yields for limbs that are still arriving. Returns nil
-- if one never does.
function Skin.put(model: Model, name: string, folder: Instance): Heads?
	local limbs = {}
	for limb in CastManifest[name].Limbs do
		limbs[limb] = model:WaitForChild(limb, WAIT_FOR_LIMBS)
		if not limbs[limb] then
			return nil
		end
	end
	local head
	for limb, part in limbs do
		local mesh = hang(name .. limb, part, folder)
		head = if limb == "Head" then mesh else head
		Props.hide(part)
	end
	local heads = {
		Plain = head,
		Blink = hang(`{name}HeadBlink`, limbs.Head, folder),
		Talk = hang(`{name}HeadTalk`, limbs.Head, folder),
	}
	Skin.show(heads, "Plain")
	return heads
end

function Skin.show(heads: Heads, which: string)
	for name, head in heads :: any do
		head.Transparency = if name == which then 0 else 1
		head.CastShadow = name == which
	end
end

return Skin
