--[[
	Gets an existing assets/Map.rbxm ready for the weather, and lets it look as neglected as it is.
	Nothing that is there already is moved or removed, and running this twice does nothing the second time.
	Run after patch-map-story:  lune run tools/patch-map-neglect

	Tags for the weather, which can be put on anything in Studio as well (docs/ATMOSPHERE.md):
	  Roof     keeps the rain out; it drips from its edges
	  Wet      ground that gets dark and shines
	  Puddle   a flat disc that grows with the rain
	  Window   a pane that rain runs down
	  Mirror   shows in the wet ground, as wide as its attribute MirrorWidth says
	The panes are changed from the material Glass to clear plastic, but only while they look as they were made:
	behind Glass, Roblox does not draw anything that is see-through itself, such as rain, fog or shapes that fade.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3 = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3
local Enum = roblox.Enum
local rgb, v = Color3.fromRGB, Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function change(instance, property: string, value: any)
	if instance[property] ~= value then
		instance[property] = value
		changes += 1
	end
end

local function attribute(instance, name: string, value: any)
	if instance:GetAttribute(name) == nil then
		instance:SetAttribute(name, value)
		changes += 1
	end
end

local function tag(instance, name: string)
	if not instance:HasTag(name) then
		instance:AddTag(name)
		changes += 1
	end
end

---------------------------------------------------------------- the weather

local TAGS = {
	Roof = "Roof",
	CanopyRoof = "Roof",
	OldShed = "Roof",
	Road = "Wet",
	SideLot = "Wet",
	BackLot = "Wet",
	Lot = "Wet",
	Ground = "Wet",
	Porch = "Wet",
	Puddle = "Puddle",
	FrontWallGlass = "Window",
}
for _, part in map:GetDescendants() do
	local name = part:IsA("BasePart") and TAGS[part.Name]
	if name then
		tag(part, name)
	end
	if part.Name == "FrontWallGlass" or part.Name == "EntranceDoor" then
		if part.Material == Enum.Material.Glass and math.abs(part.Transparency - 0.6) < 0.01 then
			change(part, "Material", Enum.Material.SmoothPlastic)
			change(part, "Transparency", 0.8)
			change(part, "Reflectance", 0.06)
		end
	end
	if part.Name == "FrontWallGlass" then
		tag(part, "Mirror") -- the lit shop stands upside down in the wet lot
		attribute(part, "MirrorWidth", 14)
	end
end

fs.writeFile(PATH, roblox.serializeModel({ map }))
print(`{changes} changes`)
