--[[
	The detailed body of a customer, of one of the eight people, or of a ghost: a mesh on each of the fifteen limbs the server made, which are
	then hidden from this player. Only when every piece has been imported. Otherwise the plain limbs stay, dressed
	like a customer (OutfitConfig). See server/Residents/Cast.

	People have three heads: one that looks, one with its eyes shut and one that talks. One is seen at a time.
	Ghosts have only the first: they do not blink.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CastManifest = require(ReplicatedStorage.Shared.Config.CastManifest)
local PropManifest = require(ReplicatedStorage.Shared.Config.PropManifest)
local Props = require(script.Parent.Parent.Props)

local WAIT_FOR_LIMBS = 10
-- Limbs that are always under a skirt. The skirt is one stiff piece, so a bent leg would come through it.
local COVERED = { Maren = { LeftUpperLeg = true, RightUpperLeg = true } }

local Skin = {}

export type Heads = { Plain: BasePart, Blink: BasePart?, Talk: BasePart? }

-- Whether somebody was made with this other head, imported or not.
local function isMade(name: string, which: string): boolean
	return (PropManifest :: any)[`{name}Head{which}`] ~= nil
end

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

-- Whose body this is. Customers have a Style for what kind of customer they are, and are a Person of that kind.
function Skin.nameOf(model: Model): string?
	return model:GetAttribute("Person") or model:GetAttribute("Style")
end

-- Whether this is one of them, with every piece of the detailed body there.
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
	for _, which in { "Blink", "Talk" } do
		if isMade(name :: string, which) and not Props.has(`{name}Head{which}`) then
			return false
		end
	end
	return true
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
	local covered = COVERED[name] or {}
	for limb, part in limbs do
		if not covered[limb] then
			local mesh = hang(name .. limb, part, folder)
			head = if limb == "Head" then mesh else head
		end
		Props.hide(part)
	end
	local heads: any = { Plain = head }
	for _, which in { "Blink", "Talk" } do
		if isMade(name, which) then
			heads[which] = hang(`{name}Head{which}`, limbs.Head, folder)
		end
	end
	Skin.show(heads, "Plain")
	return heads
end

function Skin.show(heads: Heads, which: string)
	local shown = (heads :: any)[which] or heads.Plain
	for _, head in heads :: any do
		head.Transparency = if head == shown then 0 else 1
		head.CastShadow = head == shown
	end
end

return Skin
