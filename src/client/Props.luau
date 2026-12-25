--[[
	Copies of the detailed props. Local and for looks only: the simple blocks underneath, hidden here,
	still do everything else. They block players, block sight and carry prompts, sounds and lights.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PropManifest = require(Shared.Config.PropManifest)
local PropFit = require(Shared.Logic.PropFit)

local NOTHING_MORE = 10 -- seconds without a further one: then the game goes on with those that are here

local Props = {}

local meshes: { [string]: MeshPart } = {}

-- Waits for the server to say which props there are. Without any, everything below says "no".
function Props.start()
	local folder = ReplicatedStorage:WaitForChild("Props")
	local before, since = 0, os.clock()
	while before < folder:GetAttribute("Count") and os.clock() - since < NOTHING_MORE do
		task.wait()
		if #folder:GetChildren() > before then
			before, since = #folder:GetChildren(), os.clock()
		end
	end
	for _, mesh in folder:GetChildren() do
		meshes[mesh.Name] = mesh
	end
end

function Props.has(name: string?): boolean
	return name ~= nil and meshes[name] ~= nil
end

--[[
	A copy to place, and where it goes relative to the prop's own origin: usually the centre of the
	block it stands in for.
]]
function Props.clone(name: string, stretch: Vector3?): (MeshPart, CFrame)
	local mesh = meshes[name]:Clone()
	local scale = stretch or Vector3.one
	local turn = mesh:GetAttribute("Turn")
	if stretch then
		mesh.Size = PropFit.stretch(mesh.Size, turn, scale)
	end
	return mesh, CFrame.new(PropManifest[name].Middle * scale) * turn
end

-- Hides a block from this player only. The server still needs to see it.
function Props.hide(part: BasePart, isHidden: boolean?)
	local hidden = isHidden ~= false
	if hidden and part:GetAttribute("CastShadow") == nil then
		part:SetAttribute("CastShadow", part.CastShadow)
	end
	part.LocalTransparencyModifier = if hidden then 1 else 0
	part.CastShadow = not hidden and part:GetAttribute("CastShadow") == true
end

return Props
