--[[
	Gets the detailed props ready for clients to copy. See docs/PROPS.md.
	They come from Studio's Importer, as one model anywhere in Workspace, or as assets/Props.rbxm through Rojo.
	Meshes are recognised by name. This straightens them out, puts them in ReplicatedStorage.Props under
	their plain names, and takes the model out of the world. Without them, the simple blocks stay visible.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PropManifest = require(Shared.Config.PropManifest)
local PropFit = require(Shared.Logic.PropFit)

local PREFIX = "^LSN_(%w+)" -- the Importer may add an ending, such as "_Node"
local FEWEST = 3 -- fewer than this is someone's own use of a mesh, not an import
local CLOSE = 0.02 -- how far pieces may be from where they should lie, as a share of the model
local SIZE_CLOSE = 0.1

local PropImport = {}

type Import = { model: Instance, parts: { [string]: MeshPart }, count: number }

local function newest(): Import?
	local imports: { [Instance]: Import } = {}
	for _, root in { workspace, ReplicatedStorage } do
		for _, instance in root:GetDescendants() do
			local name = if instance:IsA("MeshPart") then instance.Name:match(PREFIX) else nil
			if not name or not PropManifest[name] then
				continue
			end
			local model: Instance = instance
			while model.Parent ~= root do
				model = model.Parent :: Instance
			end
			local import = imports[model] or { model = model, parts = {}, count = 0 }
			imports[model] = import
			if not import.parts[name] then
				import.parts[name] = instance
				import.count += 1
			end
		end
	end
	local best: Import?
	for _, import in imports do
		if import.count >= FEWEST and import.count > (if best then best.count else 0) then
			best = import
		end
	end
	for _, import in imports do
		if import.count >= FEWEST and import ~= best then
			warn(`[Props] The props were imported more than once. Ignoring "{import.model.Name}".`)
			import.model.Parent = nil
		end
	end
	return best
end

local function fitOf(import: Import): PropFit.Fit
	local pairs, ratios = {}, {}
	for name, part in import.parts do
		table.insert(pairs, { at = PropManifest[name].At, seen = part.Position })
		table.insert(ratios, part.Size.Magnitude / PropManifest[name].Size.Magnitude)
	end
	local fit = PropFit.fit(pairs)
	if fit and fit.miss < CLOSE then
		return fit
	end
	warn("[Props] The pieces have been moved since they were imported. Assuming none were turned.")
	table.sort(ratios)
	return { scale = ratios[#ratios // 2 + 1], turn = CFrame.identity, miss = 0 }
end

function PropImport.start()
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	local import = newest()
	local total, ready = 0, 0
	for _ in PropManifest do
		total += 1
	end
	if import then
		local fit = fitOf(import)
		for name, part in import.parts do
			local prop = PropManifest[name]
			local size = part.Size / fit.scale
			local turn = fit.turn:Inverse() * part.CFrame.Rotation
			local off = (PropFit.bounds(size, turn) - prop.Size).Magnitude / prop.Size.Magnitude
			if off > SIZE_CLOSE then
				warn(`[Props] {name} is not the shape the game expects. Import the newest file again.`)
				continue
			end
			part.Name = name
			part.Size = size
			part:SetAttribute("Turn", turn)
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if prop.Cutout then
				-- The Importer fills see-through areas with the part's colour. These need holes.
				part.CastShadow = false
				local surface = part:FindFirstChildWhichIsA("SurfaceAppearance")
				if surface then
					surface.AlphaMode = Enum.AlphaMode.Transparency
				end
			end
			part.Parent = folder
			ready += 1
		end
		import.model:Destroy()
	end
	folder:SetAttribute("Count", ready) -- clients wait until they have this many
	folder.Parent = ReplicatedStorage
	print(
		if ready == 0
			then "[Props] No imported props, so the simple blocks are shown. See docs/PROPS.md"
			else `[Props] {ready} of {total} props in use`
	)
end

return PropImport
