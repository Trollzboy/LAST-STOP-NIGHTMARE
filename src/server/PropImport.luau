--[[
	Gets the detailed props ready for clients to copy. See docs/PROPS.md.
	They come in several files from Studio's Importer, each as one model anywhere in Workspace, or through Rojo as
	assets/Props.rbxm, Details, Story, Neglect, Motel and People. Each file works without the others.
	Meshes are recognised by name. This straightens them out, puts them in ReplicatedStorage.Props under
	their plain names, and takes the models out of the world. Without them, the simple blocks stay visible.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PropManifest = require(Shared.Config.PropManifest)
local PropFit = require(Shared.Logic.PropFit)

local PREFIX = "^LSN_(%w+)" -- the Importer may add an ending, such as "_Node"
local FEWEST = 3 -- fewer than this is someone's own use of a mesh, not an import
local CLOSE = 0.02 -- how far pieces may be from where they should lie, as a share of the model
local SIZE_CLOSE = 0.1

local PropImport = {
	counts = {} :: { [string]: { count: number, total: number } }, -- by file: how many of its models are in use
}

type Import = {
	file: string,
	model: Instance,
	parts: { [string]: MeshPart },
	all: { MeshPart },
	holders: { Instance },
	count: number,
}

local function isEmpty(holder: Instance): boolean
	for _, instance in holder:GetDescendants() do
		if instance:IsA("BasePart") or instance:IsA("LuaSourceContainer") then
			return false
		end
	end
	return true
end

--[[
	Takes what is left of an import out of the world, and the models that are empty without it. Nothing else, ever:
	it may have been put into the map, or into a model of somebody's own.
]]
local function takeOut(import: Import, kept: Instance?)
	for _, part in import.all do
		if not kept or part.Parent ~= kept then
			part:Destroy()
		end
	end
	for _, start in import.holders do
		local holder: Instance? = start
		while
			holder
			and holder ~= workspace
			and holder.Parent
			and (holder:IsA("Model") or holder:IsA("Folder"))
			and isEmpty(holder)
		do
			local above = holder.Parent
			holder:Destroy()
			holder = above
		end
	end
end

-- The fullest import of each file. Any others are taken out of the world.
local function find(): { [string]: Import }
	local imports: { Import } = {}
	local known: { [Instance]: { [string]: Import } } = {}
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
			local file = PropManifest[name].File
			known[model] = known[model] or {}
			local import = known[model][file]
			if not import then
				import = { file = file, model = model, parts = {}, all = {}, holders = {}, count = 0 }
				known[model][file] = import
				table.insert(imports, import)
			end
			table.insert(import.all, instance)
			if not table.find(import.holders, instance.Parent :: Instance) then
				table.insert(import.holders, instance.Parent :: Instance)
			end
			if not import.parts[name] then
				import.parts[name] = instance
				import.count += 1
			end
		end
	end
	local best: { [string]: Import } = {}
	for _, import in imports do
		if
			import.count >= FEWEST
			and import.count > (if best[import.file] then best[import.file].count else 0)
		then
			best[import.file] = import
		end
	end
	for _, import in imports do
		if import.count >= FEWEST and import ~= best[import.file] then
			warn(`[Props] {import.file} was imported more than once. Ignoring "{import.model.Name}".`)
			takeOut(import)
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

local function collect(import: Import, folder: Folder): number
	local fit = fitOf(import)
	local ready = 0
	for name, part in import.parts do
		local prop = PropManifest[name]
		local size = part.Size / fit.scale
		local turn = fit.turn:Inverse() * part.CFrame.Rotation
		local off = (PropFit.bounds(size, turn) - prop.Size).Magnitude / prop.Size.Magnitude
		if off > SIZE_CLOSE then
			warn(`[Props] {name} is not the shape the game expects. Import the newest {import.file} again.`)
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
	return ready
end

function PropImport.start()
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	local totals: { [string]: number } = {}
	for _, prop in PropManifest do
		totals[prop.File] = (totals[prop.File] or 0) + 1
	end
	local imports = find()
	local ready = 0
	for file, total in totals do
		local import = imports[file]
		PropImport.counts[file] = { count = 0, total = total }
		if import then
			local count = collect(import, folder)
			ready += count
			PropImport.counts[file].count = count
			print(`[Props] {file}: {count} of {total} in use`)
		else
			print(`[Props] {file} is not in the place, so simple blocks are shown instead. See docs/PROPS.md`)
		end
	end
	for _, import in imports do -- last, because several files may be in the same model
		takeOut(import, folder)
	end
	folder:SetAttribute("Count", ready) -- clients wait until they have this many
	folder.Parent = ReplicatedStorage
end

return PropImport
