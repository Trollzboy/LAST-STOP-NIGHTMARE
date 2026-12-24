--[[
	Puts what the crews and the first clerk left behind into an existing assets/Map.rbxm, in a new folder,
	Story. Nothing that is there already is moved, removed or restyled. docs/CLUES.md says what each thing means.

	Four kinds of parts:
	  hang    unseen, never solid: carries a prop of LastStopStory.fbx
	  plain   a simple shape, hidden once its prop is there. Solid only if it can be bumped into
	  sheet   unseen, never solid: carries writing or marks, which need no import
	  glow    the lit part of a lamp
	Attributes that the game reads, on parts with the tag Scene:
	  FromNight, ToNight, NotNight   on which nights it is there. Without them, always
	  Crew     only there with at least this many players
	  Shows    "Board", "Town" or "Tally": the game fills in the words. See Config/SceneConfig
	  Calm     a lamp that is out while the Attendant is out
	Things already there stay as they are, so changes made in Studio are kept, and running it twice does nothing
	the second time. To get rid of something, set its attribute Prop to "None" or empty its words; deleted things
	come back.   Run after patch-map-light:  lune run tools/patch-map-story
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Instance, Color3, UDim2 =
	roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Color3, roblox.UDim2
local Enum = roblox.Enum
local rgb, v = Color3.fromRGB, Vector3.new
local PATH = "assets/Map.rbxm"
local map = roblox.deserializeModel(fs.readFile(PATH))[1]
local changes = 0

local folder = map:FindFirstChild("Story")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Story"
	folder.Parent = map
	changes += 1
end

local RED_PEN = rgb(176, 34, 28) -- only ever the first clerk's
local INK = rgb(24, 22, 24)

---------------------------------------------------------------- parts

local function at(x: number, y: number, z: number, turn: number?)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
end

-- Returns nil if there is one already.
local function add(name: string, cframe, size, scene: { [string]: any }?)
	if folder:FindFirstChild(name) then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	if scene then
		part:AddTag("Scene")
		for attribute, value in scene do
			part:SetAttribute(attribute, value)
		end
	end
	part.Parent = folder
	changes += 1
	return part
end

local function unseen(name: string, cframe, size, scene)
	local part = add(name, cframe, size, scene)
	if part then
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		part.Transparency = 1
	end
	return part
end

local function hang(name: string, prop: string, cframe, options: { [string]: any }?, scene)
	local part = unseen(name, cframe, v(0.2, 0.2, 0.2), scene)
	if part then
		part:SetAttribute("Prop", prop)
		for attribute, value in options or {} do
			part:SetAttribute(attribute, value)
		end
		part:AddTag("Prop")
	end
end

local function plain(name: string, prop: string, cframe, size, color, isSolid: boolean?)
	local part = add(name, cframe, size)
	if part then
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = isSolid == true
		part.CanQuery = isSolid == true
		part:SetAttribute("CoveredBy", prop)
		part:AddTag("PropCover")
	end
end

-- `from` is where its light comes from, if not from its middle.
local function glow(name: string, cframe, size, shape, color, light, scene, from)
	local part = add(name, cframe, size, scene)
	if part then
		part.Shape = shape
		part.Material = Enum.Material.Neon
		part.Color = color
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		local lamp = Instance.new("PointLight")
		lamp.Color = light.Color
		lamp.Range = light.Range
		lamp.Brightness = light.Brightness
		lamp.Shadows = false
		if from then
			local spot = Instance.new("Attachment")
			spot.CFrame = CFrame.new(from)
			spot.Parent = part
			lamp.Parent = spot
		else
			lamp.Parent = part
		end
	end
end

---------------------------------------------------------------- writing and marks

local PIXELS = 50 -- for each stud

local function sheet(name: string, cframe, width: number, height: number, options, scene)
	local part = unseen(name, cframe, v(width, height, 0.02), scene)
	if not part then
		return nil
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Marks"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = options.shine or 1
	gui.MaxDistance = options.seen or 70
	gui.Parent = part
	return gui
end

-- For what lies on the floor: its top is towards -Z, unless turned.
local function flat(x: number, y: number, z: number, turn: number?)
	return at(x, y, z, turn) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local FONTS = {
	Pen = roblox.Font.fromEnum(Enum.Font.PermanentMarker),
	Locker = roblox.Font.new("rbxasset://fonts/families/Kalam.json", Enum.FontWeight.Bold),
	Storage = roblox.Font.fromEnum(Enum.Font.PatrickHand),
	Bins = roblox.Font.fromEnum(Enum.Font.IndieFlower),
	Sign = roblox.Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
}

-- In studs, from the sheet's top left corner. `tall` is the size of the letters' line.
local function write(gui, name: string, text: string, x, y, width, tall, look)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(x * PIXELS, y * PIXELS)
	label.Size = UDim2.fromOffset(width * PIXELS, tall * 1.3 * PIXELS)
	label.FontFace = look.font
	label.Text = text
	label.TextSize = tall * PIXELS
	label.TextColor3 = look.color
	label.TextTransparency = look.fade or 0
	label.TextWrapped = look.wraps or false
	label.TextXAlignment = look.align or Enum.TextXAlignment.Center
	label.Rotation = look.turn or 0
	if look.isBold then -- an outline in the same colour, for letters too thin to read from afar
		label.TextStrokeColor3 = look.color
		label.TextStrokeTransparency = 0.4
	end
	label.Parent = gui
	return label
end

local function line(gui, name: string, x0, y0, x1, y1, width, color, fade: number)
	local mark = Instance.new("Frame")
	mark.Name = name
	mark.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	mark.BackgroundColor3 = color
	mark.BackgroundTransparency = fade
	mark.BorderSizePixel = 0
	mark.Position = UDim2.fromOffset((x0 + x1) / 2 * PIXELS, (y0 + y1) / 2 * PIXELS)
	mark.Size = UDim2.fromOffset(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) * PIXELS, width * PIXELS)
	mark.Rotation = math.deg(math.atan2(y1 - y0, x1 - x0))
	mark.Parent = gui
	return mark
end

local function oval(gui, x, y, width, height, color, fade: number, turn: number?)
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	mark.BackgroundColor3 = color
	mark.BackgroundTransparency = fade
	mark.BorderSizePixel = 0
	mark.Position = UDim2.fromOffset(x * PIXELS, y * PIXELS)
	mark.Size = UDim2.fromOffset(width * PIXELS, height * PIXELS)
	mark.Rotation = turn or 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = roblox.UDim.new(0.5, 0)
	corner.Parent = mark
	mark.Parent = gui
end

-- One shoe sole, its toes towards the top of the sheet when `turn` is 0.
local function sole(gui, x, y, long, color, fade, turn: number)
	local a = math.rad(turn)
	local function put(along, width, length)
		oval(gui, x + math.sin(a) * along, y - math.cos(a) * along, width, length, color, fade, turn)
	end
	put(long * 0.17, long * 0.36, long * 0.66)
	put(-long * 0.335, long * 0.29, long * 0.33)
end

local seed = 1989
local function random(low: number, high: number): number
	seed = (seed * 16807) % 2147483647
	return low + (high - low) * seed / 2147483647
end

---------------------------------------------------------------- the road

-- Closed since 1989. One barrier still stands; the other has been pushed aside, because they keep coming.
for i, where in { at(-97.5, 0.1, 104.2, 86), at(-99.5, 0, 79.4, 34) } do
	local name = if i == 1 then "BarrierStanding" else "BarrierAside"
	hang(name, "RoadBarrier", where)
	for row, y in { 1.1, 2.35 } do
		plain(
			`{name}Board{row}`,
			"RoadBarrier",
			where * CFrame.new(0, y, 0),
			v(8.4, 0.72, 0.4),
			rgb(196, 122, 66)
		)
	end
	plain(`{name}Plate`, "RoadBarrier", where * CFrame.new(0, 4.15, 0), v(6.8, 2.1, 0.44), rgb(206, 200, 184))
	for side, turn in { Near = 0, Far = 180 } do
		local gui = sheet(
			`{name}{side}`,
			where * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 4.15, 0.25),
			6,
			1.9,
			{ shine = 0.6, seen = 90 }
		)
		if gui then
			local look = { font = FONTS.Sign, color = rgb(28, 26, 26) }
			write(gui, "Closed", "ROAD CLOSED", 0, -0.16, 6, 1.16, look)
			write(gui, "Since", "FROM 1 NOVEMBER 1989", 0, 1.2, 6, 0.52, look)
		end
	end
end
glow(
	"BarrierLamp",
	at(-97.5, 0.1, 104.2, 86) * CFrame.new(3, 5.68, 0),
	v(0.42, 0.42, 0.42),
	Enum.PartType.Ball,
	rgb(255, 160, 58),
	{ Color = rgb(255, 170, 86), Range = 16, Brightness = 1.6 },
	nil,
	v(-1.6, -0.1, 3)
)

-- He counts the town, too. Four never came home; the game goes on from there.
do
	local SCALE = 0.85
	local where = at(74, 0, 80.6, -90)
	hang("TownSign", "TownSign", where, { PropScale = v(SCALE, SCALE, SCALE) })
	for i, x in { -2.9, 2.9 } do
		plain(
			`TownSignPost{i}`,
			"TownSign",
			where * CFrame.new(x * SCALE, 3.18, -0.2),
			v(0.42, 6.36, 0.3),
			rgb(112, 92, 68),
			true
		)
	end
	plain(
		"TownSignBoard",
		"TownSign",
		where * CFrame.new(0, 5.4 * SCALE, 0),
		v(7.14, 3.06, 0.09),
		rgb(34, 78, 58),
		true
	)
	local gui = sheet(
		"TownSignWords",
		where * CFrame.new(0, 5.4 * SCALE, 0.115 * SCALE),
		6.5,
		2.5,
		{ shine = 0.6, seen = 90 },
		{ Shows = "Town" }
	)
	if gui then
		local white = { font = FONTS.Sign, color = rgb(222, 218, 200) }
		write(gui, "Name", "HOLLOW CREEK", 0, -0.14, 6.5, 1.2, white)
		white.align = Enum.TextXAlignment.Left
		write(gui, "People", "POP. 2,140", 0.35, 1.36, 3, 0.82, white)
		line(gui, "Crossed", 1.45, 2, 2.95, 1.8, 0.1, RED_PEN, 0.05)
		write(gui, "Count", "2,136", 3.45, 1.16, 2.9, 1.05, { font = FONTS.Pen, color = RED_PEN, turn = -4 })
	end
end

---------------------------------------------------------------- one night of crew 15

-- "It caught me behind the pumps. I remember being carried." One shoe came off there; the other was put down
-- neatly in the backroom, by whoever carried them.
hang("LostShoe", "Shoe", at(12.4, 0.36, 51.1, 128) * CFrame.Angles(0, 0, math.rad(84)))
hang("Blanket", "Blanket", at(-7.9, 0.51, -16.9), { PropShadow = false })
hang("FoldedJacket", "FoldedJacket", at(-7.88, 0.735, -19.6, 4))
hang("KeptShoe", "Shoe", at(-6.05, 0.75, -15.1, 176))

---------------------------------------------------------------- the backroom

-- A mug for each of you, and from the second night one more.
for i, spot in { { 13.35, -13.25, 40 }, { 12.55, -13.4, 150 }, { 13.5, -12.4, -30 }, { 12.75, -12.6, 80 } } do
	hang(`Mug{i}`, "Mug", at(spot[1], 3.745, spot[2], spot[3]), { PropShadow = false }, { Crew = i })
end
hang("MugOneMore", "MugRed", at(12.3, 3.745, -11.0, -60), { PropShadow = false }, { FromNight = 2 })

-- Straight ahead of where a shift begins
plain("NightBoardPanel", "NightBoard", at(-3.6, 6.2, -8.55, 180), v(5.24, 3.12, 0.1), rgb(206, 206, 198))
hang("NightBoard", "NightBoard", at(-3.6, 6.2, -8.57, 180), { PropShadow = false })
do
	local gui = sheet("NightBoardWords", at(-3.6, 6.24, -8.645, 180), 4.8, 2.6, {}, { Shows = "Board" })
	if gui then
		local pen = { font = FONTS.Pen, color = RED_PEN, align = Enum.TextXAlignment.Left }
		write(gui, "Night", "Night 1", 0.12, -0.04, 4.5, 0.66, pen)
		pen.wraps, pen.turn = true, -1.2
		local words = write(gui, "Line", "First night? Go slow. They will wait.", 0.12, 0.8, 4.56, 0.6, pen)
		words.Size = UDim2.fromOffset(4.56 * PIXELS, 1.82 * PIXELS)
		words.TextYAlignment = Enum.TextYAlignment.Top
	end
end

-- How many nights each crew lasted. The last row is yours: the game shows as many strokes as you have earned.
do
	local gui = sheet("Tally", at(15.47, 6, -16.75, -90), 4.4, 3.9, {}, { Shows = "Tally" })
	if gui then
		local STEP, TALL = 0.3, 0.5
		for row, crew in { { 12, 4 }, { 13, 6 }, { 14, 1 }, { 15, 4 }, { 16, 7 } } do
			local y = 0.1 + (row - 1) * 0.76
			local pen = { font = FONTS.Pen, color = RED_PEN, align = Enum.TextXAlignment.Left }
			write(gui, `Crew{crew[1]}`, `{crew[1]}`, 0.1, y - 0.08, 1, 0.62, pen)
			for i = 1, crew[2] do
				local group, place = (i - 1) // 5, (i - 1) % 5
				local x = 1.35 + group * (STEP * 4 + 0.5) + place * STEP
				local name = if crew[1] == 16 then `Mine{i}` else "Stroke"
				local mark
				if place == 4 then -- across the four before it
					mark = line(
						gui,
						name,
						x - STEP * 4.5,
						y + TALL * 0.9,
						x - STEP * 0.4,
						y + 0.06,
						0.08,
						RED_PEN,
						0.04
					)
				else
					local lean = random(-0.05, 0.05)
					mark = line(
						gui,
						name,
						x + lean,
						y + random(-0.02, 0.04),
						x - lean,
						y + TALL,
						0.08,
						RED_PEN,
						0.04
					)
				end
				mark.Visible = crew[1] ~= 16
			end
		end
	end
end

---------------------------------------------------------------- the first clerk

hang("TapeShelf", "TapeShelf", at(35.08, 6.6, -15.5, -90), { PropShadow = false })
hang(
	"ClerkFrame",
	"ClerkFrame",
	at(35.4, 6.4, 16.9, -90),
	{ PropShadow = false, PropScale = v(1.25, 1.25, 1) }
)
plain("CrewPhotosBoard", "CrewPhotos", at(-11.7, 6.7, -431.42), v(7.56, 4.72, 0.16), rgb(92, 62, 38))
hang("CrewPhotos", "CrewPhotos", at(-11.7, 6.7, -431.41), { PropShadow = false })

-- Four of them waited here with their backs to him, on the night he was too tired to refuse.
do
	local gui = sheet("BackwardsShoes", flat(18.95, 0.52, 3.9), 2, 6.4, { seen = 50 })
	if gui then
		local stain = rgb(34, 27, 22)
		for i, one in { { 0.75, 0.92, 3 }, { 2.2, 0.6, -5 }, { 3.45, 0.52, 6 }, { 5.1, 1.0, -3 } } do
			for side = -1, 1, 2 do -- toes towards the door, away from the counter
				local spread = one[2] * 0.27
				sole(
					gui,
					1 + (i % 2) * 0.12,
					one[1] + side * spread,
					one[2],
					stain,
					0.42,
					-90 + one[3] + side * 5
				)
			end
		end
	end
end

-- He has tried to clock out every morning since.
do
	local gui = sheet("WornFloor", flat(0, 0.52, -428.7), 4, 3, { seen = 50 })
	if gui then
		local bare = rgb(132, 88, 54)
		for i = 1, 4 do
			oval(gui, 2, 1.45, 3.7 - i * 0.62, 2.7 - i * 0.44, bare, 0.8)
		end
		for side = -1, 1, 2 do
			sole(gui, 2 + side * 0.34, 1.35, 1.25, bare, 0.45, side * 7)
		end
	end
end

-- Something has been at this wall for years, on both sides of the door. Except where someone always stands.
do
	-- Whether a spot is on the shape of a man, `x` from his middle and `y` up from his soles
	local function isHim(x: number, y: number): boolean
		x = math.abs(x)
		if y > 4.75 then
			return (x / 0.56) ^ 2 + ((y - 5.3) / 0.68) ^ 2 < 1
		elseif y > 2.6 then
			return x < 1.02 - math.max(0, y - 4.3) * 1.3
		end
		return x < 0.7
	end
	-- One stroke, leaving out the pieces that `isClear` says no to
	local function stroke(
		gui,
		x: number,
		y: number,
		slant: number,
		long: number,
		isClear: (number, number) -> boolean
	)
		local width, fade = random(0.035, 0.07), random(0.12, 0.45)
		local began: number? = nil
		for step = 0, 21 do
			local k = step / 20 * long
			local isGood = step <= 20 and isClear(x + slant * k, y + k)
			if isGood and not began then
				began = k
			elseif not isGood and began then
				local last = k - long / 20
				if last - began > 0.14 then
					line(
						gui,
						"Scratch",
						x + slant * began,
						y + began,
						x + slant * last,
						y + last,
						width,
						rgb(38, 32, 28),
						fade
					)
				end
				began = nil
			end
		end
	end
	local LOW, HEIGHT = 0.3, 7.6
	for name, wall in
		{
			-- The wall's outside, seen from the yard: left and right change places
			ScratchesHandle = { from = 5.95, to = 10.2, him = 8.05, across = 7, down = 9, share = 1 },
			ScratchesHinge = { from = -5.4, to = 0.05, across = 6, down = 4, share = 0.6 },
		}
	do
		local width = wall.to - wall.from
		local where = at((wall.from + wall.to) / 2, LOW + HEIGHT / 2, -26.53, 180)
		local gui = sheet(name, where, width, HEIGHT, { seen = 60 })
		if not gui then
			continue
		end
		local function isClear(x: number, y: number): boolean
			return x > 0.05
				and x < width - 0.05
				and y > 0.05
				and y < HEIGHT - 0.05
				and not (wall.him and isHim(wall.to - x - wall.him, HEIGHT - y))
		end
		for column = 0, wall.across - 1 do
			for row = 0, wall.down - 1 do
				local x = (column + random(-0.25, 0.75)) * width / wall.across
				local y = (row + random(-0.3, 0.5)) * HEIGHT / wall.down
				local long, slant = random(0.8, 1.35), random(-0.42, 0.42)
				if random(0, 1) > wall.share then
					continue
				end
				for claw = 0, 2 do
					stroke(
						gui,
						x + claw * 0.17,
						y + random(-0.12, 0.12),
						slant,
						long * random(0.8, 1),
						isClear
					)
				end
			end
		end
	end
end

-- The shed is where he lives. The lantern is out while he is.
local FLAME = { Color = rgb(255, 178, 96), Range = 13, Brightness = 1 }
for name, spot in
	{
		ShedLantern = { where = at(-8.15, 4.9, -79.62), scene = { NotNight = 7 } },
		CarLantern = { where = at(-29.2, 0.85, -47.1, 30), scene = { FromNight = 7, ToNight = 7 } },
	}
do
	hang(name, "Lantern", spot.where, { PropShadow = false }, spot.scene)
	local scene = table.clone(spot.scene)
	scene.Calm = true
	glow(
		`{name}Glass`,
		spot.where * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2),
		v(0.5, 0.34, 0.34),
		Enum.PartType.Cylinder,
		rgb(255, 190, 112),
		FLAME,
		scene
	)
end

-- His car, where he parked it on 3 November 1989. On the last night there is a suitcase beside it.
do
	local where = at(-36, 1.6, -51.9)
	hang("HaleCar", "HaleCar", where)
	plain(
		"HaleCarBody",
		"HaleCar",
		where * CFrame.new(0, -0.35, 0),
		v(6.1, 2.3, 14.3),
		rgb(134, 142, 134),
		true
	)
	plain("HaleCarCabin", "HaleCar", where * CFrame.new(0, 1.8, 1), v(4.8, 2, 6), rgb(120, 124, 116), true)
	hang("Suitcase", "Suitcase", at(-31.3, 1.01, -46.3, 24), nil, { FromNight = 7, ToNight = 7 })
end

---------------------------------------------------------------- what earlier crews wrote where they hid

for name, note in
	{
		HidLocker = {
			where = at(-3.35, 5.7, -25.47),
			size = { 5.5, 2.5 },
			font = FONTS.Locker,
			lines = { "HE KNEW I WAS IN HERE.", "HE TURNED OFF THE LIGHT", "AND LEFT." },
			tall = 0.62,
			turn = -2,
		},
		HidStorage = {
			where = at(-27, 5.6, -25.47),
			size = { 5.2, 1.9 },
			font = FONTS.Storage,
			lines = { "COUNTED TO 100.", "HE HUMMED THE WHOLE TIME." },
			tall = 0.62,
			turn = 2,
		},
		HidBins = {
			where = at(25.7, 5.4, -26.53, 180),
			size = { 6.6, 2 },
			font = FONTS.Bins,
			lines = { "HE WALKED RIGHT PAST ME.", "HE WAS WATCHING THE TREES." },
			tall = 0.62,
			turn = -1,
		},
	}
do
	local gui = sheet(name, note.where, note.size[1], note.size[2], { seen = 60 })
	if gui then
		for i, text in note.lines do
			write(
				gui,
				`Line{i}`,
				text,
				0.1,
				0.05 + (i - 1) * note.tall * 1.32,
				note.size[1] - 0.2,
				note.tall,
				{
					font = note.font,
					color = INK,
					fade = 0.08,
					align = Enum.TextXAlignment.Left,
					turn = note.turn,
					isBold = true,
				}
			)
		end
	end
end

if changes == 0 then
	print("Nothing to do: the map already has all of it.")
else
	fs.writeFile(PATH, roblox.serializeModel({ map }))
	print(`Patched {PATH}: {changes} changes`)
end
