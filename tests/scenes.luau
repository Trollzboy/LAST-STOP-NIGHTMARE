--[[
	What the station itself tells players: the things in the map's Story folder. That they say what docs/STORY.md
	says, can be read, are in nobody's way, and change with the nights.
	Run: rojo build -o build/LastStop.rbxl && lune run tests/scenes
	Whether they are noticed and understood can only be learned from people playing.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Check = require("./check")
local Engine = require("./engine")
local Layout = require("./layout")
local Manifest = require("./load")("src/shared/Config/PropManifest")
local NightConfig = require("../src/shared/Config/NightConfig")
local PageConfig = require("../src/shared/Config/PageConfig")
local Play = require("./play")
local PropFit = require("./load")("src/shared/Logic/PropFit")
local SceneConfig = require("../src/shared/Config/SceneConfig")
local Scenes = require("../src/shared/Logic/Scenes")
local StoryConfig = require("../src/shared/Config/StoryConfig")
local case, equal, near = Check.case, Check.equal, Check.near

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local v = Vector3.new

local map = roblox.deserializeModel(fs.readFile("assets/Map.rbxm"))[1]
local folder = map:FindFirstChild("Story")

local function page(id: string): any
	for _, one in PageConfig do
		if one.Id == id then
			return one
		end
	end
	error(`No page {id}`)
end
local function sheets(): { any }
	local found = {}
	for _, part in folder:GetChildren() do
		local gui = part:FindFirstChildWhichIsA("SurfaceGui")
		if gui then
			table.insert(found, { part = part, gui = gui })
		end
	end
	return found
end

---------------------------------------------------------------- the story

case("nights: everything is there on some night, and only then", function()
	equal(Scenes.isThere({}, 1, 1), true)
	local late = { FromNight = 2 }
	equal(Scenes.isThere(late, 1, 1), false)
	equal(Scenes.isThere(late, 8, 1), true)
	local once = { FromNight = 7, ToNight = 7 }
	equal(Scenes.isThere(once, 6, 1), false)
	equal(Scenes.isThere(once, 7, 1), true)
	equal(Scenes.isThere(once, 8, 1), false)
	equal(Scenes.isThere({ NotNight = 7 }, 7, 1), false)
	equal(Scenes.isThere({ Crew = 3 }, 1, 2), false)
	equal(Scenes.isThere({ Crew = 3 }, 1, 3), true)
	for _, part in folder:GetChildren() do
		local seen = 0
		for night in NightConfig do
			seen += if Scenes.isThere(part:GetAttributes(), night, 4) then 1 else 0
		end
		assert(seen > 0, `{part.Name} is never there`)
		local a = part:GetAttributes()
		local isScene = (a.FromNight or a.ToNight or a.NotNight or a.Crew or a.Shows or a.Calm) ~= nil
		equal(part:HasTag("Scene"), isScene, `{part.Name}: the tag goes with the attributes`)
	end
	-- He has one lantern: always somewhere, never in two places
	for night in NightConfig do
		local shed = Scenes.isThere(folder.ShedLantern:GetAttributes(), night, 1)
		equal(Scenes.isThere(folder.CarLantern:GetAttributes(), night, 1), not shed, `night {night}`)
	end
end)

case("the whiteboard has one short line for each night", function()
	equal(#SceneConfig.Board, #NightConfig)
	for night in NightConfig do
		local title, words = Scenes.board(night)
		equal(title, if night <= StoryConfig.LastNight then `Night {night}` else NightConfig[night].Title)
		assert(#words <= 48, `night {night}: {#words} letters`)
	end
end)

case("the tally agrees with the tape log, and the last row is this crew's", function()
	local log = table.concat(page("TapeLog").Lines, " ")
	local numbers = { one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7 }
	local gui = folder.Tally.Marks
	-- What is on the labels of the tapes is baked into their picture, so it is read from the model's source
	local shelf = {}
	for n in fs.readFile("tools/props/traces.py"):match("\nNIGHTS = %((.-)%)"):gmatch("%d+") do
		table.insert(shelf, tonumber(n))
	end
	equal(#shelf, 15, "crews with a tape")
	local rows, checked = {}, 0
	for _, label in gui:GetChildren() do
		if label:IsA("TextLabel") then
			table.insert(
				rows,
				{ crew = tonumber(label.Text), y = label.Position.Y.Offset, strokes = 0, mine = 0 }
			)
		end
	end
	for _, mark in gui:GetChildren() do
		if mark:IsA("Frame") then
			for _, row in rows do
				if math.abs(mark.Position.Y.Offset - row.y - 17) < 12 then
					row.strokes += 1
					row.mine += if mark.Name:find("^Mine") then 1 else 0
				end
			end
		end
	end
	for _, row in rows do
		local word = log:match(`Crew {row.crew}: (%a+) night`)
		if word then
			equal(row.strokes, numbers[word], `crew {row.crew}`)
			equal(shelf[row.crew], numbers[word], `the tape of crew {row.crew}`)
			equal(row.mine, 0)
			checked += 1
		else
			assert(log:find(`Crew {row.crew}: that is you`, 1, true), `crew {row.crew}`)
			equal(row.mine, StoryConfig.LastNight, "a stroke for each night of the story")
			equal(row.strokes, row.mine)
		end
	end
	equal(checked, 4)
	equal(Scenes.strokes(1), 0)
	equal(Scenes.strokes(4), 3)
	equal(Scenes.strokes(#NightConfig), StoryConfig.LastNight)
end)

case("the town sign: four fewer than printed, and one fewer for each that this player let through", function()
	equal(Scenes.people({ story = {} }), "2,136")
	equal(Scenes.people({ story = { Let1 = 2, Met1 = 3, Let5 = 4, Unlocked = 6 } }), "2,130")
	equal(Scenes.people({ story = { Let1 = 1136 } }), "1,000")
	equal(Scenes.people({ story = { Let1 = 1200 } }), "936", "no comma where there is nothing before it")
	equal(folder.TownSignWords.Marks.People.Text, "POP. 2,140")
	equal(SceneConfig.Town.People, 2140)
end)

case("the paper has one name, the road was closed on one day", function()
	assert(page("Newspaper").Title:find("Herald"), page("Newspaper").Title)
	local paper = fs.readFile("tools/props/dressing.py") .. fs.readFile("tools/props/outside.py")
	assert(paper:find("HERALD") and not paper:upper():find("COURIER"))
	assert(page("RoadNotice").Lines[1]:find("FROM 1 NOVEMBER 1989", 1, true))
	equal(folder.BarrierStandingNear.Marks.Since.Text, "FROM 1 NOVEMBER 1989")
end)

case("red pen is only ever the first clerk's", function()
	local his = { NightBoardWords = true, Tally = true, TownSignWords = true }
	for _, sheet in sheets() do
		for _, mark in sheet.gui:GetDescendants() do
			if not mark:IsA("GuiObject") then
				continue
			end
			local color = if mark:IsA("TextLabel") then mark.TextColor3 else mark.BackgroundColor3
			local isRed = color.R > color.G * 2 and color.R > color.B * 2
			if not his[sheet.part.Name] then
				assert(not isRed, `{sheet.part.Name} is written in red`)
			elseif mark:IsA("TextLabel") and mark.FontFace.Family:find("PermanentMarker") then
				assert(isRed, `{sheet.part.Name}: {mark.Name} is in his hand, but not in red`)
			end
		end
	end
end)

---------------------------------------------------------------- reading it

local PHONE = 360 -- pixels: the height of a small phone's screen
local VIEW = 70 -- degrees, Roblox's own field of view

case("words fit their place, and can be read on a phone from a few steps away", function()
	local seen = 0
	for _, sheet in sheets() do
		for _, label in sheet.gui:GetDescendants() do
			if not label:IsA("TextLabel") then
				continue
			end
			local texts = { label.Text }
			if label.Name == "Line" then
				texts = SceneConfig.Board
			end
			local was = label.Text
			for _, text in texts do
				label.Text = text
				local lines, widest = Layout.lines(label)
				local name = `{sheet.part.Name}: "{text}"`
				assert(widest <= label.Size.X.Offset, `{name} is {widest} wide in {label.Size.X.Offset}`)
				assert(#lines * label.TextSize <= label.Size.Y.Offset + 1, `{name} has {#lines} lines`)
				local far = 7 -- studs
				local perStud = PHONE / (2 * far * math.tan(math.rad(VIEW / 2)))
				local letters = label.TextSize / sheet.gui.PixelsPerStud * perStud * 0.62 -- a capital's height
				assert(letters >= 10, `{name}: letters are {letters} pixels high from {far} studs`)
				seen += 1
			end
			label.Text = was
		end
	end
	assert(seen > 25, seen)
end)

case("marks cost little: few pieces, and none drawn from far away", function()
	local pieces = 0
	for _, sheet in sheets() do
		assert(sheet.gui.MaxDistance >= 50 and sheet.gui.MaxDistance <= 90, sheet.part.Name)
		equal(sheet.gui.AlwaysOnTop, false, `{sheet.part.Name} would show through walls`)
		pieces += #sheet.gui:GetDescendants()
	end
	assert(pieces <= 320, `{pieces} pieces`)
	assert(#folder:GetChildren() <= 60, `{#folder:GetChildren()} parts`)
end)

---------------------------------------------------------------- where it is

local function box(cframe, size): (any, any)
	local half = PropFit.bounds(size, cframe.Rotation) / 2
	return cframe.Position - half, cframe.Position + half
end
local function overlap(aLow, aHigh, bLow, bHigh): number
	local deep = aHigh:Min(bHigh) - aLow:Max(bLow)
	return math.min(deep.X, deep.Y, deep.Z)
end
-- The box of the prop drawn on a part, from its measured size.
local function propBox(part): (any, any)
	local prop = Manifest[part:GetAttribute("Prop")]
	local scale = part:GetAttribute("PropScale") or Vector3.one
	local at = part.CFrame
		* CFrame.Angles(0, math.rad(part:GetAttribute("PropTurn") or 0), 0)
		* CFrame.new(prop.Middle * scale)
	return box(at, prop.Size * scale)
end

local solids, others = {}, {}
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") then
		continue
	end
	if part.Transparency < 1 and part.Name ~= "Ground" then
		local low, high = box(part.CFrame, part.Size)
		table.insert(solids, { part = part, low = low, high = high })
	end
	local name = part:GetAttribute("Prop")
	local isWall = name and (part:GetAttribute("PropCount") or name == "FloorMat" or name == "Shed")
	if
		part.Parent ~= folder
		and name
		and Manifest[name]
		and not isWall
		and not part:GetAttribute("PropKeep")
	then
		local low, high = propBox(part)
		table.insert(others, { name = part.Name, low = low, high = high })
	elseif part:HasTag("PageSpot") then
		local low, high = box(part.CFrame, part.Size)
		table.insert(others, { name = part.Name, low = low, high = high })
	end
end

case("only what is big enough to walk into is solid", function()
	local solid = {}
	for _, part in folder:GetChildren() do
		assert(part.Anchored and not part.CanTouch, part.Name)
		equal(part.CanQuery, part.CanCollide, part.Name)
		if part.CanCollide then
			table.insert(solid, part.Name)
			equal(part:HasTag("Scene"), false, `{part.Name}: something solid must not come and go`)
		elseif part.Transparency == 1 then
			equal(part.CastShadow, false, part.Name)
		end
	end
	table.sort(solid)
	equal(table.concat(solid, " "), "HaleCarBody HaleCarCabin TownSignBoard TownSignPost1 TownSignPost2")
end)

case("props are in front of nothing: no page, prop or doorway behind them", function()
	local count = 0
	local placed = {}
	for _, part in folder:GetChildren() do
		if part:GetAttribute("Prop") then
			local low, high = propBox(part)
			count += 1
			for _, other in others do
				local deep = overlap(low, high, other.low, other.high)
				-- What stands on a table or against a wall touches it; nothing goes further in than that.
				assert(deep < 0.06, `{part.Name} is {deep} inside {other.name}`)
			end
			for _, other in placed do
				local a, b = part.Name, other.part.Name
				local deep = overlap(low, high, other.low, other.high)
				assert(deep < 0.02, `{a} is {deep} inside {b}`)
			end
			table.insert(placed, { part = part, low = low, high = high })
		end
	end
	assert(count >= 18, count)
end)

case("nothing floats: every prop stands on something, or hangs on a wall", function()
	for _, part in folder:GetChildren() do
		if not part:GetAttribute("Prop") then
			continue
		end
		local low, high = propBox(part)
		local closest = if low.Y < 0.15 then 0 else -math.huge -- the ground
		for _, solid in solids do
			if solid.part.Parent ~= folder then
				closest = math.max(closest, overlap(low, high, solid.low, solid.high))
			end
		end
		assert(closest > -0.12, `{part.Name} is {-closest} studs from anything`)
	end
end)

case("words and marks lie on a surface, with room in front to read them", function()
	for _, sheet in sheets() do
		local part = sheet.part
		local out = -part.CFrame.LookVector -- the face with the words
		local face = part.CFrame.Position + out * part.Size.Z / 2
		-- The nearest surface behind the words: a wall, or a board that is a prop
		local gap = math.huge
		local function look(low, high)
			for step = 0, 40 do
				local p = face - out * step * 0.01
				if
					p.X > low.X
					and p.Y > low.Y
					and p.Z > low.Z
					and p.X < high.X
					and p.Y < high.Y
					and p.Z < high.Z
				then
					gap = math.min(gap, step * 0.01)
					return
				end
			end
		end
		for _, solid in solids do
			if solid.part:GetAttribute("CoveredBy") == nil then
				look(solid.low, solid.high)
			end
		end
		local holder = ({ Barrier = "RoadBarrier", TownSi = "TownSign", NightB = "NightBoard" })[part.Name:match(
			"^Barrier"
		) or part.Name:sub(1, 6)]
		if holder then -- turned boards have no upright box: measured along the way the words face
			local depth = ({ RoadBarrier = 0.22, TownSign = 0.05 * 0.85, NightBoard = 0.04 })[holder]
			for _, other in folder:GetChildren() do
				if other:GetAttribute("Prop") == holder then
					local seen = other.CFrame:PointToObjectSpace(face)
					if math.abs(seen.X) < 1 then
						gap = math.min(gap, math.abs(seen.Z) - depth)
					end
				end
			end
		end
		assert(gap > 0.005 and gap < 0.1, `{part.Name} is {gap} off its surface`)
		-- Nothing solid within two steps in front of any corner
		for _, corner in { v(-0.45, -0.45, 0), v(0.45, 0.45, 0), v(-0.45, 0.45, 0), v(0.45, -0.45, 0) } do
			local from = part.CFrame:PointToWorldSpace(v(corner.X * part.Size.X, corner.Y * part.Size.Y, 0))
			for step = 1, 12 do
				local p = from + out * step * 0.25
				for _, solid in solids do
					local isIn = p.X > solid.low.X
						and p.Y > solid.low.Y
						and p.Z > solid.low.Z
						and p.X < solid.high.X
						and p.Y < solid.high.Y
						and p.Z < solid.high.Z
					assert(
						not isIn or solid.part.Parent == folder,
						`{solid.part.Name} stands in front of {part.Name}`
					)
				end
			end
		end
	end
end)

---------------------------------------------------------------- in the game

local function import(engine)
	local model = engine.create("Model")
	model.Name = "LastStopStory"
	for name, prop in Manifest do
		if prop.File == model.Name then
			local mesh = engine.create("MeshPart")
			mesh.Name = `LSN_{name}`
			mesh.Size = prop.Size
			mesh.CFrame = CFrame.new(prop.At + v(0, 0, 300))
			engine.create("SurfaceAppearance").Parent = mesh
			mesh.Parent = model
		end
	end
	model.Parent = engine.workspace
end

local function story(engine): any
	return engine.workspace.Map.Story
end
-- Whether a prop is drawn there now.
local function isDrawn(engine, name: string): boolean
	return story(engine)[name]:FindFirstChildWhichIsA("MeshPart") ~= nil
end
local function mine(engine): number
	local count = 0
	for _, mark in story(engine).Tally.Marks:GetChildren() do
		count += if mark.Name:find("^Mine") and mark.Visible then 1 else 0
	end
	return count
end

-- In a shift on this night, with the import.
local function shift(names: { string }, night: number)
	return Play.boot(names, nil, nil, function(engine)
		engine.workspace:SetAttribute("TestNight", night)
		import(engine)
	end)
end

-- In the lobby, before anyone is ready.
local function lobby(names: { string }, night: number?, profile)
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = night ~= nil
	if night then
		engine.workspace:SetAttribute("TestNight", night)
	end
	engine.workspace:SetAttribute("SkipTitle", true)
	for i in names do
		if profile then
			Play.given(engine.cloud, i, profile)
		end
	end
	import(engine)
	engine:startServer()
	local players = {}
	for i, name in names do
		players[i] = engine:join(name, i)
	end
	engine:run(1)
	return engine, players
end

case("night 1: a mug each, an empty tally, and his lantern at the shed", function()
	local engine = lobby({ "Ann", "Ben" })
	equal(story(engine).NightBoardWords.Marks.Night.Text, "Night 1")
	equal(story(engine).NightBoardWords.Marks.Line.Text, SceneConfig.Board[1])
	for name, isThere in
		{
			Mug1 = true,
			Mug2 = true,
			Mug3 = false,
			Mug4 = false,
			MugOneMore = false,
			Suitcase = false,
			ShedLantern = true,
			CarLantern = false,
			Blanket = true,
			CrewPhotos = true,
		}
	do
		equal(isDrawn(engine, name), isThere, name)
	end
	equal(mine(engine), 0)
	equal(story(engine).TownSignWords.Marks.Count.Text, "2,136")
	equal(story(engine).ShedLanternGlass.PointLight.Enabled, true)
	equal(story(engine).CarLanternGlass.PointLight.Enabled, false)
	equal(story(engine).CarLanternGlass.LocalTransparencyModifier, 1)
	Play.assertClean(engine)
end)

case("a third player gets a mug, and it goes when they go", function()
	local engine, players = lobby({ "Ann", "Ben" })
	equal(isDrawn(engine, "Mug3"), false)
	players[3] = engine:join("Cal", 3)
	engine:run(1)
	equal(isDrawn(engine, "Mug3"), true)
	engine:leave(players[3])
	engine:run(1)
	equal(isDrawn(engine, "Mug3"), false)
	equal(isDrawn(engine, "Mug2"), true)
end)

case(
	"later: one mug more than there are players, strokes for the nights survived, and a smaller town",
	function()
		local progress = { story = { Unlocked = 5, Met1 = 3, Let1 = 2, Met3 = 4, Let3 = 1 } }
		local engine = lobby({ "Ann" }, nil, progress)
		equal(Play.state(engine, "Night"), 5)
		equal(isDrawn(engine, "Mug1"), true)
		equal(isDrawn(engine, "Mug2"), false)
		equal(isDrawn(engine, "MugOneMore"), true)
		equal(mine(engine), 4)
		equal(story(engine).TownSignWords.Marks.Count.Text, "2,133")
		equal(story(engine).NightBoardWords.Marks.Line.Text, SceneConfig.Board[5])
	end
)

case("the last night: the lantern and a suitcase are by his car, and only then", function()
	for night, isLast in { [6] = false, [7] = true, [8] = false } do
		local engine = lobby({ "Ann" }, night)
		equal(isDrawn(engine, "Suitcase"), isLast, `night {night}`)
		equal(isDrawn(engine, "CarLantern"), isLast)
		equal(isDrawn(engine, "ShedLantern"), not isLast)
		equal(story(engine).CarLanternGlass.PointLight.Enabled, isLast)
		equal(story(engine).ShedLanternGlass.PointLight.Enabled, not isLast)
	end
end)

case("during a shift nothing comes or goes, not even when someone leaves", function()
	local engine, players = shift({ "Ann", "Ben" }, 2)
	equal(Play.state(engine, "State"), "Shift")
	equal(isDrawn(engine, "Mug2"), true)
	equal(isDrawn(engine, "MugOneMore"), true)
	engine:leave(players[2])
	engine:run(2)
	-- Not by what is drawn: here all players share one world, so what Ben's device drew stays when he leaves.
	local function isAway(name: string): boolean
		return story(engine)[name]:GetAttribute("Away") == true
	end
	equal(isAway("Mug2"), false, "a mug vanished in front of a player")
	local state = engine.game:GetService("ReplicatedStorage").GameState
	engine.workspace:SetAttribute("TestNight", 1)
	state:SetAttribute("Night", 1)
	engine:run(1)
	equal(isAway("MugOneMore"), false)
	state:SetAttribute("State", "Results")
	engine:run(1)
	equal(isAway("MugOneMore"), false)
	state:SetAttribute("State", "Lobby")
	engine:run(1)
	equal(isAway("MugOneMore"), true)
	equal(isAway("Mug2"), true)
	equal(isAway("Mug1"), false)
end)

case("his lantern goes out while he is out, slowly, and is lit again when he is back", function()
	local engine = shift({ "Ann" }, 3)
	local glass = story(engine).ShedLanternGlass
	local lamp = glass.PointLight
	local bright, color = lamp.Brightness, glass.Color
	assert(bright > 0)
	local state = engine.game:GetService("ReplicatedStorage").GameState
	state:SetAttribute("Danger", "Watching")
	engine:run(0.1)
	equal(lamp.Brightness, bright, "it went out at once")
	assert(SceneConfig.Lantern.FadeSeconds >= 1, "slow enough never to flash")
	engine:run(SceneConfig.Lantern.FadeSeconds)
	equal(lamp.Brightness, 0)
	assert(glass.Color ~= color)
	state:SetAttribute("Danger", "Hunting")
	engine:run(2)
	equal(lamp.Brightness, 0)
	state:SetAttribute("Danger", nil)
	engine:run(SceneConfig.Lantern.FadeSeconds + 0.1)
	near(lamp.Brightness, bright, 1e-4)
	equal(glass.Color, color)
end)

case("what arrives late, or comes back, looks as it should", function()
	local engine = shift({ "Ann" }, 7)
	local place = story(engine)
	for _, name in { "ShedLanternGlass", "ShedLantern", "Suitcase", "NightBoardWords", "Mug4" } do
		local part = place[name]
		part.Parent = nil
		engine:run(0.2)
		part:SetAttribute("Away", nil) -- streamed in again, it is as the server has it
		local gui, lamp = part:FindFirstChildWhichIsA("SurfaceGui"), part:FindFirstChildWhichIsA("Light")
		if gui then
			gui.Night.Text = "Night 1"
		elseif lamp then
			lamp.Enabled = true
		end
		part.Parent = place
	end
	engine:run(0.5)
	equal(place.ShedLanternGlass.PointLight.Enabled, false)
	equal(isDrawn(engine, "ShedLantern"), false)
	equal(isDrawn(engine, "Suitcase"), true)
	equal(isDrawn(engine, "Mug4"), false)
	equal(place.NightBoardWords.Marks.Night.Text, "Night 7")
	Play.assertClean(engine)
end)

case("without the import, the words and the big shapes are still there", function()
	local engine = Play.boot({ "Ann" })
	for _, part in story(engine):GetChildren() do
		if part:GetAttribute("CoveredBy") then
			equal(part.LocalTransparencyModifier, 0, part.Name)
		end
		local gui = part:FindFirstChildWhichIsA("SurfaceGui")
		if gui then
			equal(gui.Enabled, true, part.Name)
		end
	end
	Play.assertClean(engine)
end)

Check.finish()
