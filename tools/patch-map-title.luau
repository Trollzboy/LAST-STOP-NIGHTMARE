--[[
	Adds the camera shots of the title screen to an existing assets/Map.rbxm: invisible parts, each at the place
	where a shot begins and turned the way the camera looks. Nothing existing is moved, removed or restyled, and
	a shot that is already there is left alone, so running it twice does nothing the second time.
	Run after patch-map-details:  lune run tools/patch-map-title

	To change a shot in Studio, move and turn its part: the camera looks out of its front. To add one, copy a
	part. Attributes: Order, FieldOfView (40 is a calm, narrow view), Caption, and Drift, how far the camera
	moves during the shot: X to the right, Y up, and Z backwards.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

-- Name, caption, camera, what it looks at, field of view, drift. The subject is at the right: the menu is left.
local SHOTS = {
	{
		"Road",
		"Highway 9",
		Vector3.new(-30, 3.2, 128),
		Vector3.new(-27, 12.5, 20),
		34,
		Vector3.new(3, 0, -7),
	},
	{
		"Window",
		"The store",
		Vector3.new(-19, 5, 40),
		Vector3.new(-33, 5.2, 20),
		46,
		Vector3.new(-1.2, 0, -2),
	},
	{
		"Sign",
		"Always open",
		Vector3.new(24, 4.4, 104),
		Vector3.new(38, 17, 76),
		44,
		Vector3.new(0, 1.6, -2),
	},
	{
		"Monitors",
		"Security",
		Vector3.new(20.2, 5.6, -12.5),
		Vector3.new(22.2, 4.4, -26),
		42,
		Vector3.new(0.5, 0, -1.2),
	},
	{
		"Gate",
		"Behind the station",
		Vector3.new(-3, 5, -44.5),
		Vector3.new(-9.5, 6.4, -88),
		36,
		Vector3.new(0.6, 0, -1.4),
	},
}

local folder = map:FindFirstChild("TitleShots")
if not folder then
	folder = Instance.new("Model") -- a model, so that it can be kept loaded wherever the player is
	folder.Name = "TitleShots"
	folder.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
	folder.Parent = map
	changes += 1
end
for i, shot in SHOTS do
	local name, caption, eye, target, view, drift = table.unpack(shot)
	if not folder:FindFirstChild(name) then
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 2)
		part.CFrame = CFrame.lookAt(eye, target)
		part:SetAttribute("Order", i)
		part:SetAttribute("Caption", caption)
		part:SetAttribute("FieldOfView", view)
		part:SetAttribute("Drift", drift)
		part:AddTag("TitleShot")
		part.Parent = folder
		changes += 1
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
