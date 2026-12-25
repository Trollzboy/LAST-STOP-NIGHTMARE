--[[
	Marks the coffee counter as a place to work: the machine, the pie and the three stools (docs/COFFEE.md). And Maren,
	who used to pour there, moves from behind it to the window, as long as she stands exactly where an earlier patch
	put her. Everything new is unseen and in the folder Motel. Running this twice does nothing the second time.
	Run after patch-map-creatures:  lune run tools/patch-map-coffee
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local v = Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local motel = map.Motel
local changes = 0

local function mark(name: string, tag: string, size: any, at: any, options: { [string]: any }?)
	if motel:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, at
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow, part.Transparency = false, 1
	part:AddTag(tag)
	for key, value in options or {} do
		part:SetAttribute(key, value)
	end
	part.Parent = motel
	changes += 1
end

-- They fit CoffeeThings in tools/props/motel.py. The counter's top is at 3.93.
mark("CoffeeMachineUse", "CoffeeMachine", v(1.7, 1.9, 1.1), CFrame.new(17.75, 4.9, -4.1))
mark("PieStandUse", "PieStand", v(1.2, 0.7, 1.2), CFrame.new(10.6, 4.3, -4.05))
-- Where they sit, and where on the counter their things go.
for i, x in { 11, 13.9, 16.8 } do
	mark(
		`CoffeeSeat{i}`,
		"CoffeeSeat",
		v(0.9, 0.5, 0.6),
		CFrame.new(x, 4.18, -3.3),
		{ SeatId = i, Seat = 2.43, Stool = v(x, 0.5, -1.85) }
	)
end

local maren = motel:FindFirstChild("SpotMaren")
if maren and (maren.CFrame.Position - v(14.4, 0.5, -5.95)).Magnitude < 0.01 then
	maren.CFrame = CFrame.new(14.4, 0.5, 17.9) * CFrame.Angles(0, math.rad(172), 0)
	changes += 1
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
