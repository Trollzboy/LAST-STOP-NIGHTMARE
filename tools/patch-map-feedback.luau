--[[
	After the first evening in Studio: the lamps are weaker, the name of the station is large enough to read, and the
	entrance doors slide in front of the wall and not inside it. Nothing is removed. What was changed in Studio since
	is left alone, and running it twice does nothing the second time.
	Run last:  lune run tools/patch-map-feedback
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local function near(a: number, b: number, within: number?): boolean
	return math.abs(a - b) < (within or 0.01)
end

---------------------------------------------------------------- lamps

-- { where it is, seen from above; how bright it was; how bright it is; how much of its colour the glowing tube keeps }
-- Two tubes over the shelves have nearly died, so there is a dark side to the store. The register is the lightest spot.
local LAMPS = {
	-- The store
	{ 28, 13, 1.05, 0.55 },
	{ 28, 0, 0.9, 0.26 },
	{ 10, 13, 1, 0.42 },
	{ 10, 0, 0.9, 0.3 },
	{ -8, 13, 1, 0.4 },
	{ -8, 0, 0.85, 0.08, 0.3 },
	{ -26, 13, 0.85, 0.08, 0.3 },
	{ -26, 0, 0.55, 0.36 },
	{ 26, -17, 0.75, 0.46 },
	{ 3, -17, 0.68, 0.25 },
	{ -23, -17, 0.8, 0.42 },
	{ 3, -28, 1.9, 0.95 },
	-- Under the canopy, and on the road
	{ 22, 55, 1.5, 0.52 },
	{ 22, 41, 1.5, 0.52 },
	{ 2, 55, 1.5, 0.52 },
	{ 2, 41, 1.5, 0.52 },
	{ 22, 41, 0.55, 0.16 },
	{ 2, 41, 0.55, 0.16 },
	{ 64, 62, 2.7, 2 },
	{ -76, 62, 2.7, 2 },
	-- The lobby
	{ 8, -420, 1, 0.75 },
	{ -8, -420, 1, 0.75 },
}
local TUBE = 0.6 -- the same, for most

for _, light in map:GetDescendants() do
	if not light:IsA("Light") or light.Parent.Name ~= "LightFixture" then
		continue
	end
	local part = light.Parent
	local at = part.CFrame.Position
	for _, lamp in LAMPS do
		if near(at.X, lamp[1], 1) and near(at.Z, lamp[2], 1) and near(light.Brightness, lamp[3]) then
			light.Brightness = lamp[4]
			if not part:GetAttribute("Toned") then
				local keeps = lamp[5] or TUBE
				part.Color = Color3.new(part.Color.R * keeps, part.Color.G * keeps, part.Color.B * keeps)
				part:SetAttribute("Toned", true)
			end
			changes += 1
			break
		end
	end
end
for name, change in
	{ RefrigeratorGlass = { 0.9, 0.42 }, MotelWalkLamp = { 1, 0.75 }, MotelOfficeLamp = { 1, 0.75 } }
do
	for _, part in map:GetDescendants() do
		local light = part.Name == name and part:FindFirstChildWhichIsA("Light")
		if light and near(light.Brightness, change[1]) then
			light.Brightness = change[2]
			changes += 1
		end
	end
end

---------------------------------------------------------------- the name

--[[
	Roblox draws no letter higher than 100 pixels. With 40 pixels for each stud that was two and a half studs on a
	board of four and a half. Fewer pixels for each stud make the same letters larger.
]]
local LARGE = { StoreSign = 20, CanopySign = 14 }
local GLOW = 1.5

local function write(sign: any, pixels: number)
	local gui = sign:FindFirstChildWhichIsA("SurfaceGui")
	local label = gui:FindFirstChildWhichIsA("TextLabel")
	gui.PixelsPerStud, gui.Brightness = pixels, GLOW
	label.Text = "LAST STOP"
	changes += 1
end

local roofSign = map:FindFirstChild("StoreSign", true)
if roofSign and near(roofSign:FindFirstChildWhichIsA("SurfaceGui").PixelsPerStud, 40) then
	write(roofSign, LARGE.StoreSign)
end

-- From the road the canopy hides the sign on the roof. So there is a larger one on top of the canopy.
local canopy = map:FindFirstChild("CanopyRoof", true)
if roofSign and canopy and not map:FindFirstChild("CanopySign", true) then
	local stretch = Vector3.new(1.4, 1.45, 1)
	local sign = roofSign:Clone()
	sign.Name = "CanopySign"
	sign.Size = Vector3.new(30 * stretch.X, 4.5 * stretch.Y, sign.Size.Z)
	sign.CFrame = CFrame.new(
		canopy.CFrame.Position.X,
		canopy.CFrame.Position.Y + canopy.Size.Y / 2 + 0.3 + sign.Size.Y / 2,
		canopy.CFrame.Position.Z + canopy.Size.Z / 2 - 0.5
	)
	sign:SetAttribute("PropScale", stretch)
	sign:SetAttribute("PropStep", Vector3.new(10 * stretch.X, 0, 0))
	local glow = sign:FindFirstChild("SignGlow")
	if glow then
		glow:Destroy() -- its letters glow. One lamp less for phones
	end
	sign.Parent = canopy.Parent
	write(sign, LARGE.CanopySign)
end

---------------------------------------------------------------- the entrance

for _, door in map:GetDescendants() do
	if door.Name == "EntranceDoor" and near(door.CFrame.Position.Z, 20.65) then
		door.CFrame += Vector3.new(0, 0, 0.25)
		changes += 1
	end
end

if changes > 0 then
	fs.writeFile(PATH, roblox.serializeModel({ map }))
end
print(`{changes} changes made to {PATH}`)
