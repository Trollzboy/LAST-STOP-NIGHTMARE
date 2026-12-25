--[[
	Marks the motel as a place to work (docs/MOTEL.md): the keys, the desk, the cart, and the doors of rooms 11 to 13,
	which can open now. And a fifth security camera, in the office. Arthur, who used to hand out the keys, moves to the other side of his desk, and the linen cart
	half a room along, so that it no longer stands in the door of room 12; both only if they are exactly where an
	earlier patch put them. Everything new is in the folder Motel. Running this twice does nothing the second time.
	Run after patch-map-coffee:  lune run tools/patch-map-rooms
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3, Enum = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local v = Vector3.new
local PATH = "assets/Map.rbxm"
local FLOOR = 0.3
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local motel = map.Motel
local changes = 0

local function mark(name: string, tag: string, size: any, at: any, options: { [string]: any }?): any
	if motel:FindFirstChild(name) then
		return nil
	end
	local part = roblox.Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, at
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow, part.Transparency = false, 1
	part:AddTag(tag)
	for key, value in options or {} do
		part:SetAttribute(key, value)
	end
	part.Parent = motel
	changes += 1
	return part
end

mark("MotelDeskUse", "MotelDesk", v(1.4, 0.6, 1), CFrame.new(-53.2, 4.2, 3.6))
mark("LinenCartUse", "LinenCart", v(2.6, 1.2, 1.4), CFrame.new(-68.4, 3.2, 13.6))
for i = 1, 3 do
	local number = 10 + i
	-- The hooks of the board. It looks along Z, so the lowest number is on the left.
	mark(
		`MotelKeyHook{number}`,
		"MotelKey",
		v(0.8, 1.1, 0.5),
		CFrame.new(-55 - 1.5 + i - 1, 5.3, -3.2),
		{ Room = number }
	)
	local x = -60 + 3.5 - 7 * i - 1.4 -- the middle of the door
	mark(`MotelRoom{number}Use`, "MotelRoom", v(2.6, 3, 0.4), CFrame.new(x, 4.2, 12.3), {
		Room = number,
		Outside = v(x, FLOOR, 15.2),
		Inside = v(x, FLOOR, 8.4), -- behind the wall, where nobody sees them
	})
	-- Unseen while it is shut: then the door of the prop is there. The dark lies behind it.
	local dark = mark(`MotelRoom{number}Dark`, "RoomDark", v(3.08, 7.46, 0.02), CFrame.new(x, 4.07, 12.09), {
		Room = number,
	})
	if dark then
		dark.Color, dark.Material = Color3.new(0, 0, 0), Enum.Material.SmoothPlastic
	end
	local leaf = mark(`MotelRoom{number}Leaf`, "RoomDoor", v(3.06, 7.44, 0.08), CFrame.new(x, 4.07, 12.15), {
		Room = number,
		HingeOffset = -1.53,
		OpenAngle = -96,
	})
	if leaf then
		leaf.Color, leaf.Material = Color3.fromRGB(110, 52, 40), Enum.Material.WoodPlanks
	end
end

-- High in the corner behind the desk: whoever asks for a room looks into it.
mark(
	"Camera5",
	"CCTVCamera",
	v(1, 1, 1),
	CFrame.lookAt(v(-59.3, 8.4, -2.9), v(-51.8, 2.2, 8)),
	{ CameraId = 5, Label = "Motel Office" }
)

-- The same camera as the other four, on an arm to the wall behind it.
local function hang(name: string, prop: string, at: any, scale: any?)
	mark(name, "Prop", v(0.2, 0.2, 0.2), at, { Prop = prop, PropScale = scale })
end
local camera = motel.Camera5.CFrame
local back, wall = camera.Position - camera.LookVector * 1.12, v(-59.95, 8.95, -3.5)
hang("Camera5Body", "SecurityCamera", camera)
hang("Camera5Arm", "CameraArm", CFrame.lookAt((back + wall) / 2, back), v(1, 1, (wall - back).Magnitude))

local function shift(name: string, from: any, to: any)
	local part = motel:FindFirstChild(name)
	if part and (part.CFrame.Position - from).Magnitude < 0.05 then
		part.CFrame = part.CFrame.Rotation + to
		changes += 1
	end
end
shift("MotelLinenCart", v(-70.3, 0.3, 13.6), v(-68.4, 0.3, 13.6))
shift("MotelLinenCartBlock", v(-70.3, 1.9, 13.6), v(-68.4, 1.9, 13.6))
local arthur = motel:FindFirstChild("SpotArthur")
if arthur and (arthur.CFrame.Position - v(-55, 0.34, 1.35)).Magnitude < 0.05 then
	-- Beside the window, looking at the door and the desk.
	arthur.CFrame = CFrame.lookAt(v(-58, 0.34, 9.4), v(-52, 0.34, 6))
	changes += 1
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
