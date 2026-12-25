--[[
	Plays parts of a night with the real game code and writes down everything one player would hear: which file,
	when, from which side and how loud. tools/audio/mix.py turns that into a sound file and measures it.

	rojo build -o build/LastStop.rbxl && lune run tools/audio/listen [folder] [SCENE ...]

	Scenes: Title, Work, Outside, Cars, Blackout, Hunt, End. Each is written to folder/SCENE.json (build/audio).
	WEATHER=Clearing (a plan of WeatherConfig) before the command plays them in that weather.
	It is not Roblox: the way loudness falls with distance and the filters are rebuilt from the documentation.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Hear = require("../../tests/hear")
local Play = require("../../tests/play")
local Engine = require("../../tests/engine")

local FRAME = 1 / 30
local STRIDE = 9 -- studs in two steps of the walk of an avatar
local v, cf = roblox.Vector3.new, roblox.CFrame.new

local folder = process.args[1] or "build/audio"
fs.writeDir(folder)

local function round(x: number, by: number): number
	return math.floor(x / by + 0.5) * by
end

-- FMOD's "inverse tapered" roll-off, which Roblox uses: inverse near, and down to nothing at the far end.
local function fallOff(distance: number, near: number, far: number): number
	if distance <= near then
		return 1
	elseif distance >= far then
		return 0
	end
	local tapered = ((far - distance) / (far - near)) ^ 2
	return math.min(near / distance, tapered)
end

local Recorder = {}
Recorder.__index = Recorder

function Recorder.new(engine, player)
	return setmetatable({
		engine = engine,
		player = player,
		tracks = {},
		_live = {},
		_read = 0,
		_from = engine.time,
		_walked = 0,
		_last = nil,
		notes = {},
	}, Recorder)
end

function Recorder:note(text: string)
	table.insert(self.notes, { at = self.engine.time - self._from, text = text })
end

function Recorder:_sample()
	local engine = self.engine
	local heard = engine.heard
	for i = self._read + 1, #heard do
		local start = heard[i]
		local isOn = start.at >= self._from or (start.sound.Looped and start.sound.IsPlaying)
		if start.owner == self.player and isOn then
			self:_stop(start.sound)
			local track = {
				file = start.file,
				group = start.sound.SoundGroup.Name,
				at = math.max(start.at - self._from, 0),
				loop = start.sound.Looped == true,
				from = start.sound.TimePosition,
				points = {},
			}
			table.insert(self.tracks, track)
			self._live[start.sound] = track
		end
	end
	self._read = #heard
	local camera = engine.workspace.CurrentCamera
	local ear = if typeof(engine.listener) == "CFrame" then engine.listener else camera.CFrame
	for sound, track in self._live do
		if not sound.IsPlaying then
			self:_stop(sound)
			continue
		end
		local volume, side = sound.Volume * sound.SoundGroup.Volume, 0
		local parent = sound.Parent
		local at = if parent.ClassName == "Attachment"
			then parent.WorldPosition
			elseif parent:IsA("BasePart") then parent.Position
			else nil
		if at then
			local gap = ear:PointToObjectSpace(at)
			local distance = gap.Magnitude
			volume *= fallOff(distance, sound.RollOffMinDistance, sound.RollOffMaxDistance)
			if distance > 0.5 then
				side = gap.X / distance * math.min(distance / 4, 1)
			end
		end
		local filter = sound:FindFirstChildOfClass("EqualizerSoundEffect")
		local isDull = filter and filter.Enabled
		local point = {
			round(engine.time - self._from, 0.001),
			round(volume, 0.0001),
			round(side, 0.01),
			round(sound.PlaybackSpeed, 0.001),
			if isDull then round(filter.MidGain, 0.1) else 0,
			if isDull then round(filter.HighGain, 0.1) else 0,
		}
		table.insert(track.points, point)
	end
end

function Recorder:_stop(sound)
	local track = self._live[sound]
	if track then
		track.stop = self.engine.time - self._from
		self._live[sound] = nil
	end
end

-- The legs of the avatar, which the engine of the tests does not move.
function Recorder:_legs()
	local character = self.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local at = root.Position
	local moved = if self._last then (at - self._last).Magnitude else 0
	self._last = at
	if moved < 4 then
		self._walked += moved
	end
	local swing = if moved > 0.02 then 0.6 * math.sin(2 * math.pi * self._walked / STRIDE) else 0
	for name, sign in { LeftHip = 1, RightHip = -1 } do
		for _, joint in character:GetDescendants() do
			if joint.Name == name and joint.ClassName == "Motor6D" then
				joint.Transform = roblox.CFrame.Angles(swing * sign, 0, 0)
			end
		end
	end
end

function Recorder:run(seconds: number)
	local finish = self.engine.time + seconds
	while self.engine.time < finish - 1e-6 do
		self:_legs()
		self.engine:run(FRAME)
		self:_sample()
	end
end

-- Walks there in straight lines, a door or a corner at a time, looking where they go.
function Recorder:walk(...)
	for _, spot in { ... } do
		local character = self.player.Character
		local humanoid, root = character.Humanoid, character.HumanoidRootPart
		humanoid.WalkSpeed = 14
		local goal = v(spot[1], root.Position.Y, spot[2])
		if (goal - root.Position).Magnitude > 1 then
			local turned = roblox.CFrame.lookAt(root.Position, goal)
			root.CFrame = turned
		end
		humanoid:MoveTo(goal)
		local tries = 0
		while (root.Position - goal).Magnitude > 1.3 and tries < 400 do
			self:run(FRAME)
			tries += 1
		end
	end
end

function Recorder:save(name: string)
	for sound in self._live do
		self:_stop(sound)
	end
	local length = self.engine.time - self._from
	local path = `{folder}/{name}.json`
	fs.writeFile(path, serde.encode("json", { seconds = length, tracks = self.tracks, notes = self.notes }))
	print(`{path}: {math.floor(length)} seconds, {#self.tracks} sounds`)
end

local function prepare(engine)
	Hear.import(engine)
	engine.draws = true
end

local function station(): (any, any, any)
	local engine, players = Play.boot({ "Casey" }, 1080, nil, prepare)
	if process.env.WEATHER then
		Play.command(engine, players[1], `Weather:{process.env.WEATHER}`)
		engine:run(20) -- it takes a while to come up
	end
	engine.frame = FRAME
	return engine, players[1], Recorder.new(engine, players[1])
end

local function cents(text: string): number
	return math.floor(tonumber((text:match("%$([%d%.]+)"))) * 100 + 0.5)
end

-- Takes the customer at the counter through the register, like a clerk who knows the work.
local function serve(engine, player, recorder)
	local panel = Play.item(player, "Register", "Panel")
	for _ = 1, 20 do
		local title = Play.item(player, "Register", "Title").Text
		local change = nil
		if title:find("Give change") then
			change = cents(title) - cents(Play.item(player, "Register", "Total").Text)
		end
		local button = nil
		for _, item in panel:GetDescendants() do
			local isOption = item:IsA("GuiButton") and item.Name:match("^Option") and item.Interactable
			if isOption and not button and (not change or cents(item.Text) == change) then
				button = item
			end
		end
		if not button then
			return
		end
		engine.signal(button, "Activated"):fire()
		recorder:run(0.8)
	end
end

local Scenes = {}

function Scenes.Title()
	local engine = Engine.new("build/LastStop.rbxl")
	engine.studio = true
	engine.frame = FRAME
	prepare(engine)
	engine.workspace:SetAttribute("SkipTitle", false)
	engine.workspace:SetAttribute("TestCalm", true)
	engine.workspace:SetAttribute("TestNight", Play.ENDLESS)
	engine:startServer()
	local player = engine:join("Casey", 1)
	local recorder = Recorder.new(engine, player)
	recorder:note("Title")
	recorder:run(26)
	recorder:note("PLAY")
	engine.signal(Play.item(player, "TitleScreen", "Start"), "Activated"):fire()
	recorder:run(6)
	recorder:note("Lobby")
	recorder:walk({ 8, -416 }, { -8, -424 }, { 0, -418 })
	recorder:note("Ready")
	engine.signal(Play.item(player, "Lobby", "Ready"), "Activated"):fire()
	recorder:run(16)
	recorder:save("Title")
end

function Scenes.Work()
	local engine, player, recorder = station()
	recorder:note("The night begins")
	recorder:run(5)
	recorder:walk({ 0, 14 }, { 14, 12 }, { 26, 12 }, { 26, 8 })
	recorder:note("At the register")
	Play.trigger(engine, Play.tagged(engine, "Register")[1], player)
	for _ = 1, 2 do
		local waited = 0
		while waited < 50 do
			recorder:run(0.5)
			waited += 0.5
			local decide = Play.item(player, "Register", "Decide")
			if Play.isShowing(decide) then
				break
			end
		end
		recorder:note("A customer at the counter")
		recorder:run(1.5)
		serve(engine, player, recorder)
		recorder:run(3)
	end
	recorder:note("To the backroom")
	engine:asClient(player, function() end)
	recorder:walk({ 26, 12 }, { 14, -4 }, { 3, -5 })
	Play.trigger(engine, Play.tagged(engine, "Door")[3], player)
	recorder:run(1)
	recorder:walk({ 3, -12 }, { -20, -20 }, { -28, -21 })
	recorder:note("A box from the crate")
	Play.trigger(engine, Play.tagged(engine, "SupplyCrate")[1], player)
	recorder:run(1.2)
	recorder:walk({ -20, -14 }, { 3, -12 }, { 3, -4 }, { -10, 4 })
	recorder:save("Work")
end

function Scenes.Outside()
	local engine, player, recorder = station()
	recorder:run(5)
	recorder:walk({ 0, 14 }, { 0, 30 })
	recorder:note("Outside, waiting for a car")
	recorder:walk({ 6, 42 })
	local pump = nil
	for _ = 1, 240 do
		recorder:run(0.5)
		for _, part in Play.tagged(engine, "FuelPump") do
			if part:GetAttribute("FuelPhase") == "Waiting" then
				pump = part
			end
		end
		if pump then
			break
		end
	end
	if pump then
		recorder:note("Fuelling")
		recorder:walk({ pump.Position.X, 45 })
		Play.trigger(engine, pump, player)
		recorder:run(14)
		Play.trigger(engine, pump, player)
		recorder:run(12)
	end
	recorder:note("Round the building")
	recorder:walk({ 40, 30 }, { 44, -10 }, { 40, -34 }, { 5, -34 })
	recorder:run(4)
	recorder:save("Outside")
end

-- At the register, while a car comes, waits and goes away again without petrol.
function Scenes.Cars()
	local engine, player, recorder = station()
	local root = player.Character.HumanoidRootPart
	root.CFrame = cf(26, root.Position.Y, 8) * roblox.CFrame.Angles(0, math.pi / 2, 0)
	while #Play.tagged(engine, "Vehicle") == 0 do
		engine:run(FRAME)
	end
	recorder = Recorder.new(engine, player)
	recorder:note("A car comes")
	local waited = 0
	while #Play.tagged(engine, "Vehicle") > 0 and waited < 100 do
		recorder:run(0.5)
		waited += 0.5
	end
	recorder:save("Cars")
end

function Scenes.Blackout()
	local engine, player, recorder = station()
	recorder:run(5)
	recorder:walk({ 0, 6 })
	recorder:note("Warning: the lights are failing")
	Play.command(engine, player, "Event:Blackout")
	recorder:run(12)
	recorder:walk({ 3, -5 })
	Play.trigger(engine, Play.tagged(engine, "Door")[3], player)
	recorder:run(0.8)
	recorder:walk({ 3, -12 }, { 10, -19 })
	recorder:note("Resetting the generator")
	player:SetAttribute("Doing", "Generator")
	recorder:run(2.5)
	player:SetAttribute("Doing", nil)
	Play.trigger(engine, Play.tagged(engine, "Generator")[1], player)
	recorder:run(8)
	recorder:save("Blackout")
end

function Scenes.Hunt()
	local engine, player, recorder = station()
	recorder:run(5)
	recorder:walk({ 0, 6 })
	recorder:run(5)
	recorder:note("Warning: the birds have gone quiet")
	Play.command(engine, player, "Event:Attendant")
	recorder:run(16)
	recorder:walk({ 14, 8 }, { 8, 2 })
	recorder:run(20)
	for _, spot in { { -10, 8 }, { 10, 4 }, { -20, 10 }, { 12, 14 }, { 0, 4 } } do
		if player:GetAttribute("Hunted") then
			recorder:note("It has seen us")
		end
		recorder:walk(spot)
		recorder:run(2)
	end
	recorder:run(25)
	recorder:save("Hunt")
end

function Scenes.End()
	local engine, player, recorder = station()
	recorder:run(6)
	recorder:walk({ 0, 6 })
	recorder:note("A lock turns")
	Play.command(engine, player, "Event:UnlockedDoor")
	recorder:run(9)
	recorder:note("Something falls over")
	Play.command(engine, player, "Event:MissingStock")
	recorder:run(9)
	recorder:note("The cameras")
	Play.command(engine, player, "Event:CameraInterference")
	recorder:run(8)
	recorder:note("Dawn")
	Play.command(engine, player, "Dawn")
	recorder:run(14)
	recorder:save("End")
end

local wanted = { table.unpack(process.args, 2) }
if #wanted == 0 then
	wanted = { "Title", "Work", "Outside", "Blackout", "Hunt", "End" }
end
for _, name in wanted do
	Scenes[name]()
end
