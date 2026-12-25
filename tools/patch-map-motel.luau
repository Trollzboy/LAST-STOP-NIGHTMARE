--[[
	Builds the Last Stop Motel in the empty lot beside the store, the coffee counter in the store, Bay Three behind
	it and Dale's tow truck, and marks where the regulars stand and sit (docs/CAST.md).

	Everything new is in the folder Motel, so deleting that folder takes the motel away again. What was there before
	stays, with five exceptions, each only as long as it is exactly as an earlier patch left it:
	  - three weeds that would grow through a floor are no longer props, and so are not drawn
	  - the Attendant's point SideWest and the box for light beside the store move out of the building
	Running this twice does nothing the second time. As in the other patches, `hang` is unseen and carries a prop
	of LastStopMotel.fbx, `plain` is a simple solid shape for as long as that file is not imported, and `solid` stays.
	Run after patch-map-neglect:  lune run tools/patch-map-motel
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3 = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3
local Enum = roblox.Enum
local rgb, v = Color3.fromRGB, Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local motel = map:FindFirstChild("Motel")
if not motel then
	motel = Instance.new("Folder")
	motel.Name = "Motel"
	motel.Parent = map
	changes += 1
end

local function at(x: number, y: number, z: number, turn: number?)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

local function add(name: string, size: any, where: any, color: any?, material: any?)
	if motel:FindFirstChild(name) then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = where
	part.Anchored = true
	part.CanTouch = false
	part.Color = color or rgb(120, 116, 104)
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = motel
	changes += 1
	return part
end

local function ghost(part)
	part.CanCollide, part.CanQuery, part.CastShadow, part.Transparency = false, false, false, 1
end

local function hang(name: string, prop: string, where: any, options: { [string]: any }?)
	local part = add(name, v(0.2, 0.2, 0.2), where)
	if part then
		ghost(part)
		part:SetAttribute("Prop", prop)
		part:AddTag("Prop")
		for key, value in options or {} do
			part:SetAttribute(key, value)
		end
	end
end

local solid = add

local function plain(name: string, prop: string, size: any, where: any, color: any, material: any?)
	local part = add(name, size, where, color, material)
	if part then
		part:SetAttribute("CoveredBy", prop)
		part:AddTag("PropCover")
	end
	return part
end

---------------------------------------------------------------- the building

local WALL, TRIM, FELT = rgb(134, 127, 106), rgb(52, 84, 82), rgb(52, 50, 49)
local CONCRETE, CARPET, PANEL = rgb(104, 102, 96), rgb(74, 58, 48), rgb(92, 66, 46)
local BOARDS = Enum.Material.WoodPlanks
local LEFT, RIGHT, OFFICE = -88, -48, -60 -- x of its two ends, and of the wall between the rooms and the office
local FRONT, BACK, FLOOR, HIGH = 12, -4, 0.3, 9.9
local MIDDLE, LONG = (LEFT + RIGHT) / 2, RIGHT - LEFT

solid("MotelSlab", v(LONG, FLOOR, 21.6), at(MIDDLE, FLOOR / 2, 6.8), CONCRETE, Enum.Material.Concrete)
-- The rooms are one block: nobody is let into them.
solid(
	"MotelRooms",
	v(OFFICE - LEFT, HIGH - FLOOR, 15.7),
	at((LEFT + OFFICE) / 2, (HIGH + FLOOR) / 2, 3.85),
	WALL,
	BOARDS
)
local roof =
	solid("MotelRoof", v(LONG + 0.8, 1.5, 16.6), at(MIDDLE, HIGH + 0.75, 3.8), FELT, Enum.Material.Asphalt)
local porch = plain(
	"MotelPorchRoof",
	"MotelRoofEdge",
	v(LONG, 0.8, 5.9),
	at(MIDDLE, 10.2, 14.95),
	FELT,
	Enum.Material.Asphalt
)
for _, part in { roof, porch } do
	part:AddTag("Roof")
end
hang("MotelRoofEdge", "MotelRoofEdge", at(MIDDLE, 9.8, 17.9), { PropCount = 4, PropStep = v(10, 0, 0) })
for i, x in { -87.7, -77.9, -67.9, -57.4, -48.3 } do
	hang(`MotelPost{i}`, "MotelPost", at(x, FLOOR, 17.35))
	plain(`MotelPostBlock{i}`, "MotelPost", v(0.45, 9.5, 0.45), at(x, 5.05, 17.35), WALL)
end

-- The rooms, from the office outwards. 14 is the one in the dark at the end.
for i = 1, 4 do
	local x, number = OFFICE + 3.5 - 7 * i, 10 + i
	hang(`MotelRoom{number}`, "MotelRoom", at(x, FLOOR, FRONT))
	plain(`MotelRoom{number}Wall`, "MotelRoom", v(7, 9.6, 0.3), at(x, 5.1, FRONT - 0.15), WALL, BOARDS)
	local door = plain(
		`MotelRoom{number}Door`,
		"MotelRoom",
		v(3.1, 7.5, 0.1),
		at(x - 1.4, 4.05, FRONT + 0.03),
		rgb(110, 52, 40)
	)
	local pane = plain(
		`MotelRoom{number}Pane`,
		"MotelRoom",
		v(2.2, 3.6, 0.1),
		at(x + 1.95, 4.8, FRONT + 0.03),
		rgb(26, 26, 28)
	)
	for _, part in { door, pane } do
		part.CanCollide = false
	end
	hang(
		`MotelNumber{number}`,
		`MotelNumber{number}`,
		at(x - 1.4, 6.75, FRONT - 0.06),
		{ PropShadow = false }
	)
	hang(
		`MotelCurtain{number}`,
		if number == 12 then "MotelCurtainParted" else "MotelCurtain",
		at(x + 1.95, 4.8, FRONT - 0.17),
		{ PropShadow = false }
	)
end
hang("MotelBoards", "MotelBoards", at(-84.5, FLOOR, FRONT))
-- From the fifth night on there is light under a door that nobody has opened since 1989.
local crack = add(
	"MotelRoom14Light",
	v(2.9, 0.07, 0.05),
	at(-85.9, 0.53, FRONT + 0.16),
	rgb(255, 196, 120),
	Enum.Material.Neon
)
if crack then
	crack.CanCollide, crack.CanQuery, crack.CastShadow = false, false, false
	crack:SetAttribute("FromNight", 5)
	crack:AddTag("Scene")
end

---------------------------------------------------------------- the office

local OX = (OFFICE + RIGHT) / 2
local function wall(name: string, x0: number, x1: number, y0: number, y1: number)
	plain(
		name,
		"MotelOffice",
		v(x1 - x0, y1 - y0, 0.3),
		at((x0 + x1) / 2, (y0 + y1) / 2, FRONT - 0.15),
		WALL,
		BOARDS
	)
end
hang("MotelOffice", "MotelOffice", at(OX, FLOOR, FRONT))
wall("MotelOfficeLeft", -60, -59.3, FLOOR, HIGH)
wall("MotelOfficeSill", -59.3, -52.9, FLOOR, 2.6)
wall("MotelOfficeOver", -59.3, -52.9, 7.7, HIGH)
wall("MotelOfficePillar", -52.9, -52.1, FLOOR, HIGH)
wall("MotelOfficeLintel", -52.1, -48.6, 7.9, HIGH)
wall("MotelOfficeRight", -48.6, -48, FLOOR, HIGH)
local glass = solid("MotelGlass", v(6.4, 5.1, 0.1), at(-56.1, 5.15, FRONT - 0.2), rgb(150, 170, 170))
if glass then
	glass.Transparency, glass.Reflectance, glass.CastShadow = 0.82, 0.05, false
end
solid("MotelSideWall", v(0.4, HIGH - FLOOR, 15.7), at(RIGHT - 0.2, 5.1, 3.85), WALL, BOARDS)
solid("MotelBackWall", v(11.6, HIGH - FLOOR, 0.4), at(OX - 0.2, 5.1, BACK + 0.2), WALL, BOARDS)
-- Panelling and carpet, so that it is another place inside
for name, item in
	{
		MotelPanelBack = { v(11.5, 9.5, 0.06), at(-54.2, 5.1, BACK + 0.43) },
		MotelPanelLeft = { v(0.06, 9.5, 15.2), at(OFFICE + 0.03, 5.1, 4) },
		MotelPanelRight = { v(0.06, 9.5, 15.2), at(RIGHT - 0.43, 5.1, 4) },
	}
do
	solid(name, item[1], item[2], PANEL, BOARDS)
end
solid("MotelCarpet", v(11.5, 0.04, 15.2), at(-54.2, FLOOR + 0.02, 4), CARPET, Enum.Material.Carpet)
solid(
	"MotelCeiling",
	v(11.6, 0.2, 15.4),
	at(-54.2, HIGH - 0.1, 3.95),
	rgb(120, 114, 98),
	Enum.Material.Plaster
)
hang("MotelDoor", "MotelDoor", at(-48.75, FLOOR + 0.05, 11.55, 101))

hang("MotelDesk", "MotelDesk", at(-55, FLOOR + 0.04, 3.4))
plain("MotelDeskBlock", "MotelDesk", v(6.9, 3.5, 1.8), at(-55, 2.05, 3.45), PANEL, BOARDS)
hang("MotelDeskThings", "MotelDeskThings", at(-55, FLOOR + 0.04, 3.4))
hang("MotelKeys", "MotelKeys", at(-55, 6.3, BACK + 0.46))
hang("MotelLinenCart", "LinenCart", at(-70.3, FLOOR, 13.55))
plain("MotelLinenCartBlock", "LinenCart", v(3.4, 3.2, 1.4), at(-70.3, 1.9, 13.55), rgb(150, 148, 138))

---------------------------------------------------------------- outside it

hang("MotelSign", "MotelSign", at(-62, 0.1, 22.5, 24))
for i, x in { -3.3, 3.3 } do
	plain(
		`MotelSignPole{i}`,
		"MotelSign",
		v(0.4, 14.6, 0.4),
		at(-62, 7.4, 22.5, 24) * CFrame.new(x, 0, 0),
		rgb(86, 88, 84)
	)
end
for i, item in { { 12.4, 8.5, 3.1 }, { 9.85, 8.5, 1.95 }, { 8.3, 5.1, 0.95 } } do
	local board = plain(
		`MotelSignBoard{i}`,
		"MotelSign",
		v(item[2], item[3], 0.6),
		at(-62, item[1], 22.5, 24),
		if i == 1 then rgb(42, 86, 86) else rgb(28, 28, 30)
	)
	if board then
		board.CanCollide = false
	end
end

-- A telephone on a board of its own, beside the way to the store
solid("MotelPhoneBoard", v(2.3, 8, 0.3), at(-45.6, 4.05, 12.4), TRIM, BOARDS)
hang("MotelPhone", "PayPhone", at(-45.6, 5.35, 12.56))
local phone = plain("MotelPhoneBlock", "PayPhone", v(1.3, 2.6, 0.7), at(-45.6, 5.3, 12.9), rgb(38, 40, 44))
if phone then
	phone.CanCollide = false -- it would be a step up to the roof
end

-- The building ends where the trees begin
hang("MotelFence", "Fence", at(-89.5, 4, 12.2, 90))
plain("MotelFenceBlock", "Fence", v(3, 8, 0.4), at(-89.5, 4, 12.2), rgb(90, 92, 90))

hang("DalesTruck", "TowTruck", at(-79.5, 1.62, 43, 205))
plain("DalesTruckBlock", "TowTruck", v(6.1, 2.2, 14.2), at(-79.5, 1.5, 43, 205), rgb(142, 84, 34))
plain(
	"DalesTruckCab",
	"TowTruck",
	v(5.4, 2, 4.4),
	at(-79.5, 3.6, 43, 205) * CFrame.new(0, 0, -0.6),
	rgb(40, 42, 46)
)

---------------------------------------------------------------- Bay Three, and the coffee counter

hang("BayThree", "BayDoor", at(-15, 0.1, -26.5, 180))
local shutter = plain("BayThreeBlock", "BayDoor", v(9.3, 9, 0.35), at(-15, 4.6, -26.66), rgb(98, 104, 100))
if shutter then
	shutter.CanCollide = false
end
hang("RaysChest", "ToolChest", at(-13.1, 0.1, -27.75, 180))
plain("RaysChestBlock", "ToolChest", v(2.4, 2.4, 1.4), at(-13.1, 1.3, -27.75), rgb(138, 40, 34))

hang("CoffeeCounter", "CoffeeCounter", at(14, 0.5, -3.95))
plain("CoffeeCounterBlock", "CoffeeCounter", v(10.3, 3.43, 1.75), at(14, 2.21, -3.87), rgb(110, 60, 50))
hang("CoffeeThings", "CoffeeThings", at(14, 3.93, -3.95))
for i, x in { 11, 13.9, 16.8 } do
	hang(`CoffeeStool{i}`, "CoffeeStool", at(x, 0.5, -1.85, i * 40))
	local stool =
		plain(`CoffeeStoolBlock{i}`, "CoffeeStool", v(1.4, 2.4, 1.4), at(x, 1.7, -1.85), rgb(126, 34, 30))
	if stool then
		stool.Shape = Enum.PartType.Block
	end
end

---------------------------------------------------------------- light

-- One old tube in the office and one over the walk. With them the station has the thirty lamps it may have.
local function lamp(
	name: string,
	where: any,
	size: any,
	color: any,
	range: number,
	brightness: number,
	worn: number
)
	local part = add(name, size, where, color, Enum.Material.Neon)
	if part then
		part.CanCollide, part.CanQuery, part.CastShadow = false, false, false
		part:SetAttribute("Worn", worn)
		part:AddTag("PowerLight")
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = color, range, brightness, false
		light.Parent = part
	end
end
lamp("MotelOfficeLamp", at(-54.4, 9.72, 5.6), v(3.4, 0.12, 0.7), rgb(255, 214, 158), 19, 1.0, 0.2)
lamp("MotelWalkLamp", at(-61, 9.74, 15), v(2.4, 0.1, 0.5), rgb(244, 214, 160), 26, 1.0, 0.24)
local office = motel:FindFirstChild("MotelOfficeLamp")
if office and not office:HasTag("PlaceShadow") then -- casts real shadows while somebody is in the office
	office:AddTag("PlaceShadow")
	office:SetAttribute("ShadowMotel", 1)
	changes += 1
end

local zones = map.LightZones
local function zone(name: string, place: string, size: any, middle: any)
	if not zones:FindFirstChild(name) then
		local box = zones.Yard:Clone()
		box.Name, box.Size, box.CFrame = name, size, CFrame.new(middle)
		box:SetAttribute("Place", place)
		box.Parent = zones
		changes += 1
	end
end
local side = zones:FindFirstChild("SideWest")
if side and (side.Size - v(45, 30, 50)).Magnitude < 0.01 then -- it now begins behind the motel
	side.Size, side.CFrame = v(45, 30, 20), CFrame.new(-63.5, 15, -22)
	changes += 1
end
zone("SideWestPassage", "Yard", v(2, 30, 26), v(-41.8, 15, -1))
zone("MotelOffice", "Motel", v(11.4, 10, 15.2), v(-54.2, 5, 4))

---------------------------------------------------------------- ways

local function hidden(folder: string, name: string, where: any, tag: string, options: { [string]: any }?)
	local home = if folder == "Motel" then motel else map[folder]
	if home:FindFirstChild(name) then
		return
	end
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Anchored, part.CanTouch = name, v(1, 1, 1), where, true, false
	ghost(part)
	part:AddTag(tag)
	for key, value in options or {} do
		part:SetAttribute(key, value)
	end
	part.Parent = home
	changes += 1
end
local node = map.HuntNodes:FindFirstChild("SideWest")
if node and (node.CFrame.Position - v(-52, 3.2, 0)).Magnitude < 0.01 then
	node.CFrame = CFrame.new(-41.5, 3.2, 0)
	changes += 1
end
for name, spot in
	{
		MotelCorner = { -42.5, -12 },
		MotelPassage = { -41.5, 20.5 },
		MotelBehind = { -68, -14 },
		MotelBehindFar = { -86, -14 },
		MotelWalk = { -54, 20.5 },
		MotelWalkFar = { -84, 20.5 },
		MotelPorch = { -62, 15.3 },
		MotelPorchFar = { -82, 15.3 },
		MotelDoor = { -50.4, 15.3 },
		MotelOffice = { -50.4, 7.5 },
		MotelBehindDesk = { -50.2, 0.6 },
		MotelTruck = { -86, 36 },
		CoffeeWest = { 6.9, -6.1 },
		CoffeeEast = { 21.2, -6.1 },
	}
do
	hidden("HuntNodes", name, CFrame.new(spot[1], 3.2, spot[2]), "HuntNode")
end

---------------------------------------------------------------- weeds that would grow through a floor

for name, was in { Weeds29 = v(-46, 0, 17), Weeds33 = v(-48, 0, -4), Weeds34 = v(-57, 0, 9) } do
	local weeds = map.Neglect:FindFirstChild(name)
	if weeds and weeds:HasTag("Prop") and (weeds.CFrame.Position - was).Magnitude < 0.01 then
		weeds:RemoveTag("Prop")
		weeds:SetAttribute("Prop", nil)
		changes += 1
	end
end

---------------------------------------------------------------- where the regulars are

--[[
	A tag, ResidentSpot, for each of the eight: feet on the floor, looking along the front of the part (-Z).
	  Who    the name in ResidentConfig
	  To     where they walk to and back, if they walk
	  Seat   how high the seat is over the floor, if they sit
]]
for who, spot in
	{
		Arthur = { at(-55, 0.34, 1.35, 180) },
		Elena = { at(-65.5, 0.3, 15.5, 90), { To = v(-83.5, 0.3, 15.5) } },
		Sienna = { at(-44.1, 0.1, 13.9, 200) },
		Dale = { at(-74.6, 0.1, 42.4, -115) },
		Ray = { at(-15.6, 0.1, -29.4, -12) },
		Maren = { at(14.4, 0.5, -5.95, 180) },
		Tomasz = { at(11, 0.5, -1.85, 0), { Seat = 2.43 } },
		Briggs = { at(16.8, 0.5, -1.85, 0), { Seat = 2.43 } },
	}
do
	hidden("Motel", `Spot{who}`, spot[1], "ResidentSpot", spot[2])
	local part = motel:FindFirstChild(`Spot{who}`)
	if part:GetAttribute("Who") ~= who then
		part:SetAttribute("Who", who)
		changes += 1
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes`)
