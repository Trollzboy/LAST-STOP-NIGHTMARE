--[[
	A stand-in for what Studio's Importer leaves in Workspace for each file of models: every mesh with its own
	axes, maybe turned and scaled. Used by the tests that need props.
]]
local roblox = require("@lune/roblox")
local PropFit = require("./load")("src/shared/Logic/PropFit")
local Manifest = require("./load")("src/shared/Config/PropManifest")

local CFrame = roblox.CFrame
local FILES = {
	"LastStopProps",
	"LastStopDetails",
	"LastStopStory",
	"LastStopNeglect",
	"LastStopMotel",
	"LastStopPeople",
	"LastStopCustomers",
	"LastStopGhosts",
	"LastStopCreatures",
	"LastStopWork",
	"LastStopAttendant",
	"LastStopForest",
}
local function import(engine, options: { [string]: any }?): { any }
	local o = options or {}
	local scale = o.scale or 1
	local own = CFrame.Angles(math.rad(o.lying or 0), 0, 0)
	local models = {}
	for i, file in o.files or FILES do
		local place = (o.place or CFrame.new(30, 0, 40)) * CFrame.new(0, 0, i * 300)
		local model = engine.create("Model")
		model.Name = file
		for name, prop in Manifest do
			if prop.File ~= file or o.only and not table.find(o.only, name) then
				continue
			end
			local mesh = engine.create("MeshPart")
			mesh.Name = `LSN_{name}{o.ending or ""}`
			mesh.Size = PropFit.bounds(prop.Size, own:Inverse()) * scale * (if o.wrong == name then 2 else 1)
			mesh.CFrame = place * CFrame.new(prop.At * scale) * own
			mesh.Anchored = false
			mesh.CanCollide = true
			engine.create("SurfaceAppearance").Parent = mesh
			mesh.Parent = model
		end
		model.Parent = o.into or engine.workspace
		table.insert(models, model)
	end
	return models
end

return { files = FILES, import = import }
