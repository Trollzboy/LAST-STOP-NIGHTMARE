--[[
	Finds the imported sounds and tells every client their ids. See docs/SOUND.md.
	Studio makes one Sound (or AudioPlayer) with the name of the file for each file that is inserted. They can be
	in any one place: a folder, SoundService, or Workspace itself. Rojo can also bring them as
	assets/Sounds.rbxm. SoundConfig.Ids comes first, for single sounds and for ids without objects.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local FEWEST = 5 -- fewer than this in one place are someone's own sounds with the same names

local SoundImport = {
	missing = {} :: { string }, -- the files without an id
}

-- Files with many sounds in them. Nobody has something else with such a name, so one alone counts too.
local long: { [string]: boolean } = {}
for _, region in SoundConfig.Regions do
	long[region.File] = true
end

local function wantedFiles(): ({ [string]: string }, number)
	local wanted, count = {}, 0
	for _, spec in SoundConfig.Sounds do
		local names = table.clone(spec.Files)
		if spec.Until then
			table.insert(names, spec.Until)
		end
		for _, name in names do
			local region = SoundConfig.Regions[name]
			local file = if region then region.File else name
			if not wanted[file:lower()] then
				wanted[file:lower()] = file
				count += 1
			end
		end
	end
	return wanted, count
end

-- "audio/StepTile1.ogg" and "StepTile1 (2)" are StepTile1.
local function plainName(name: string): string
	local last = name:match("([^/\\]+)$") or name
	return (last:match("^%w+") or ""):lower()
end

local function idOf(instance: Instance): string?
	local id = if instance:IsA("Sound")
		then instance.SoundId
		elseif instance:IsA("AudioPlayer") then instance.Asset
		else ""
	return if id ~= "" then id else nil
end

-- Returns the ids by file name.
function SoundImport.find(): { [string]: string }
	local wanted = wantedFiles()
	local best, most, alone = {}, 0, {}
	local places: { [Instance]: { ids: { [string]: string }, count: number } } = {}
	for _, root in { ReplicatedStorage, SoundService, workspace, ServerStorage } do
		for _, instance in root:GetDescendants() do
			local file = (instance:IsA("Sound") or instance:IsA("AudioPlayer"))
				and wanted[plainName(instance.Name)]
			local id = file and idOf(instance)
			local parent = instance.Parent
			if file and id and long[file] then
				alone[file] = id
			end
			if file and id and parent then
				local place = places[parent] or { ids = {}, count = 0 }
				places[parent] = place
				if not place.ids[file] then
					place.ids[file] = id
					place.count += 1
				end
				if place.count > most and place.count >= FEWEST then
					best, most = place.ids, place.count
				end
			end
		end
	end
	local ids = table.clone(best)
	for file, id in alone do
		ids[file] = ids[file] or id
	end
	for file, id in SoundConfig.Ids do
		ids[file] = id
	end
	return ids
end

function SoundImport.start()
	local ids = SoundImport.find()
	local wanted, total = wantedFiles()
	for _, file in wanted do
		if not ids[file] then
			table.insert(SoundImport.missing, file)
		end
	end
	table.sort(SoundImport.missing)
	local folder = Instance.new("Folder")
	folder.Name = "Sounds"
	local count = 0
	for file, id in ids do
		folder:SetAttribute(file, id)
		count += 1
	end
	folder.Parent = ReplicatedStorage
	if count > 0 then
		print(`[Sounds] {count} of {total} in use`)
	else
		print("[Sounds] The sounds are not in the place, so the game is silent. See docs/SOUND.md")
	end
end

return SoundImport
