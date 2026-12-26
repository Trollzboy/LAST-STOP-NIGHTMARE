--[[
	The icons. Each is drawn from a few plain frames on a 24 by 24 grid, so there are no pictures to upload and
	they are sharp at every size. Lines are 2 wide with round ends.

	  bar   { "bar", middle x, middle y, width, height, turn in degrees?, corner (0 to 0.5 of the short side)? }
	  ring  { "ring", middle x, middle y, width, height, 0?, corner? }   an outline

	Icons with a turned bar must not go into a scrolling list: Roblox may draw those outside the list.
	Icons.isTurned tells which.
]]
local Icons = {}

local LINE = 2

local SHAPES: { [string]: { { any } } } = {
	Book = {
		{ "ring", 12, 12, 17, 19, 0, 0.14 },
		{ "bar", 8, 12, 2, 18, 0, 0 },
		{ "bar", 14.2, 8.5, 6, 2 },
		{ "bar", 14.2, 12.5, 6, 2 },
	},
	Crew = {
		{ "bar", 8.5, 7.5, 7, 7 },
		{ "bar", 8.5, 17, 13, 8, 0, 0.45 },
		{ "bar", 18, 9.5, 5.4, 5.4 },
		{ "bar", 19, 17.7, 5.6, 6.6, 0, 0.45 },
	},
	Speech = {
		{ "ring", 12, 10, 20, 14, 0, 0.3 },
		{ "bar", 8, 18.6, 2, 6, 38 },
		{ "bar", 7.6, 10, 2.4, 2.4 },
		{ "bar", 12, 10, 2.4, 2.4 },
		{ "bar", 16.4, 10, 2.4, 2.4 },
	},
	Sound = {
		{ "bar", 4.5, 12, 4, 7, 0, 0.2 },
		{ "bar", 8.5, 12, 3, 13, 0, 0.2 },
		{ "bar", 14, 12, 2, 6 },
		{ "bar", 18, 12, 2, 11 },
		{ "bar", 22, 12, 2, 16 },
	},
	Medal = { -- reputation
		{ "ring", 12, 9, 14, 14, 0, 0.5 },
		{ "bar", 12, 9, 4.6, 4.6 },
		{ "bar", 8.8, 18.6, 2.6, 8, 18 },
		{ "bar", 15.2, 18.6, 2.6, 8, -18 },
	},
	Cash = {
		{ "ring", 12, 12, 21, 14, 0, 0.16 },
		{ "ring", 12, 12, 7.5, 7.5, 0, 0.5 },
		{ "bar", 5.4, 12, 1.8, 3 },
		{ "bar", 18.6, 12, 1.8, 3 },
	},
	Coin = {
		{ "ring", 12, 12, 19, 19, 0, 0.5 },
		{ "bar", 12, 12, 2.6, 8.5 },
	},
	Clock = {
		{ "ring", 12, 12, 19, 19, 0, 0.5 },
		{ "bar", 12, 9.2, 2, 6.5 },
		{ "bar", 14.2, 13.2, 2, 5.6, -58 },
	},
	Bolt = {
		{ "bar", 13.4, 7.2, 2.6, 11, 28 },
		{ "bar", 12, 12, 8, 2.6 },
		{ "bar", 10.6, 16.8, 2.6, 11, 28 },
	},
	Box = {
		{ "ring", 12, 13, 19, 16, 0, 0.08 },
		{ "bar", 12, 9.4, 17, 2 },
		{ "bar", 12, 13.4, 4.4, 2 },
	},
	Bed = {
		{ "bar", 3, 12.5, 2, 13 },
		{ "bar", 21, 15.5, 2, 7 },
		{ "bar", 12, 16, 18, 2 },
		{ "bar", 12, 12.4, 18, 4.6, 0, 0.3 },
		{ "bar", 7.4, 8.6, 5.6, 3, 0, 0.4 },
	},
	Cup = { -- on a saucer, with its handle and a little steam
		{ "ring", 10.4, 13, 11.6, 9.4, 0, 0.3 },
		{ "ring", 17.4, 12.4, 6, 6, 0, 0.5 },
		{ "bar", 11.4, 20.4, 17, 2 },
		{ "bar", 8.2, 5, 1.8, 4 },
		{ "bar", 12.6, 5, 1.8, 4 },
	},
	Warning = {
		{ "bar", 7.6, 12, 2.2, 18.6, 29.4 },
		{ "bar", 16.4, 12, 2.2, 18.6, -29.4 },
		{ "bar", 12, 20, 19.4, 2.2 },
		{ "bar", 12, 12.2, 2.2, 5.4 },
		{ "bar", 12, 16.8, 2.2, 2.2 },
	},
	Info = {
		{ "ring", 12, 12, 19, 19, 0, 0.5 },
		{ "bar", 12, 7.8, 2.4, 2.4 },
		{ "bar", 12, 14, 2.4, 7 },
	},
	Check = {
		{ "bar", 7.4, 14.6, 2.6, 8.4, -45 },
		{ "bar", 14.6, 12, 2.6, 15.4, 40 },
	},
	Cross = {
		{ "bar", 12, 12, 2.6, 19, 45 },
		{ "bar", 12, 12, 2.6, 19, -45 },
	},
	Left = {
		{ "bar", 11.6, 8.4, 2.8, 11, 45 },
		{ "bar", 11.6, 15.2, 2.8, 11, -45 },
	},
	Right = {
		{ "bar", 12.4, 8.4, 2.8, 11, -45 },
		{ "bar", 12.4, 15.2, 2.8, 11, 45 },
	},
	Lock = {
		{ "ring", 12, 8.4, 10, 12, 0, 0.5 },
		{ "bar", 12, 15.6, 16, 11, 0, 0.16 },
	},
	Eye = {
		{ "ring", 12, 12, 21, 13, 0, 0.5 },
		{ "bar", 12, 12, 6, 6 },
	},
	Camera = {
		{ "ring", 9.6, 12, 16, 13, 0, 0.16 },
		{ "bar", 20.4, 12, 3, 9, 0, 0.2 },
		{ "bar", 6.4, 9.2, 2.6, 2.6 },
	},
	Page = {
		{ "ring", 12, 12, 16, 20, 0, 0.1 },
		{ "bar", 12, 7.6, 8, 2 },
		{ "bar", 12, 12, 8, 2 },
		{ "bar", 10.6, 16.4, 5, 2 },
	},
	Sliders = { -- options
		{ "bar", 12, 5.5, 19, 2 },
		{ "bar", 7.5, 5.5, 5, 5 },
		{ "bar", 12, 12, 19, 2 },
		{ "bar", 16.5, 12, 5, 5 },
		{ "bar", 12, 18.5, 19, 2 },
		{ "bar", 10, 18.5, 5, 5 },
	},
	Trophy = {
		{ "ring", 12, 7.6, 20, 8, 0, 0.5 },
		{ "bar", 12, 8, 11.4, 11, 0, 0.3 },
		{ "bar", 12, 15.4, 2.6, 6 },
		{ "bar", 12, 20.4, 11, 2.8 },
	},
	Upgrade = {
		{ "bar", 12, 14, 2.6, 15 },
		{ "bar", 8.6, 7.8, 2.6, 10.4, 45 },
		{ "bar", 15.4, 7.8, 2.6, 10.4, -45 },
	},
	Wrench = { -- open at the top
		{ "bar", 12, 15.4, 4, 14.5 },
		{ "bar", 12, 8.8, 11, 4, 0, 0.3 },
		{ "bar", 7.9, 5.2, 3.6, 7.4, 0, 0.35 },
		{ "bar", 16.1, 5.2, 3.6, 7.4, 0, 0.35 },
	},
	Point = { -- the way to go: up is ahead. Turn the whole icon
		{ "bar", 12, 13.5, 3, 17 },
		{ "bar", 8.2, 7.6, 3, 11.4, 45 },
		{ "bar", 15.8, 7.6, 3, 11.4, -45 },
	},
	Refuse = {
		{ "ring", 12, 12, 20, 20, 0, 0.5 },
		{ "bar", 12, 12, 2.2, 17, -45 },
	},
	Flag = { -- report
		{ "bar", 5.6, 12, 2.2, 20 },
		{ "bar", 13.6, 8, 13, 10, 0, 0.12 },
	},
	Barcode = {
		{ "bar", 3.4, 12, 2, 15, 0, 0 },
		{ "bar", 7.2, 12, 1.4, 15, 0, 0 },
		{ "bar", 11, 12, 2.8, 15, 0, 0 },
		{ "bar", 15, 12, 1.4, 15, 0, 0 },
		{ "bar", 17.8, 12, 1.4, 15, 0, 0 },
		{ "bar", 21, 12, 2, 15, 0, 0 },
	},
	Card = {
		{ "ring", 12, 12, 21, 15, 0, 0.16 },
		{ "bar", 12, 9.4, 19, 3, 0, 0 },
		{ "bar", 7.4, 15.2, 5, 2 },
	},
	Exit = {
		{ "bar", 14, 12, 15, 2.4 },
		{ "bar", 8.4, 8.6, 2.4, 9.6, 45 },
		{ "bar", 8.4, 15.4, 2.4, 9.6, -45 },
	},
	Aid = {
		{ "bar", 12, 12, 5.6, 18, 0, 0.2 },
		{ "bar", 12, 12, 18, 5.6, 0, 0.2 },
	},
	Target = { -- goals
		{ "ring", 12, 12, 20, 20, 0, 0.5 },
		{ "ring", 12, 12, 11, 11, 0, 0.5 },
		{ "bar", 12, 12, 3.4, 3.4 },
	},
	List = {
		{ "bar", 4.6, 6, 3, 3 },
		{ "bar", 4.6, 12, 3, 3 },
		{ "bar", 4.6, 18, 3, 3 },
		{ "bar", 14.6, 6, 12, 2.2 },
		{ "bar", 14.6, 12, 12, 2.2 },
		{ "bar", 14.6, 18, 12, 2.2 },
	},
	Touch = {
		{ "ring", 12, 12, 20, 20, 0, 0.5 },
		{ "bar", 12, 12, 9, 9 },
	},
	Run = { -- two arrows forward
		{ "bar", 7.4, 8.4, 2.6, 10, -45 },
		{ "bar", 7.4, 14.8, 2.6, 10, 45 },
		{ "bar", 15.4, 8.4, 2.6, 10, -45 },
		{ "bar", 15.4, 14.8, 2.6, 10, 45 },
	},
	Crouch = { -- down to the floor
		{ "bar", 12, 7.2, 2.6, 9 },
		{ "bar", 8.8, 11.2, 2.6, 9, -45 },
		{ "bar", 15.2, 11.2, 2.6, 9, 45 },
		{ "bar", 12, 19.6, 17, 2.6 },
	},
	Light = { -- a flashlight, shining up
		{ "ring", 12, 11, 11, 5.6, 0, 0.25 },
		{ "ring", 12, 17.6, 6.4, 8.6, 0, 0.2 },
		{ "bar", 12, 4, 2.2, 5 },
		{ "bar", 5.8, 5, 2.2, 5, -35 },
		{ "bar", 18.2, 5, 2.2, 5, 35 },
	},
	Dot = { { "bar", 12, 12, 9, 9 } },
	Person = {
		{ "bar", 12, 7.6, 8.4, 8.4 },
		{ "bar", 12, 18.4, 17, 10, 0, 0.45 },
	},
}

local function draw(shape: { any }, size: number, color: Color3): Frame
	local kind, x, y, w, h, turn, corner = table.unpack(shape)
	local isRing = kind == "ring"
	local inset = if isRing then 2 * LINE else 0 -- the outline is drawn around the frame
	local part = Instance.new("Frame")
	part.Name = if isRing then "Ring" else "Bar"
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale(x / 24, y / 24)
	part.Size = UDim2.fromScale((w - inset) / 24, (h - inset) / 24)
	part.Rotation = turn or 0
	part.BorderSizePixel = 0
	part.BackgroundColor3 = color
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(corner or 0.5, 0)
	round.Parent = part
	if isRing then
		part.BackgroundTransparency = 1
		local line = Instance.new("UIStroke")
		line.Thickness = LINE * size / 24
		line.Color = color
		line.Parent = part
	end
	return part
end

local function fill(icon: Frame, name: string, color: Color3)
	local shapes = SHAPES[name]
	assert(shapes, `There is no icon called {name}`)
	for _, child in icon:GetChildren() do
		child:Destroy()
	end
	for _, shape in shapes do
		draw(shape, icon.Size.Y.Offset, color).Parent = icon
	end
	icon:SetAttribute("Icon", name)
	icon:SetAttribute("Color", color)
end

-- A square frame with the icon in it, `size` units wide.
function Icons.new(name: string, size: number, color: Color3, properties: { [string]: any }?): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(size, size)
	fill(icon, name, color)
	for key, value in properties or {} do
		(icon :: any)[key] = value
	end
	return icon
end

-- Changes what an icon shows, only if it is different.
function Icons.set(icon: Frame, name: string, color: Color3)
	if icon:GetAttribute("Icon") ~= name then
		fill(icon, name, color)
	elseif icon:GetAttribute("Color") ~= color then
		icon:SetAttribute("Color", color)
		for _, part in icon:GetChildren() do
			local line = part:FindFirstChildOfClass("UIStroke")
			if line then
				line.Color = color
			else
				(part :: Frame).BackgroundColor3 = color
			end
		end
	end
end

function Icons.isTurned(name: string): boolean
	for _, shape in SHAPES[name] do
		if (shape[6] or 0) ~= 0 then
			return true
		end
	end
	return false
end

Icons.Shapes = SHAPES

return Icons
