--[[
	Adds what the three creatures need (docs/CAST.md): the places they go to, a payphone that can ring, and one clue to
	each of them.

	Everything is in the folder Creatures, so deleting that folder takes it all away again. Nothing that was there
	before is changed, and running this twice does nothing the second time. As in the other patches, `hang` is unseen
	and carries a prop of LastStopCreatures.fbx, `plain` is a simple solid shape for as long as that file is not
	imported.
	Run after patch-map-motel:  lune run tools/patch-map-creatures
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3 = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3
local Enum = roblox.Enum
local v = Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local folder = map:FindFirstChild("Creatures")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = map
	changes += 1
end

-- `turn` in degrees: 0 looks towards -z, as every part does.
local function at(x: number, y: number, z: number, turn: number?)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

local function add(name: string, size: any, where: any)
	if folder:FindFirstChild(name) then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = where
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = folder
	changes += 1
	return part
end

local function unseen(name: string, size: any, where: any, tag: string, options: { [string]: any })
	local part = add(name, size, where)
	if part then
		part.CanCollide, part.CanQuery, part.CastShadow, part.Transparency = false, false, false, 1
		for key, value in options do
			part:SetAttribute(key, value)
		end
		part:AddTag(tag)
	end
end

local function hang(name: string, prop: string, where: any)
	unseen(name, v(0.2, 0.2, 0.2), where, "Prop", { Prop = prop })
end

local function plain(name: string, prop: string, size: any, where: any, color: any)
	local part = add(name, size, where)
	if part then
		part.Color = color
		part:SetAttribute("CoveredBy", prop)
		part:AddTag("PropCover")
	end
end

---------------------------------------------------------------- where they go

local function spot(name: string, who: string, where: any, options: { [string]: any }?)
	local all = options or {}
	all.Who = who
	unseen(name, v(1, 1, 1), where, "CreatureSpot", all)
end

-- In front of each door, looking at it. The rooms of the motel never open; 14 is always the last he tries there.
-- Before room 12 stands the linen cart.
for room, x in { [11] = -64.9, [13] = -78.9, [14] = -85.9 } do
	spot(
		`KeykeeperRoom{room}`,
		"Keykeeper",
		at(x, 1.5, 13.9),
		{ Motel = true, Last = if room == 14 then true else nil }
	)
end
spot("KeykeeperStorage", "Keykeeper", at(-23, 1.5, -5.5))
spot("KeykeeperBackroom", "Keykeeper", at(3, 1.5, -5.5))
spot("KeykeeperSecurity", "Keykeeper", at(26, 1.5, -5.5))
spot("KeykeeperRearExit", "Keykeeper", at(3, 1.5, -28.5, 180))

spot("MeterWatcherMeter", "MeterWatcher", at(8.6, 1.5, -21.6, -90))

-- Around the lot and along the road: dark, and never where a car stops.
for i, place in
	{ { -62, 52 }, { -46, 68 }, { -12, 74 }, { 20, 76 }, { 44, 68 }, { 64, 46 }, { 74, 16 }, { -52, 34 } }
do
	spot(`PayphoneCarrier{i}`, "PayphoneCarrier", at(place[1], 1.5, place[2]))
end

-- In front of the one on the motel's wall.
unseen("MotelPayphone", v(1.4, 2.4, 0.4), at(-45.6, 5, 13.5), "Payphone", {})

---------------------------------------------------------------- what they left behind

hang("MasterKeys", "MasterKeys", at(-59.9, 5.9, 7.6, 90))
plain(
	"MasterKeysBoard",
	"MasterKeys",
	v(3.4, 2.1, 0.12),
	at(-59.86, 5.9, 7.6, 90),
	Color3.fromRGB(84, 62, 44)
)
hang("BlindMeters", "BlindMeters", at(12.6, 7.7, -25.46))
plain("BlindMetersBoard", "BlindMeters", v(2.9, 3.1, 0.12), at(12.6, 7.7, -25.42), Color3.fromRGB(70, 74, 70))
hang("PhonePost", "PhonePost", at(-22, 0.1, 81, 180))
plain("PhonePostBlock", "PhonePost", v(0.5, 7.8, 0.5), at(-22, 4, 81), Color3.fromRGB(48, 66, 92))

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
